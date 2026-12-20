#Requires -Version 7
# Creates a private GitHub repo from a repo template, next to this repo, and opens it in VS.
# Needs: GitHub CLI (winget install GitHub.cli, then gh auth login), templates installed.
param(
    [Parameter(Mandatory)][ValidateSet('lib', 'app')][string]$Template,
    [Parameter(Mandatory)][string]$Name,
    [string]$Owner = 'rumbu13'   # GitHub user or org
)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true   # stop when git/dotnet/gh fail
$root = Split-Path (Split-Path $PSScriptRoot)   # folder that holds your repos, side by side
$dir = Join-Path $root $Name
if (Test-Path $dir) { throw "$dir already exists." }
$token = $env:NUGET_READ_TOKEN
if (-not $token) { throw 'NUGET_READ_TOKEN is not set. See the README, one-time setup.' }

Set-Location $root
gh repo create "$Owner/$Name" --private --clone
Set-Location $dir

# CI and Dependabot read packages with your long-lived read token (GitHub CLI tokens expire after hours)
gh secret set NUGET_READ_TOKEN --body $token
gh secret set NUGET_READ_TOKEN --app dependabot --body $token

dotnet new "rumbu-$Template" -n $Name --Owner $Owner
git add -A
git commit -m "Initial commit from rumbu-$Template"
git branch -M main
git push -u origin main

Start-Process (Join-Path $dir "$Name.slnx")
