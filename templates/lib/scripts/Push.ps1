#Requires -Version 7
# Packs the library and pushes it to homelab. Untagged commits push a prerelease.
# Needs HOMELAB_NUGET_API_KEY (set once by scripts\Setup.ps1 in dotnet-template).
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true   # stop when dotnet fails
Set-Location (Join-Path $PSScriptRoot '..')

$key = $env:HOMELAB_NUGET_API_KEY
if (-not $key) { throw 'HOMELAB_NUGET_API_KEY is not set. Run Setup.ps1 from dotnet-template once.' }

Remove-Item artifacts -Recurse -Force -ErrorAction SilentlyContinue
$sln = Get-ChildItem *.slnx -Exclude *.Dev.slnx | Select-Object -First 1
dotnet pack $sln -c Release -o artifacts
dotnet nuget push 'artifacts/*.nupkg' --source homelab --api-key $key --skip-duplicate
