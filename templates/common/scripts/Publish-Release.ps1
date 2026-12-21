#Requires -Version 7
<#
.SYNOPSIS
    Releases this repo: tags the next version, publishes it and creates a GitHub release.
.DESCRIPTION
    Libraries go to the feed: github (GitHub Packages, by CI), nuget.org (by CI) or local (homelab, from this PC).
    Apps get zipped builds (one per runtime in release.json, or one for a static web app): attached to the
    GitHub release by CI, or built on this PC into .\artifacts when the feed is local.
.EXAMPLE
    pwsh scripts/Publish-Release.ps1
.EXAMPLE
    pwsh scripts/Publish-Release.ps1 nuget.org -Bump minor
#>
param(
    # Overrides the feed in release.json for this release.
    [Parameter(Position = 0)]
    [ValidateSet('github', 'nuget.org', 'local')]
    [string] $Feed,

    [ValidateSet('patch', 'minor', 'major')]
    [string] $Bump = 'patch',

    # Only build .\artifacts for the current tag (used by CI).
    [switch] $PackOnly
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
Set-Location (Join-Path $PSScriptRoot '..')

$config = Get-Content release.json -Raw | ConvertFrom-Json
if (-not $Feed) { $Feed = $config.feed }
$artifacts = Join-Path (Get-Location) 'artifacts'

# Library: the .nupkg. App: a zip per runtime in release.json, or one zip when there are none (static web app).
function Build-Artifacts([string] $tag) {
    Remove-Item $artifacts -Recurse -Force -ErrorAction Ignore
    New-Item $artifacts -ItemType Directory | Out-Null
    if ($config.kind -eq 'library') {
        dotnet pack -c Release -o $artifacts
        return
    }
    $name = Split-Path $config.project -Leaf
    $targets = $config.runtimes ? $config.runtimes : @('')
    foreach ($rid in $targets) {
        $out = Join-Path $artifacts "out-$rid"
        $ridArgs = $rid ? @('-r', $rid, '--self-contained', '-p:PublishSingleFile=true') : @()
        dotnet publish $config.project -c Release @ridArgs -o $out
        $zip = $rid ? "$name-$tag-$rid.zip" : "$name-$tag.zip"
        Compress-Archive -Path (Join-Path $out '*') -DestinationPath (Join-Path $artifacts $zip)
        Remove-Item $out -Recurse -Force
    }
}

if ($PackOnly) {
    Build-Artifacts (git describe --tags --abbrev=0)
    return
}

# 1. Checks, and get commits and tags from GitHub (another PC may have released)
if (git status --porcelain) { throw 'Commit your changes first.' }
$hasRemote = [bool](git remote)
if (-not $hasRemote -and $Feed -ne 'local') {
    throw "No GitHub repo yet. Create it with New-Repo -Push, or release locally: Publish-Release local"
}
if ($hasRemote) {
    git pull --ff-only --tags
}
if (git tag --points-at HEAD --list 'v*') { throw 'Nothing to release: this commit is already released.' }

# 2. Next version from the latest vX.Y.Z tag
$latest = git tag --list 'v*' --sort=-v:refname | Where-Object { $_ -match '^v\d+\.\d+\.\d+$' } | Select-Object -First 1
if ($latest) {
    $v = [version]$latest.Substring(1)
    $version = switch ($Bump) {
        'major' { "$($v.Major + 1).0.0" }
        'minor' { "$($v.Major).$($v.Minor + 1).0" }
        'patch' { "$($v.Major).$($v.Minor).$($v.Build + 1)" }
    }
}
else {
    $version = '0.1.0'
}
$tag = "v$version"
Write-Host "Releasing $tag ($($config.kind), feed: $Feed)" -ForegroundColor Cyan

# 3. Test first, so a failing build never gets a version tag
dotnet test -c Release

# 4. Tag and push
if ($hasRemote) { git push }
git tag $tag
if ($hasRemote) { git push origin $tag }

# 5a. CI publishes
if ($Feed -ne 'local') {
    gh workflow run ci.yml --ref $tag -f feed=$Feed
    $repo = gh repo view --json url -q .url
    Write-Host "CI is publishing $tag. Progress: $repo/actions  Release: $repo/releases/tag/$tag" -ForegroundColor Green
    return
}

# 5b. This PC publishes (feed: local)
Build-Artifacts $tag
if ($config.kind -eq 'library') {
    $source = $config.localFeed ? $config.localFeed : $env:NUGET_LOCAL_FEED
    if (-not $source) { throw 'No homelab feed: set localFeed in release.json.' }
    $key = $env:NUGET_LOCAL_API_KEY
    if (-not $key) {
        $key = Read-Host 'Homelab NuGet API key (asked once)' -MaskInput
        if ($IsWindows) { [Environment]::SetEnvironmentVariable('NUGET_LOCAL_API_KEY', $key, 'User') }
    }
    dotnet nuget push (Join-Path $artifacts '*.nupkg') --source $source --api-key $key --skip-duplicate
}

if ($hasRemote) {
    gh release create $tag (Get-ChildItem $artifacts -File).FullName --verify-tag --generate-notes
}
Write-Host "Released $tag. Files: $artifacts" -ForegroundColor Green
