#Requires -Version 7
# Creates a new library/app folder from a template next to this repo and opens it in VS.
# Usage: -Template lib|app -Name Serenity.Foo [-Local]
#   -Local : only a local git repo, no GitHub. Publish later with: gh repo create rumbu13/<Name> --private --source . --push
param(
    [Parameter(Mandatory)][ValidateSet('lib', 'app')][string]$Template,
    [Parameter(Mandatory)][string]$Name,
    [switch]$Local
)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true   # stop when git/dotnet/gh fail
$root = Split-Path (Split-Path $PSScriptRoot)   # folder that holds your repos, side by side
$dir = Join-Path $root $Name
if (Test-Path $dir) { throw "$dir already exists." }

New-Item -ItemType Directory $dir | Out-Null
Set-Location $dir
dotnet new "rumbu-$Template" -n $Name
git init -b main
git add -A
git commit -m "Initial commit from rumbu-$Template"

if (-not $Local) {
    $token = $env:NUGET_READ_TOKEN ?? [Environment]::GetEnvironmentVariable('NUGET_READ_TOKEN', 'User')
    gh repo create "rumbu13/$Name" --private --source . --push
    # CI and Dependabot restore your GitHub packages with your read token
    if ($token) {
        gh secret set NUGET_READ_TOKEN --body $token
        gh secret set NUGET_READ_TOKEN --app dependabot --body $token
    }
}

Start-Process (Join-Path $dir "$Name.slnx")
