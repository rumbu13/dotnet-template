#Requires -Version 7
# Creates a private GitHub repo from a repo template, next to this repo, and opens it in VS.
# Needs: GitHub CLI (winget install GitHub.cli, then gh auth login), templates installed, GITHUB_NUGET_TOKEN set.
param(
    [Parameter(Mandatory)][ValidateSet('lib', 'app')][string]$Template,
    [Parameter(Mandatory)][string]$Name
)
$ErrorActionPreference = 'Stop'
$root = Split-Path (Split-Path $PSScriptRoot)   # folder that holds your repos, side by side
$dir = Join-Path $root $Name
if (Test-Path $dir) { throw "$dir already exists." }

Set-Location $root
gh repo create $Name --private --clone
Set-Location $dir

# CI and Dependabot read your GitHub packages with this token
gh secret set NUGET_READ_TOKEN --body $env:GITHUB_NUGET_TOKEN
gh secret set NUGET_READ_TOKEN --app dependabot --body $env:GITHUB_NUGET_TOKEN

dotnet new "repo-$Template" -n $Name
git add -A
git commit -m "Initial commit from repo-$Template"
git branch -M main
git push -u origin main

Start-Process (Join-Path $dir "$Name.slnx")
