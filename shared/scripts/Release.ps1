#Requires -Version 7
# Tags HEAD as v<Version> and pushes the tag. GitHub Actions does the rest.
param([Parameter(Mandatory)][string]$Version)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true   # stop when git/dotnet/gh fail
Set-Location (Join-Path $PSScriptRoot '..')
$Version = $Version.TrimStart('v')
if (git status --porcelain) { throw 'Commit or stash your changes first.' }
git push
git tag "v$Version"
git push origin "v$Version"
Write-Host "Tagged v$Version. Watch the build under Actions on GitHub."
