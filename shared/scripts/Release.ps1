#Requires -Version 7
# Tags HEAD as v<Version> and pushes it. Libraries are also pushed to homelab; apps get a GitHub Release from CI.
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
Write-Host "Released v$Version."
