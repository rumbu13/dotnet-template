#Requires -Version 7
# Packs the library and pushes it to a feed: homelab or github.
# Keys (one-time setup, see the templates README):
#   homelab -> HOMELAB_NUGET_API_KEY env var   github -> GitHub CLI token (gh auth token)
param([ValidateSet('homelab', 'github')][string]$Source = 'homelab')
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true   # stop when git/dotnet/gh fail
Set-Location (Join-Path $PSScriptRoot '..')

$key = if ($Source -eq 'github') { gh auth token } else { $env:HOMELAB_NUGET_API_KEY }
if (-not $key) { throw "API key for '$Source' is not set. See the templates README, one-time setup." }

Remove-Item artifacts -Recurse -Force -ErrorAction SilentlyContinue
$sln = Get-ChildItem *.slnx -Exclude *.Dev.slnx | Select-Object -First 1
dotnet pack $sln -c Release -o artifacts
if ($LASTEXITCODE) { exit $LASTEXITCODE }

dotnet nuget push 'artifacts/*.nupkg' --source $($Source -eq 'github' ? 'rumbu13' : $Source) --api-key $key --skip-duplicate
exit $LASTEXITCODE
