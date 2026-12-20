#Requires -Version 7
# Mixed workflow: adds sibling library repos to <Name>.Dev.slnx and opens it.
# Usage: -Library Contoso.Foo[,Contoso.Bar]
param([Parameter(Mandatory)][string[]]$Library)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true   # stop when git/dotnet/gh fail
$Library = $Library -split "," | ForEach-Object Trim
Set-Location (Join-Path $PSScriptRoot '..')

$sln = Get-ChildItem *.slnx -Exclude *.Dev.slnx | Select-Object -First 1
$dev = $sln.Name -replace '\.slnx$', '.Dev.slnx'
if (-not (Test-Path $dev)) { Copy-Item $sln $dev }

foreach ($lib in $Library) {
    $proj = "..\$lib\src\$lib\$lib.csproj"
    if (-not (Test-Path $proj)) { throw "$proj not found. Clone $lib next to this repo." }
    dotnet sln $dev add $proj --solution-folder libs
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
}

Start-Process (Resolve-Path $dev)
Write-Host "Opened $dev in a new VS window. You can close the current one."
