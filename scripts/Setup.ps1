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

# 2. GitHub Packages: read token (classic, read:packages), stored for NuGet and for New repo
if (-not $env:NUGET_READ_TOKEN) {
    Write-Host 'Create a token: https://github.com/settings/tokens/new?scopes=read:packages&description=NuGet%20read'
    $token = Read-Host 'Paste the token'
    [Environment]::SetEnvironmentVariable('NUGET_READ_TOKEN', $token, 'User')
    $env:NUGET_READ_TOKEN = $token
}
$gh = 'https://nuget.pkg.github.com/rumbu13/index.json'
$existing = dotnet nuget list source --format short | Select-String $gh
if ($existing) { dotnet nuget remove source ((dotnet nuget list source | Select-String -Context 1,0 $gh).Context.PreContext[0] -replace '^\s*\d+\.\s*(\S+).*','$1') }
dotnet nuget add source $gh -n rumbu13 -u rumbu13 -p $env:NUGET_READ_TOKEN

# 3. Templates, installed straight from this clone (no feed, no login)
git pull --rebase
Remove-Item artifacts -Recurse -Force -ErrorAction SilentlyContinue
dotnet pack Rumbu.Templates.csproj -c Release -o artifacts
dotnet new install (Get-ChildItem artifacts/Rumbu.Templates.*.nupkg | Select-Object -First 1).FullName --force

Write-Host 'Done. Restart Visual Studio, then add the external tools listed in README.md.'
