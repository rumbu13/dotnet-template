#Requires -Version 7
# Packs the library and pushes it to the homelab feed.
# One-time setup (user level, not in the repo):
#   dotnet nuget add source https://<homelab-host>/v3/index.json -n homelab
#   setx HOMELAB_NUGET_API_KEY <key>
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

Remove-Item artifacts -Recurse -Force -ErrorAction SilentlyContinue
dotnet pack -c Release -o artifacts
if ($LASTEXITCODE) { exit $LASTEXITCODE }

dotnet nuget push 'artifacts/*.nupkg' --source homelab --api-key $env:HOMELAB_NUGET_API_KEY --skip-duplicate
exit $LASTEXITCODE
