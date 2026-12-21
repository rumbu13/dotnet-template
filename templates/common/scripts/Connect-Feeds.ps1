#Requires -Version 7
<#
.SYNOPSIS
    Lets NuGet (VS and dotnet) read your private packages from the GitHub Packages feeds in nuget.config.
.DESCRIPTION
    Needed only when a repo uses your own private packages: run it once per PC, or when restore says 401.
    The first time it opens GitHub's token page with only read:packages ticked: set Expiration to "No expiration",
    click Generate token and paste it here. The token is saved for your Windows user (NUGET_GITHUB_TOKEN) and
    encrypted in your user NuGet config; the feeds stay in the repo. One token covers every org you can read.
.PARAMETER NoPrompt
    Only use a token saved earlier; never ask (New-Repo uses this).
#>
param([switch] $NoPrompt)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

[xml] $repoConfig = Get-Content (Join-Path $PSScriptRoot '../nuget.config') -Raw
$feeds = @($repoConfig.configuration.packageSources.add | Where-Object value -Like 'https://nuget.pkg.github.com/*')
if (-not $feeds) { return }

# 1. The token: saved earlier, or created now (once per PC)
$token = $env:NUGET_GITHUB_TOKEN
if (-not $token -and $IsWindows) { $token = [Environment]::GetEnvironmentVariable('NUGET_GITHUB_TOKEN', 'User') }
if (-not $token) {
    if ($NoPrompt) { return }
    $url = 'https://github.com/settings/tokens/new?scopes=read:packages&description=NuGet%20read%20packages'
    Write-Host "Opening GitHub: set Expiration to 'No expiration', keep only read:packages, click Generate token." -ForegroundColor Cyan
    Start-Process $url
    $token = Read-Host 'Paste the token (ghp_...)' -MaskInput
}
$response = Invoke-WebRequest https://api.github.com/user -Headers @{ Authorization = "token $token" } -SkipHttpErrorCheck
if ($response.StatusCode -ne 200 -or "$($response.Headers['X-OAuth-Scopes'])" -notmatch 'packages') {
    throw 'The token does not work or has no read:packages scope. Delete NUGET_GITHUB_TOKEN from your user environment variables and run Connect-Feeds again.'
}
if ($IsWindows) { [Environment]::SetEnvironmentVariable('NUGET_GITHUB_TOKEN', $token, 'User') }
$user = ($response.Content | ConvertFrom-Json).login

# 2. Credentials (only) in the user NuGet config, one entry per feed name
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
