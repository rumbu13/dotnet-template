# dotnet-template

Personal `dotnet new` templates for .NET 11 / C# 15, one GitHub repo per library or app.
Feeds: **nuget.org** (read) and **homelab** BaGet `nuget.rumbu.ro` (read without login, push with its API key). No GitHub tokens.
Work projects use [smart-data-org/dotnet-templates](https://github.com/smart-data-org/dotnet-templates) instead.

| Template | Creates |
|---|---|
| `rumbu-lib` | library + xUnit v3 tests; releases go to homelab |
| `rumbu-app` | console app + xUnit v3 tests; releases are GitHub Releases with win/linux/macOS zips |

Versions come from git tags (`v1.2.0`) via MinVer; never edit a version. Build settings come from the public `Rumbu.Build` package on nuget.org.

## Setup (once per PC)

1. `winget install Microsoft.PowerShell GitHub.cli`, open a new terminal, `gh auth login`.
2. `cd C:\git`, `gh repo clone rumbu13/dotnet-template`, then `pwsh dotnet-template\scripts\Setup.ps1` (asks once for the BaGet ApiKey).
3. VS: **Tools > External Tools... > Add**, one per row, **Use Output window** checked on all:

   | Title | Command | Arguments | Initial directory | Prompt for arguments |
   |---|---|---|---|---|
   | New repo | `pwsh.exe` | `-NoProfile -File "C:\git\dotnet-template\scripts\New-Repo.ps1"` | | yes |
   | Release | `pwsh.exe` | `-NoProfile -File "$(SolutionDir)scripts\Release.ps1" -Version` | `$(SolutionDir)` | yes |
   | Work with library | `pwsh.exe` | `-NoProfile -File "$(SolutionDir)scripts\Dev.ps1" -Library` | `$(SolutionDir)` | yes |
   | Push to homelab | `pwsh.exe` | `-NoProfile -File "$(SolutionDir)scripts\Push.ps1"` | `$(SolutionDir)` | |

4. Restart VS.

## Library

- New: **Tools > New repo**, `-Template lib -Name Serenity.Foo`. Creates the private GitHub repo next to your others and opens it.
- Daily: code, test, commit, push. CI builds and tests.
- Release: **Tools > Release**, `1.2.0`. Tags, pushes, and publishes `Serenity.Foo 1.2.0` to homelab.
- Prerelease: **Tools > Push to homelab** (e.g. `1.2.1-alpha.0.3`).

## App

- New: **Tools > New repo**, `-Template app -Name MyTool`.
- Daily: code, F5, test, commit, push. Add packages with **Manage NuGet Packages**.
- Release: **Tools > Release**, `1.0.0`. CI creates a GitHub Release with the zips.

## App + library together

Repos sit side by side in `C:\git`. The app keeps a normal `<PackageReference Include="Serenity.Foo" />`.

- In the app: **Tools > Work with library**, `Serenity.Foo`. Opens `MyTool.Dev.slnx` (git-ignored) where the library is a project reference, so you edit and debug both.
- Open `MyTool.slnx` to go back to the package.
- Ship: release the library, bump it in the app's `Directory.Packages.props`, release the app.

## Notes

- Own package prefixes (`Rumbu.*`, `Serenity.*`, `Tranquility.*`) come only from homelab; add more in `shared/nuget.config`.
- GitHub CI can't reach homelab, so a repo that depends on homelab packages builds only on your PC.
- Changing templates: edit, commit, push, then run `Setup.ps1` again.
- Changing `Rumbu.Build`: edit `build/Rumbu.Build`, `pwsh scripts\Release.ps1 -Version x.y.z` here; Dependabot updates your repos.
