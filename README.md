# dotnet-template

`dotnet new` templates for .NET 11 / C# 15 repos, one repo per library or app.

| Template | Short name | Creates |
|---|---|---|
| Library repo | `rumbu-lib` | library + xUnit v3 tests, CI publishes to GitHub Packages on tag, push scripts for homelab and GitHub |
| App repo | `rumbu-app` | console app + xUnit v3 tests, CI publishes win/linux/macOS single-file zips |

Both share `shared/` (Microsoft `.editorconfig`, `Directory.Build.props/.targets`, central package versions, MinVer, `nuget.config`, Dependabot, `Release.ps1`, `Dev.ps1`, MIT license).
Build settings (nullable, analyzers, CI strictness) live in one public nuget.org package, `Rumbu.Build` (`build/Rumbu.Build`), so personal and work repos restore it without a login. Change them there, release this repo, and Dependabot opens a PR in every repo to take the new version.
Versions come from git tags (`v1.2.0`) via MinVer. Never edit a version by hand.

## One-time machine setup (per PC)

1. Install PowerShell 7 and GitHub CLI: `winget install Microsoft.PowerShell GitHub.cli`, reopen the terminal, then `gh auth login --scopes read:packages,write:packages`.
2. Create a [classic token](https://github.com/settings/tokens/new) with only `read:packages`, expiration 1 year (GitHub CLI's own token expires after hours, so NuGet and CI can't use it). In pwsh:
   ```
   setx NUGET_READ_TOKEN <token>
   dotnet nuget add source https://nuget.pkg.github.com/rumbu13/index.json -n rumbu13 -u rumbu13 -p <token>
   dotnet nuget add source https://nuget.rumbu.ro/v3/index.json -n homelab
   setx HOMELAB_NUGET_API_KEY <BaGet ApiKey>
   ```
   Reopen the terminal afterwards. When the token expires: create a new one, `setx` it again, `dotnet nuget update source rumbu13 -p <token>`, and update `NUGET_READ_TOKEN` in each repo's secrets.
3. Clone this repo next to your other repos, e.g. `C:\git\dotnet-template`.
4. First time ever (not per PC):
   - nuget.org: sign in, your username > **Trusted Publishing** > add policy: owner `rumbu13`, repository `dotnet-template`, workflow file `publish.yml`.
   - `gh secret set NUGET_USER -R rumbu13/dotnet-template --body <your nuget.org username>`
   - In the repo folder: `pwsh scripts\Release.ps1 -Version 0.1.0`, then wait for the `publish` action on GitHub (within 7 days of adding the policy).
5. Install the templates: `dotnet new install Rumbu.Templates` (update later: `dotnet new update`).
6. VS: **Tools > External Tools... > Add** five times (check **Use Output window** on all):

   | Title | Command | Arguments | Initial directory | Extra |
   |---|---|---|---|---|
   | `New personal repo` | `pwsh.exe` | `-NoProfile -File "C:\git\dotnet-template\scripts\New-Repo.ps1"` | | check **Prompt for arguments** |
   | `Release` | `pwsh.exe` | `-NoProfile -File "$(SolutionDir)scripts\Release.ps1" -Version` | `$(SolutionDir)` | check **Prompt for arguments** |
   | `Work with library` | `pwsh.exe` | `-NoProfile -File "$(SolutionDir)scripts\Dev.ps1" -Library` | `$(SolutionDir)` | check **Prompt for arguments** |
   | `Push to homelab` | `pwsh.exe` | `-NoProfile -File "$(SolutionDir)scripts\Push.ps1" -Source homelab` | `$(SolutionDir)` | |
   | `Push to GitHub` | `pwsh.exe` | `-NoProfile -File "$(SolutionDir)scripts\Push.ps1" -Source github` | `$(SolutionDir)` | |

7. Restart VS.

## Work repos (GitHub org)

Add `-Owner <org>` to **Tools > New personal repo**, e.g. `-Template lib -Name Contoso.Foo -Owner contoso`.
The repo is created in the org, and its `nuget.config`, Dependabot, `Authors` and `LICENSE` point to the org instead of rumbu13.
Once per PC, add the org feed under the org name: `dotnet nuget add source https://nuget.pkg.github.com/<org>/index.json -n <org> -u rumbu13 -p <token>`. Change `LICENSE`/`PackageLicenseExpression` if work code is not MIT.

## Workflow 1: library

New library: **Tools > New personal repo**, type `-Template lib -Name Contoso.Foo`, OK.
It creates the private GitHub repo `Contoso.Foo` next to your other repos, fills it from the template, pushes, and opens it in VS. Check the name is free on nuget.org first.

Daily: code, **Test > Run All Tests**, commit, push. CI builds and tests every push.

Release: **Tools > Release**, type `1.2.0`. The script pushes, tags `v1.2.0`; CI packs and publishes `Contoso.Foo 1.2.0` to GitHub Packages.

Push from your PC: **Tools > Push to homelab** or **Tools > Push to GitHub**. Untagged commits push a prerelease (e.g. `1.2.1-alpha.0.3`), a tagged commit pushes the release.

## Workflow 2: app

New app: **Tools > New personal repo**, type `-Template app -Name MyTool`, OK.

Daily: code, F5, Test Explorer, commit, push. Add packages with **Manage NuGet Packages** (versions go to `Directory.Packages.props`).

Release: **Tools > Release**, type `1.0.0`. CI creates a GitHub Release with win-x64, linux-x64, osx-arm64 zips.

## Workflow 3: app + library together

Repos are cloned side by side, e.g. `C:\git\MyTool` and `C:\git\Contoso.Foo`. The app keeps a normal `<PackageReference Include="Contoso.Foo" />`.

Start: in the app, **Tools > Work with library**, type `Contoso.Foo` (several: `Contoso.Foo,Contoso.Bar`), OK.
The script creates `MyTool.Dev.slnx` (local only, git-ignored), adds the library project to it, and opens it.
In a `*.Dev` solution, `Directory.Build.targets` turns each package that has a sibling repo into a project reference. Edit and debug both, commit each repo from **Git Changes**.

Back to normal: open `MyTool.slnx`. It uses the package again; CI always does.

Ship: **Tools > Release** in the library, bump its version in the app's `Directory.Packages.props`, **Tools > Release** in the app.

## Maintaining the templates

- Edit files under `templates/` or `shared/`, commit, push.
- Publish: **Tools > Release** in this repo, type a version. CI publishes `Rumbu.Templates` to GitHub Packages (private) and `Rumbu.Build` to nuget.org (public). Then `dotnet new update` on your machine.
- New template repos reference `Rumbu.Build` at the version in `shared/Directory.Packages.props`; bump it there after a release.
- Test locally: `dotnet pack -o artifacts` then `dotnet new install .\artifacts\Rumbu.Templates.<version>.nupkg --force`.

## Guesses to verify

- Dependabot reads your GitHub Packages with the `NUGET_READ_TOKEN` Dependabot secret (New repo sets it from your `NUGET_READ_TOKEN` env var). The homelab source in `nuget.config` may make Dependabot log warnings; harmless if PRs still arrive.

- Package versions (MinVer 8.0.0, xunit.v3 4.0.0, xunit.runner.visualstudio 3.1.5, Microsoft.NET.Test.Sdk 18.0.1) and SDK `11.0.100`. Update in `shared/`.
- Workflow 3: VS passes `SolutionName` to restore and build. If the reference does not switch, tell me.
- Templates may also show in VS **File > New > Project** (search "repo"); the terminal command is the reliable path because it writes into the cloned repo root.
- CI removes the homelab feed (not reachable from the internet), so CI restores your packages from GitHub Packages only. Anything CI needs must be published there (Tools > Release or Push to GitHub).
- Package prefix: none is built in. Name each repo `Prefix.Name` (e.g. `Contoso.Foo`) and list your prefixes once in `shared/nuget.config`. Those prefixes then come only from your feeds. To publish to nuget.org later, the prefix must not be reserved there (`Serenity.*` is).
