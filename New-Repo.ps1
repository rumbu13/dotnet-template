#Requires -Version 7
<#
.SYNOPSIS
    Creates a .NET 11 repo: a local folder with git, and with -Push also the GitHub repo.
.DESCRIPTION
    The folder and repo name is the dot name in lowercase kebab-case (Foo.Bar -> foo-bar).
    Projects and packages use the dot name. Types are the folders in .\templates (except common).
    Run it again with -Push on an existing folder to create the GitHub repo later.
.EXAMPLE
    New-Repo Contoso.Foo library
.EXAMPLE
    New-Repo Smart.Tool console github smart-data-org private -Push
#>
param(
    [Parameter(Mandatory, Position = 0)]
    [ValidatePattern('(?-i)^[A-Z][A-Za-z0-9]*(\.[A-Z][A-Za-z0-9]*)*$', ErrorMessage = 'Use PascalCase dot format, e.g. Contoso.Foo')]
    [string] $Name,

    [Parameter(Mandatory, Position = 1)]
    [ArgumentCompleter({ (Get-ChildItem "$PSScriptRoot/templates" -Directory -Exclude common).Name })]
    [ValidateScript({ $_ -ne 'common' -and (Test-Path "$PSScriptRoot/templates/$_") }, ErrorMessage = 'Unknown type. See the folders in templates.')]
    [string] $Type,

    [Parameter(Position = 2)]
    [ValidateSet('github', 'nuget.org', 'local')]
    [string] $Feed = 'github',

    # GitHub user or organization. Defaults to your gh login.
    [Parameter(Position = 3)]
    [string] $Org,

    [Parameter(Position = 4)]
    [ValidateSet('private', 'public')]
    [string] $Visibility = 'private',

    # Also create the GitHub repo <Org>/<name> and push.
    [switch] $Push,

    # Parent folder. Defaults to the current folder.
    [string] $Path = (Get-Location).Path,

    # Homelab (BaGet) feed for -Feed local. Asked once and saved as NUGET_LOCAL_FEED.
    [string] $LocalFeed = $env:NUGET_LOCAL_FEED
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

$repo = $Name.ToLowerInvariant().Replace('.', '-')
$dest = Join-Path $Path $repo
if (-not $Org -or $Push) {
    try { gh auth status *> $null }
    catch { throw 'Install GitHub CLI and sign in first: gh auth login --web -s read:packages' }
}
if (-not $Org) { $Org = gh api user -q .login }
if ($Feed -eq 'local' -and -not $LocalFeed) {
    $LocalFeed = Read-Host 'Homelab NuGet feed URL, e.g. https://nuget.example.com/v3/index.json (asked once)'
    if ($IsWindows) { [Environment]::SetEnvironmentVariable('NUGET_LOCAL_FEED', $LocalFeed, 'User') }
}

if (Test-Path $dest) {
    if (-not ($Push -and (Test-Path (Join-Path $dest '.git')))) { throw "$dest already exists." }
}
else {
    # 1. Copy templates/common, then templates/<Type> (a type file replaces a common file), filling in tokens
    $tokens = @{
        '__Name__'   = $Name
        '__Prefix__' = $Name.Split('.')[0]
        '__Org__'    = $Org
        '__Year__'   = (Get-Date).Year
        '__Feed__'   = $Feed
        '__Kind__'   = $Type -eq 'library' ? 'library' : 'app'
        '__LocalFeed__' = $LocalFeed ?? ''
    }
    function Expand([string] $text) {
        foreach ($t in $tokens.GetEnumerator()) { $text = $text.Replace($t.Key, [string]$t.Value) }
        $text
    }
    foreach ($layer in 'common', $Type) {
        $root = Join-Path $PSScriptRoot 'templates' $layer
        foreach ($file in Get-ChildItem $root -Recurse -File -Force) {
            $target = Join-Path $dest (Expand ([IO.Path]::GetRelativePath($root, $file.FullName)))
            New-Item (Split-Path $target) -ItemType Directory -Force | Out-Null
            $bytes = [IO.File]::ReadAllBytes($file.FullName)
            if ($bytes -contains 0) { [IO.File]::WriteAllBytes($target, $bytes) }   # binary, e.g. an icon
            else { [IO.File]::WriteAllText($target, (Expand ([IO.File]::ReadAllText($file.FullName)))) }
        }
    }

    # CI runs on the OS the type asks for in release.json (WPF needs Windows)
    $ci = Join-Path $dest '.github/workflows/ci.yml'
    $os = (Get-Content (Join-Path $dest 'release.json') -Raw | ConvertFrom-Json).os
    [IO.File]::WriteAllText($ci, (Get-Content $ci -Raw).Replace('__RunsOn__', $os))

    # 2. Feeds for your own packages (Prefix.*): GitHub Packages always, plus nuget.org or homelab
    $config = Join-Path $dest 'nuget.config'
    $xml = Get-Content $config -Raw
    $prefix = "      <package pattern=`"$($tokens.__Prefix__).*`" />"
    if ($Feed -eq 'nuget.org') {
        $xml = $xml.Replace("      <package pattern=`"*`" />", "      <package pattern=`"*`" />`n$prefix")
    }
    if ($Feed -eq 'local') {
        $xml = $xml.Replace('  </packageSources>', "    <add key=`"homelab`" value=`"$LocalFeed`" />`n  </packageSources>")
        $xml = $xml.Replace('  </packageSourceMapping>', "    <packageSource key=`"homelab`">`n$prefix`n    </packageSource>`n  </packageSourceMapping>")
    }
    [IO.File]::WriteAllText($config, $xml)

    # 3. Local git repo
    git -C $dest init -q -b main
    git -C $dest add -A
    git -C $dest commit -q -m 'Initial commit'
    Write-Host "Created $dest" -ForegroundColor Green

    # 4. Let NuGet on this PC read the org's GitHub Packages with your gh login
    try { & (Join-Path $dest 'scripts/Connect-Feeds.ps1') }
    catch { Write-Warning "Couldn't set up GitHub Packages: $_. Run scripts\Connect-Feeds.ps1 later." }
}

# 5. GitHub repo
if ($Push) {
    gh repo create "$Org/$repo" "--$Visibility" --source $dest --remote origin --push
    Write-Host "Pushed to https://github.com/$Org/$repo" -ForegroundColor Green
}

$solution = Join-Path $dest "$Name.slnx"
if ($IsWindows) { Invoke-Item $solution } else { Write-Host "Open $solution" }
