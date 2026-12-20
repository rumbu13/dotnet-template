#Requires -Version 7
# Tags HEAD as v<Version> and pushes it. CI then publishes (library -> GitHub Packages, app -> GitHub Release).
# Libraries are also pushed to homelab from this PC.
param([Parameter(Mandatory)][string]$Version)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true   # stop when git/dotnet fail
Set-Location (Join-Path $PSScriptRoot '..')
$Version = $Version.TrimStart('v')
if (git status --porcelain) { throw 'Commit or stash your changes first.' }
git pull --rebase
git push
git tag "v$Version"
git push origin "v$Version"
if (Test-Path scripts/Push.ps1) { & ./scripts/Push.ps1 }
Write-Host "Released v$Version. CI publishes to GitHub."
