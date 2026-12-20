# dotnet-template

Personal `dotnet new` templates for .NET 11 / C# 15, one GitHub repo per library or app.
Feeds: **nuget.org** (read), **GitHub Packages** `rumbu13` (CI publishes on release), **homelab** BaGet `nuget.rumbu.ro` (pushed from your PC). One read token per PC, asked by `Setup.ps1`.
Work projects use [smart-data-org/dotnet-templates](https://github.com/smart-data-org/dotnet-templates) instead.

| Template | Creates |
|---|---|
| `rumbu-lib` | library + xUnit v3 tests; releases go to GitHub Packages and homelab |
| `rumbu-app` | console app + xUnit v3 tests; releases are GitHub Releases with win/linux/macOS zips |

Versions come from git tags (`v1.2.0`) via MinVer; never edit a version. Build settings come from the public `Rumbu.Build` package on nuget.org.

## Setup (once per PC)

1. `winget install Microsoft.PowerShell GitHub.cli`, open a new terminal, `gh auth login`.
2. `cd C:\git`, `gh repo clone rumbu13/dotnet-template`, then `pwsh dotnet-template\scripts\Setup.ps1`. It asks once for the BaGet ApiKey and a GitHub read token (it prints the link; on the page just click **Generate token**).
3. VS: **Tools > External Tools... > Add**, one per row, **Use Output window** checked on all:

   | Title | Command | Arguments | Initial directory | Prompt for arguments |
   |---|---|---|---|---|
   | New repo | `C:\Program Files\PowerShell\7\pwsh.exe` | `-NoProfile -File "C:\git\dotnet-template\scripts\New-Repo.ps1"` | | yes |
   | Release | `C:\Program Files\PowerShell\7\pwsh.exe` | `-NoProfile -File "$(SolutionDir)scripts\Release.ps1" -Version` | `$(SolutionDir)` | yes |
   | Work with library | `C:\Program Files\PowerShell\7\pwsh.exe` | `-NoProfile -File "$(SolutionDir)scripts\Dev.ps1" -Library` | `$(SolutionDir)` | yes |
   | Push to homelab | `C:\Program Files\PowerShell\7\pwsh.exe` | `-NoProfile -File "$(SolutionDir)scripts\Push.ps1"` | `$(SolutionDir)` | |

4. Restart VS.

## Library

- New: **File > New > Project** > **Library repo**, name `Serenity.Foo`, location `C:\git`, tick **Place solution and project in the same directory**. Then **Git > Create Git Repository**: *Local only*, or *GitHub*, repository name `serenity-foo` (lowercase-dash), *Private* > **Create and Push**.
- Daily: code, test, commit, push. CI builds and tests.
- Release: **Tools > Release**, `1.2.0`. Tags and pushes; CI publishes `Serenity.Foo 1.2.0` to GitHub Packages, and the script pushes it to homelab.
- Prerelease: **Tools > Push to homelab** (e.g. `1.2.1-alpha.0.3`).

## App

- New: **File > New > Project** > **App repo**, then **Git > Create Git Repository** as above.
- Daily: code, F5, test, commit, push. Add packages with **Manage NuGet Packages**.
- Release: **Tools > Release**, `1.0.0`. CI creates a GitHub Release with the zips.

## App + library together

Repos sit side by side in `C:\git`. The app keeps a normal `<PackageReference Include="Serenity.Foo" />`.

- In the app: **Tools > Work with library**, `Serenity.Foo`. Opens `MyTool.Dev.slnx` (git-ignored) where the library is a project reference, so you edit and debug both.
- Open `MyTool.slnx` to go back to the package.
- Ship: release the library, bump it in the app's `Directory.Packages.props`, release the app.

## Notes

- Own package prefixes (`Rumbu.*`, `Serenity.*`, `Tranquility.*`) come only from your feeds; add more in `shared/nuget.config`.
- GitHub CI can't reach homelab; it restores your packages from GitHub Packages (New repo sets the repo secret from your token).
- Token renewal (only if you gave it an expiry): delete the `NUGET_READ_TOKEN` user env var, run `Setup.ps1` again, and update the secret in each repo.
- Changing templates: edit, commit, push, then run `Setup.ps1` again.
- Changing `Rumbu.Build`: edit `build/Rumbu.Build`, `pwsh scripts\Release.ps1 -Version x.y.z` here; Dependabot updates your repos.
