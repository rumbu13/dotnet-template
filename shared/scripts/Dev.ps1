#Requires -Version 7
# Mixed workflow: work on this repo together with library repos cloned next to it (any folder name).
# Usage: -Library Serenity.Foo[,Serenity.Bar]   (package/project names)
param([Parameter(Mandatory)][string[]]$Library)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true   # stop when dotnet fails
$Library = $Library -split ',' | ForEach-Object Trim
Set-Location (Join-Path $PSScriptRoot '..')

$sln = Get-ChildItem *.slnx -Exclude *.Dev.slnx | Select-Object -First 1
$dev = $sln.Name -replace '\.slnx$', '.Dev.slnx'
if (-not (Test-Path $dev)) { Copy-Item $sln $dev }

# Keep libraries added earlier
$targets = 'Dev.local.targets'
$known = if (Test-Path $targets) { ([xml](Get-Content $targets)).Project.ItemGroup | ForEach-Object { $_.PackageReference.Remove } } else { @() }
$all = @($known) + $Library | Select-Object -Unique

$groups = foreach ($lib in $all) {
    $proj = Get-ChildItem (Join-Path '..' '*' 'src' $lib "$lib.csproj") -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $proj) { throw "src\$lib\$lib.csproj not found in any repo next to this one. Clone it first." }
    if ($Library -contains $lib) { dotnet sln $dev add $proj.FullName --solution-folder libs }
    @"
  <ItemGroup Condition="'@(PackageReference->WithMetadataValue('Identity', '$lib'))' != ''">
    <PackageReference Remove="$lib" />
    <ProjectReference Include="$($proj.FullName)" />
  </ItemGroup>
"@
}
Set-Content $targets "<Project>`n$($groups -join "`n")`n</Project>"

Start-Process (Resolve-Path $dev)
Write-Host "Opened $dev in a new VS window. You can close the current one."
