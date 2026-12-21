#Requires -Version 7
<#
.SYNOPSIS
    Works on this repo and your libraries together: opens <Name>.Dev.slnx, where the libraries are projects instead of packages.
.DESCRIPTION
    Each library repo must sit next to this one (Serenity.Foo -> ..\serenity-foo); if it's missing it is cloned from the same GitHub owner.
    Both files it writes are git-ignored. The normal solution, and CI, keep using the NuGet packages.
    Run it without names to remove the dev solution.
.EXAMPLE
    pwsh scripts/Use-Library.ps1 Serenity.Foo
.EXAMPLE
    pwsh scripts/Use-Library.ps1 Serenity.Foo, Serenity.Bar
#>
param(
    [Parameter(Position = 0)]
    [string[]] $Name
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path

$solution = Get-ChildItem $root -Filter *.slnx | Where-Object Name -NotLike '*.Dev.slnx' | Select-Object -First 1
$devSolution = Join-Path $root ($solution.BaseName + '.Dev.slnx')
$devTargets = Join-Path $root 'Dev.local.targets'

if (-not $Name) {
    Remove-Item $devSolution, $devTargets -ErrorAction Ignore
    Write-Host "Removed the dev solution. Open $($solution.Name) to use the packages." -ForegroundColor Green
    return
}

$projects = @()
$items = foreach ($library in $Name) {
    $folder = Join-Path (Split-Path $root) $library.ToLowerInvariant().Replace('.', '-')
    if (-not (Test-Path $folder)) {
        $remote = try { git -C $root remote get-url origin 2>$null } catch { $null }
        $owner = $remote -match 'github\.com[:/]([^/]+)/' ? $Matches[1] : (gh api user -q .login)
        gh repo clone "$owner/$(Split-Path $folder -Leaf)" $folder
    }
    $project = Join-Path $folder "src/$library/$library.csproj"
    if (-not (Test-Path $project)) { throw "Not found: $project" }
    @"
    <ProjectReference Include="$project" Condition="'@(PackageReference->AnyHaveMetadataValue('Identity', '$library'))' == 'true'" />
    <PackageReference Remove="$library" />
"@
    $projects += , [IO.Path]::GetRelativePath($root, $project).Replace('\', '/')
}

# Dev.local.targets: package -> project, only in projects that reference the package
Set-Content $devTargets @"
<Project>
  <!-- Written by scripts/Use-Library.ps1 -->
  <ItemGroup>
$($items -join "`n")
  </ItemGroup>
</Project>
"@

# <Name>.Dev.slnx: the normal solution plus the libraries
$libraryFolder = "  <Folder Name=`"/Libraries/`">`n" + (($projects | ForEach-Object { "    <Project Path=`"$_`" />" }) -join "`n") + "`n  </Folder>`n</Solution>"
Set-Content $devSolution ((Get-Content $solution -Raw).Replace('</Solution>', $libraryFolder))

Write-Host "Opened $(Split-Path $devSolution -Leaf) with $($Name -join ', ') as projects." -ForegroundColor Green
if ($IsWindows) { Invoke-Item $devSolution }
