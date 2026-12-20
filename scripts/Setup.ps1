#Requires -Version 7
# One-time setup per PC. Run from anywhere: pwsh C:\git\dotnet-template\scripts\Setup.ps1
# Needs: winget install Microsoft.PowerShell GitHub.cli ; gh auth login
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true   # stop when dotnet/git fail
Set-Location (Join-Path $PSScriptRoot '..')
# Pick up values saved by an earlier run even if this terminal was opened before it
foreach ($n in 'HOMELAB_NUGET_API_KEY', 'NUGET_READ_TOKEN') {
    if (-not [Environment]::GetEnvironmentVariable($n)) {
        [Environment]::SetEnvironmentVariable($n, [Environment]::GetEnvironmentVariable($n, 'User'))
    }
}

# 1. Homelab feed (anonymous read) + push key
if (-not (dotnet nuget list source | Select-String 'nuget.rumbu.ro')) {
    dotnet nuget add source https://nuget.rumbu.ro/v3/index.json -n homelab
}
if (-not $env:HOMELAB_NUGET_API_KEY) {
    $key = Read-Host 'BaGet ApiKey (from its appsettings.json)'
    [Environment]::SetEnvironmentVariable('HOMELAB_NUGET_API_KEY', $key, 'User')
    $env:HOMELAB_NUGET_API_KEY = $key
}

# 2. GitHub Packages: read token (classic, read:packages), stored for NuGet and for New repo
if (-not $env:NUGET_READ_TOKEN) {
    $token = Read-Host 'Your GitHub read token (ghp_..., only if you have none: https://github.com/settings/tokens/new?scopes=read:packages)'
    [Environment]::SetEnvironmentVariable('NUGET_READ_TOKEN', $token, 'User')
    $env:NUGET_READ_TOKEN = $token
}
$gh = 'https://nuget.pkg.github.com/rumbu13/index.json'
# Replace any existing entry for this feed so it is named rumbu13 (repos look up credentials by that name)
[xml]$cfg = Get-Content (Join-Path $env:APPDATA 'NuGet\NuGet.Config')
foreach ($s in @($cfg.configuration.packageSources.add | Where-Object { $_.value -eq $gh -or $_.key -eq 'rumbu13' })) {
    dotnet nuget remove source $s.key
}
dotnet nuget add source $gh -n rumbu13 -u rumbu13 -p $env:NUGET_READ_TOKEN

# 3. Templates, installed straight from this clone (no feed, no login)
git pull --rebase
Remove-Item artifacts -Recurse -Force -ErrorAction SilentlyContinue
dotnet pack Rumbu.Templates.csproj -c Release -o artifacts
# Remove earlier installs first, so only one version is registered
foreach ($i in 1..5) { try { dotnet new uninstall Rumbu.Templates *> $null } catch { break } }
dotnet new install (Get-ChildItem artifacts/Rumbu.Templates.*.nupkg | Select-Object -First 1).FullName --force

Write-Host 'Done. Restart Visual Studio, then add the external tools listed in README.md.'
