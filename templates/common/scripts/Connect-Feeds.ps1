#Requires -Version 7
<#
.SYNOPSIS
    Lets NuGet read the GitHub Packages feeds in nuget.config with your gh login. Once per PC and org.
.DESCRIPTION
    New-Repo runs it for you. Run it yourself after cloning on another PC, or when restore says 401.
    Only the credentials go to your user NuGet config (encrypted on Windows); the feeds stay in the repo.
#>
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

[xml] $repoConfig = Get-Content (Join-Path $PSScriptRoot '../nuget.config') -Raw
$feeds = @($repoConfig.configuration.packageSources.add | Where-Object value -Like 'https://nuget.pkg.github.com/*')
if (-not $feeds) { return }

# gh needs read:packages once (opens the browser)
$scopes = gh api -i user | Select-String '^x-oauth-scopes:'
if ("$scopes" -notmatch 'read:packages|write:packages') { gh auth refresh -h github.com -s read:packages }
$user = gh api user -q .login
$token = gh auth token

$userConfigPath = $IsWindows ? "$env:APPDATA/NuGet/NuGet.Config" : "$HOME/.nuget/NuGet/NuGet.Config"
if (-not (Test-Path $userConfigPath)) {
    New-Item (Split-Path $userConfigPath) -ItemType Directory -Force | Out-Null
    Set-Content $userConfigPath '<?xml version="1.0" encoding="utf-8"?><configuration />'
}
[xml] $userConfig = Get-Content $userConfigPath -Raw
$credentials = $userConfig.DocumentElement['packageSourceCredentials']
if (-not $credentials) {
    $credentials = $userConfig.DocumentElement.AppendChild($userConfig.CreateElement('packageSourceCredentials'))
}

foreach ($feed in $feeds) {
    # Let dotnet write (and encrypt) the credentials in a scratch config, then copy them over
    $scratch = New-TemporaryFile
    Set-Content $scratch '<?xml version="1.0" encoding="utf-8"?><configuration />'
    $clearText = $IsWindows ? @() : @('--store-password-in-clear-text')
    dotnet nuget add source $feed.value --name $feed.key --username $user --password $token @clearText --configfile $scratch | Out-Null
    [xml] $scratchConfig = Get-Content $scratch -Raw
    Remove-Item $scratch

    $new = $scratchConfig.configuration.packageSourceCredentials.FirstChild
    $old = $credentials.SelectSingleNode($new.Name)
    if ($old) { $credentials.RemoveChild($old) | Out-Null }
    $credentials.AppendChild($userConfig.ImportNode($new, $true)) | Out-Null
    Write-Host "NuGet can read $($feed.value) as $user" -ForegroundColor Green
}
$userConfig.Save($userConfigPath)
