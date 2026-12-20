#Requires -Version 7
# One-time setup per PC. Run from anywhere: pwsh C:\git\dotnet-template\scripts\Setup.ps1
# Needs: winget install Microsoft.PowerShell GitHub.cli ; gh auth login
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

# 1. Homelab feed (anonymous read) + push key
if (-not (dotnet nuget list source | Select-String 'nuget.rumbu.ro')) {
    dotnet nuget add source https://nuget.rumbu.ro/v3/index.json -n homelab
}
if (-not $env:HOMELAB_NUGET_API_KEY) {
    $key = Read-Host 'BaGet ApiKey (from its appsettings.json)'
    [Environment]::SetEnvironmentVariable('HOMELAB_NUGET_API_KEY', $key, 'User')
}

# 2. Templates, installed straight from this clone (no feed, no login)
git pull --rebase
Remove-Item artifacts -Recurse -Force -ErrorAction SilentlyContinue
dotnet pack Rumbu.Templates.csproj -c Release -o artifacts
dotnet new install (Get-ChildItem artifacts/Rumbu.Templates.*.nupkg | Select-Object -First 1).FullName --force

Write-Host 'Done. Restart Visual Studio, then add the external tools listed in README.md.'
