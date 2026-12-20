# dotnet-template

`dotnet new` templates for .NET 11 / C# 15 repos, one repo per library or app.

| Template | Short name | Creates |
|---|---|---|
| Serenity library repo | `serenity-lib` | library + xUnit v3 tests, CI publishes to GitHub Packages on tag, push scripts for homelab and GitHub |
| Serenity app repo | `serenity-app` | console app + xUnit v3 tests, CI publishes win/linux/macOS single-file zips |

Both share `shared/` (Microsoft `.editorconfig`, `Directory.Build.props`, central package versions, MinVer, `nuget.config`, `Release.ps1`, MIT license).
Versions come from git tags (`v1.2.0`) via MinVer. Never edit a version by hand.

## One-time machine setup

1. GitHub > Settings > Developer settings > Personal access tokens (classic) > token with `write:packages` (includes read).
2. VS: **View > Terminal**, run once (stored encrypted in your user NuGet config):
   ```
   dotnet nuget add source https://nuget.pkg.github.com/rumbu13/index.json -n github -u rumbu13 -p <PAT>
   dotnet nuget add source https://nuget.rumbu.ro/v3/index.json -n homelab
   setx HOMELAB_NUGET_API_KEY <BaGet ApiKey>
   setx GITHUB_NUGET_TOKEN <PAT>
   ```
3. Install the templates: `dotnet new install Serenity.Templates` (update later: `dotnet new update`).
4. VS: **Tools > External Tools... > Add** three times (check **Use Output window** on both):

   | Title | Command | Arguments | Initial directory | Extra |
   |---|---|---|---|---|
   | `Release` | `pwsh.exe` | `-NoProfile -File "$(SolutionDir)scripts\Release.ps1" -Version` | `$(SolutionDir)` | check **Prompt for arguments** |
   | `Push to homelab` | `pwsh.exe` | `-NoProfile -File "$(SolutionDir)scripts\Push.ps1" -Source homelab` | `$(SolutionDir)` | |
   | `Push to GitHub` | `pwsh.exe` | `-NoProfile -File "$(SolutionDir)scripts\Push.ps1" -Source github` | `$(SolutionDir)` | |

5. Restart VS.

## Workflow 1: library

New library:
1. GitHub: create an empty private repo, e.g. `Serenity.Foo` (check the name is free on nuget.org).
2. VS: **Git > Clone Repository**, then **View > Terminal**: `dotnet new serenity-lib -n Serenity.Foo`
3. Open `Serenity.Foo.slnx`, delete the sample `Calculator`, **Git Changes > Commit All and Push**.

Daily: code, **Test > Run All Tests**, commit, push. CI builds and tests every push.

Release: **Tools > Release**, type `1.2.0`. The script pushes, tags `v1.2.0`; CI packs and publishes `Serenity.Foo 1.2.0` to GitHub Packages.

Push from your PC: **Tools > Push to homelab** or **Tools > Push to GitHub**. Untagged commits push a prerelease (e.g. `1.2.1-alpha.0.3`), a tagged commit pushes the release.

## Workflow 2: app

New app:
1. GitHub: create an empty private repo, e.g. `MyTool`.
2. VS: **Git > Clone Repository**, then **View > Terminal**: `dotnet new serenity-app -n MyTool`
3. Open `MyTool.slnx`, commit and push.
4. For each of your packages the app uses: GitHub package page > **Package settings > Manage Actions access > Add repository** (lets CI restore it).

Daily: code, F5, Test Explorer, commit, push. Add packages with **Manage NuGet Packages** (versions go to `Directory.Packages.props`).

Release: **Tools > Release**, type `1.0.0`. CI creates a GitHub Release with win-x64, linux-x64, osx-arm64 zips.

## Workflow 3: app + library together

Clone both repos side by side, e.g. `C:\src\MyTool` and `C:\src\Serenity.Foo`.
Opening `MyTool.slnx` uses the NuGet package; opening `MyTool.Dev.slnx` uses the library project. Nothing to switch back; CI always uses the package.

Once per app:
1. In `src\MyTool\MyTool.csproj`, replace `<PackageReference Include="Serenity.Foo" />` with:
   ```xml
   <PropertyGroup>
     <FooProject>$(MSBuildThisFileDirectory)..\..\..\Serenity.Foo\src\Serenity.Foo\Serenity.Foo.csproj</FooProject>
     <UseLocalFoo Condition="'$(SolutionName)' == 'MyTool.Dev' and Exists('$(FooProject)')">true</UseLocalFoo>
   </PropertyGroup>
   <ItemGroup Condition="'$(UseLocalFoo)' == 'true'">
     <ProjectReference Include="$(FooProject)" />
   </ItemGroup>
   <ItemGroup Condition="'$(UseLocalFoo)' != 'true'">
     <PackageReference Include="Serenity.Foo" />
   </ItemGroup>
   ```
2. VS: **File > Save MyTool.slnx As...** > `MyTool.Dev.slnx`.
3. With `MyTool.Dev.slnx` open: right-click solution > **Add > Existing Project** > `..\Serenity.Foo\src\Serenity.Foo\Serenity.Foo.csproj`.
4. Commit both `.slnx` files.

Daily: open `MyTool.Dev.slnx`, edit and debug app and library together, commit each repo from **Git Changes** (VS shows both repos).
Ship: release the library (**Tools > Release** in the library), bump its version in the app's `Directory.Packages.props`, release the app.

## Maintaining the templates

- Edit files under `templates/` or `shared/`, commit, push.
- Publish: **Tools > Release** in this repo, type a version. CI packs `Serenity.Templates` to GitHub Packages. Then `dotnet new update` on your machine.
- Test locally: `dotnet pack -o artifacts` then `dotnet new install .\artifacts\Serenity.Templates.<version>.nupkg --force`.

## Guesses to verify

- Package versions (MinVer 8.0.0, xunit.v3 4.0.0, xunit.runner.visualstudio 3.1.5, Microsoft.NET.Test.Sdk 18.0.1) and SDK `11.0.100`. Update in `shared/`.
- Workflow 3: VS passes `SolutionName` to restore. If the reference does not switch, tell me.
- Templates may also show in VS **File > New > Project** (search "Serenity"); the terminal command is the reliable path because it writes into the cloned repo root.
- If `nuget.rumbu.ro` is not reachable from the internet, GitHub-hosted runners cannot restore homelab-only packages, so CI must not need them.
- nuget.org has public `Serenity.*` and `Smart.*` packages. `nuget.config` maps those prefixes to your feeds only, so pick names not on nuget.org.
