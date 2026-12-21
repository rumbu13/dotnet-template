#Requires -Version 7
<#
.SYNOPSIS
    Creates a .NET 11 repo: a local folder with git, and with -Push also the GitHub repo.
.DESCRIPTION
    The folder and repo name is the dot name in lowercase kebab-case (Foo.Bar -> foo-bar).
    Projects and packages use the dot name. Projects come from Microsoft's (and Avalonia's/MudBlazor's)
    dotnet new templates, so they match your SDK; the types are listed in templates\types.json.
    Run it again with -Push on an existing folder to create the GitHub repo later.
.EXAMPLE
    New-Repo Contoso.Foo library
.EXAMPLE
    New-Repo Smart.Tool console github smart-data-org private -Push
#>
param(
    [Parameter(Mandatory, Position = 0)]
    [ValidatePattern('(?-i)^[A-Z][A-Za-z0-9]*(\.[A-Z][A-Za-z0-9]*)*$', ErrorMessage = 'Use PascalCase dot format, e.g. Contoso.Foo')]
    [string] $Name,

    [Parameter(Mandatory, Position = 1)]
    [ArgumentCompleter({ (Get-Content "$PSScriptRoot/templates/types.json" -Raw | ConvertFrom-Json).PSObject.Properties.Name })]
    [ValidateScript({ $_ -in (Get-Content "$PSScriptRoot/templates/types.json" -Raw | ConvertFrom-Json).PSObject.Properties.Name }, ErrorMessage = 'Unknown type. See templates\types.json.')]
    [string] $Type,

    [Parameter(Position = 2)]
    [ValidateSet('github', 'nuget.org', 'local')]
    [string] $Feed = 'github',

    # GitHub user or organization. Defaults to your gh login.
    [Parameter(Position = 3)]
    [string] $Org,

    [Parameter(Position = 4)]
    [ValidateSet('private', 'public')]
    [string] $Visibility = 'private',

    # Also create the GitHub repo <Org>/<name> and push.
    [switch] $Push,

    # Parent folder. Defaults to the current folder.
    [string] $Path = (Get-Location).Path,

    # Homelab (BaGet) feed for -Feed local. Asked once and saved as NUGET_LOCAL_FEED.
    [string] $LocalFeed = $env:NUGET_LOCAL_FEED
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

# "New-Repo Foo.Bar library github public" means visibility, not an org called "public"
if ($Org -in 'private', 'public') { $Visibility = $Org; $Org = $null }

$repo = $Name.ToLowerInvariant().Replace('.', '-')
$dest = Join-Path $Path $repo
if (-not $Org -or $Push) {
    try { gh auth status *> $null }
    catch { throw 'Install GitHub CLI and sign in first: gh auth login --web' }
}
if (-not $Org) { $Org = gh api user -q .login }
if ($Feed -eq 'local' -and -not $LocalFeed) {
    $LocalFeed = Read-Host 'Homelab NuGet feed URL, e.g. https://nuget.example.com/v3/index.json (asked once)'
    if ($IsWindows) { [Environment]::SetEnvironmentVariable('NUGET_LOCAL_FEED', $LocalFeed, 'User') }
}

if (Test-Path $dest) {
    if (-not ($Push -and (Test-Path (Join-Path $dest '.git')))) { throw "$dest already exists." }
}
else {
    $spec = (Get-Content (Join-Path $PSScriptRoot 'templates/types.json') -Raw | ConvertFrom-Json).$Type
    $kind = $spec.kind ?? 'app'
    $runtimes = $null -ne $spec.runtimes ? @($spec.runtimes) : @('win-x64', 'linux-x64', 'osx-arm64')

    # 1. Shared files from templates/common, filling in tokens
    $tokens = @{
        '__Name__'      = $Name
        '__Prefix__'    = $Name.Split('.')[0]
        '__Org__'       = $Org
        '__Year__'      = (Get-Date).Year
        '__Feed__'      = $Feed
        '__Kind__'      = $kind
        '__Os__'        = $spec.os ?? 'ubuntu-latest'
        '__Runtimes__'  = ConvertTo-Json -InputObject $runtimes -Compress
        '__LocalFeed__' = $LocalFeed ?? ''
    }
    function Expand([string] $text) {
        foreach ($t in $tokens.GetEnumerator()) { $text = $text.Replace($t.Key, [string]$t.Value) }
        $text
    }
    $root = Join-Path $PSScriptRoot 'templates/common'
    foreach ($file in Get-ChildItem $root -Recurse -File -Force) {
        $target = Join-Path $dest (Expand ([IO.Path]::GetRelativePath($root, $file.FullName)))
        New-Item (Split-Path $target) -ItemType Directory -Force | Out-Null
        [IO.File]::WriteAllText($target, (Expand ([IO.File]::ReadAllText($file.FullName))))
    }

    # 2. The project itself, from the dotnet new template (installing a template pack the first time)
    function New-Project([string] $template, [string[]] $templateArgs, [string] $pack, [string] $projectName, [string] $folder) {
        if ($pack) {
            try { dotnet new list $template *> $null }
            catch { dotnet new install $pack }
        }
        dotnet new $template -n $projectName -o (Join-Path $dest $folder) --no-restore @templateArgs | Out-Null
        Join-Path $dest $folder "$projectName.csproj"
    }
    $project = New-Project $spec.template $spec.args $spec.pack $Name "src/$Name"
    $projects = @("src/$Name/$Name.csproj")
    if ($kind -eq 'library') {
        $playground = New-Project 'console' @() $null "$Name.Playground" "samples/$Name.Playground"
        dotnet add $playground reference $project | Out-Null
        $projects += "samples/$Name.Playground/$Name.Playground.csproj"
    }
    $projects += "tests/$Name.Tests/$Name.Tests.csproj"

    # 3. Apply the shared settings: drop what Directory.Build.props sets, move package versions to Directory.Packages.props
    $versions = [ordered]@{}
    foreach ($csproj in Get-ChildItem $dest -Recurse -Filter *.csproj) {
        [xml] $doc = Get-Content $csproj.FullName -Raw
        $doc.PreserveWhitespace = $false
        foreach ($node in @($doc.SelectNodes('//TargetFramework[not(contains(., "-"))] | //Nullable | //ImplicitUsings'))) {
            $node.ParentNode.RemoveChild($node) | Out-Null
        }
        foreach ($ref in @($doc.SelectNodes('//PackageReference[@Version]'))) {
            $version = $ref.GetAttribute('Version')
            if ($version.Contains('*')) {   # floating (e.g. 9.*): pin the newest matching stable version
                $all = (Invoke-RestMethod "https://api.nuget.org/v3-flatcontainer/$($ref.Include.ToLowerInvariant())/index.json").versions
                $version = $all | Where-Object { $_ -like $version -and $_ -notlike '*-*' } | Select-Object -Last 1
            }
            $versions[$ref.Include] = $version
            $ref.RemoveAttribute('Version')
        }
        if ($csproj.BaseName -eq $Name -and $kind -eq 'library') {
            $group = $doc.Project.AppendChild($doc.CreateElement('PropertyGroup'))
            foreach ($p in @{ IsPackable = 'true'; GenerateDocumentationFile = 'true'; PackageReadmeFile = 'README.md' }.GetEnumerator()) {
                $group.AppendChild($doc.CreateElement($p.Key)).InnerText = $p.Value
            }
            $readme = $doc.Project.AppendChild($doc.CreateElement('ItemGroup')).AppendChild($doc.CreateElement('None'))
            $readme.SetAttribute('Include', '..\..\README.md'); $readme.SetAttribute('Pack', 'true'); $readme.SetAttribute('PackagePath', '\')
        }
        foreach ($empty in @($doc.SelectNodes('//PropertyGroup[not(*)] | //ItemGroup[not(*)]'))) { $empty.ParentNode.RemoveChild($empty) | Out-Null }
        $doc.Save($csproj.FullName)
    }
    $packagesProps = Join-Path $dest 'Directory.Packages.props'
    $lines = $versions.GetEnumerator() | ForEach-Object { "    <PackageVersion Include=`"$($_.Key)`" Version=`"$($_.Value)`" />" }
    $marker = '    <!-- The VS NuGet UI adds versions here -->'
    [IO.File]::WriteAllText($packagesProps, (Get-Content $packagesProps -Raw).Replace($marker, (@($marker) + $lines) -join "`n"))

    # Tests target the same platform as the app (e.g. net11.0-windows for WPF)
    [xml] $app = Get-Content $project -Raw
    $platform = $app.SelectSingleNode('//TargetFramework')
    if ($platform) {
        $testsProject = Join-Path $dest "tests/$Name.Tests/$Name.Tests.csproj"
        [xml] $tests = Get-Content $testsProject -Raw
        $tests.Project.PropertyGroup.AppendChild($tests.CreateElement('TargetFramework')).InnerText = $platform.InnerText
        $tests.Save($testsProject)
    }

    # 4. Solution
    $items = '.editorconfig', 'Directory.Build.props', 'Directory.Packages.props', 'global.json', 'nuget.config', 'README.md', 'release.json'
    $slnx = @('<Solution>', '  <Folder Name="/Solution Items/">') + ($items | ForEach-Object { "    <File Path=`"$_`" />" }) + '  </Folder>'
    foreach ($group in $projects | Group-Object { $_.Split('/')[0] }) {
        $slnx += "  <Folder Name=`"/$($group.Name)/`">"
        $slnx += $group.Group | ForEach-Object { "    <Project Path=`"$_`" />" }
        $slnx += '  </Folder>'
    }
    $slnx += '</Solution>'
    [IO.File]::WriteAllText((Join-Path $dest "$Name.slnx"), ($slnx -join [Environment]::NewLine) + [Environment]::NewLine)

    # 5. Feeds for your own packages (Prefix.*): GitHub Packages always, plus nuget.org or homelab
    $config = Join-Path $dest 'nuget.config'
    $nugetConfig = Get-Content $config -Raw
    $prefix = "      <package pattern=`"$($tokens.__Prefix__).*`" />"
    if ($Feed -eq 'nuget.org') {
        $nugetConfig = $nugetConfig.Replace("      <package pattern=`"*`" />", "      <package pattern=`"*`" />`n$prefix")
    }
    if ($Feed -eq 'local') {
        $nugetConfig = $nugetConfig.Replace('  </packageSources>', "    <add key=`"homelab`" value=`"$LocalFeed`" />`n  </packageSources>")
        $nugetConfig = $nugetConfig.Replace('  </packageSourceMapping>', "    <packageSource key=`"homelab`">`n$prefix`n    </packageSource>`n  </packageSourceMapping>")
    }
    [IO.File]::WriteAllText($config, $nugetConfig)

    # 6. Local git repo
    git -C $dest init -q -b main
    git -C $dest add -A
    git -C $dest commit -q -m 'Initial commit'
    Write-Host "Created $dest" -ForegroundColor Green

    # 7. If you saved a packages token earlier (Connect-Feeds), let NuGet use it for this org's feed too
    try { & (Join-Path $dest 'scripts/Connect-Feeds.ps1') -NoPrompt }
    catch { Write-Warning "Couldn't set up GitHub Packages: $_. Run scripts\Connect-Feeds.ps1 when you need your own packages." }
}

# 8. GitHub repo
if ($Push) {
    gh repo create "$Org/$repo" "--$Visibility" --source $dest --remote origin --push
    Write-Host "Pushed to https://github.com/$Org/$repo" -ForegroundColor Green
}

$solution = Join-Path $dest "$Name.slnx"
if ($IsWindows) { Invoke-Item $solution } else { Write-Host "Open $solution" }
