#Requires -Version 7
# Creates a private GitHub repo from a template, next to this repo, and opens it in VS.
# Usage: -Template lib|app -Name Serenity.Foo
param(
    [Parameter(Mandatory)][ValidateSet('lib', 'app')][string]$Template,
    [Parameter(Mandatory)][string]$Name
)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true   # stop when git/dotnet/gh fail
$root = Split-Path (Split-Path $PSScriptRoot)   # folder that holds your repos, side by side
$dir = Join-Path $root $Name
if (Test-Path $dir) { throw "$dir already exists." }
$token = $env:NUGET_READ_TOKEN
if (-not $token) { throw 'NUGET_READ_TOKEN is not set. Run Setup.ps1 once.' }

Set-Location $root
gh repo create "rumbu13/$Name" --private --clone
Set-Location $dir

# CI and Dependabot restore your GitHub packages with your read token
gh secret set NUGET_READ_TOKEN --body $token
gh secret set NUGET_READ_TOKEN --app dependabot --body $token

dotnet new "rumbu-$Template" -n $Name
git add -A
git commit -m "Initial commit from rumbu-$Template"
git branch -M main
git push -u origin main

Start-Process (Join-Path $dir "$Name.slnx")
