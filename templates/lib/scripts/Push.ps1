#Requires -Version 7
# Packs the library and pushes it to a feed: homelab or github.
# Keys come from env vars (one-time setx, see the templates README):
#   homelab -> HOMELAB_NUGET_API_KEY   github -> GITHUB_NUGET_TOKEN (PAT with write:packages)
param([ValidateSet('homelab', 'github')][string]$Source = 'homelab')
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

$key = if ($Source -eq 'github') { $env:GITHUB_NUGET_TOKEN } else { $env:HOMELAB_NUGET_API_KEY }
if (-not $key) { throw "API key for '$Source' is not set. See the templates README, one-time setup." }

Remove-Item artifacts -Recurse -Force -ErrorAction SilentlyContinue
$sln = Get-ChildItem *.slnx -Exclude *.Dev.slnx | Select-Object -First 1
dotnet pack $sln -c Release -o artifacts
if ($LASTEXITCODE) { exit $LASTEXITCODE }

dotnet nuget push 'artifacts/*.nupkg' --source $Source --api-key $key --skip-duplicate
exit $LASTEXITCODE
