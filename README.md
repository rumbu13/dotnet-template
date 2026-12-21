# dotnet-template

Two PowerShell 7 scripts for .NET 11 / C# 15 repos:

| Command | Does |
|---|---|
| `New-Repo <Name> <type> [feed] [org] [visibility] [-Push]` | creates a local folder with git; `-Push` also creates the GitHub repo |
| `scripts\Publish-Release.ps1 [feed] [-Bump minor\|major]` (inside a repo) | next version, GitHub release, publishes |

## Setup (once per PC)

1. `winget install Microsoft.PowerShell GitHub.cli Git.Git`, open a new terminal, `gh auth login`.
2. Clone this repo anywhere (e.g. `gh repo clone rumbu13/dotnet-template`) and add its folder to your user `PATH` (Start > *Edit environment variables for your account*).
3. Run `New-Repo` from a **PowerShell 7** terminal (Windows Terminal > PowerShell), not Windows PowerShell 5.

That's the only login. The first repo asks the browser once to let gh read packages. A homelab feed (`local`) asks for its URL and API key once.

## New repo

Repos are created in the current folder (or `-Path D:\src`). Keep them side by side, wherever you like.

```powershell
cd C:\git
New-Repo Serenity.Foo library                      # local only: .\serenity-foo
New-Repo Serenity.Foo library -Push                # same, plus private GitHub repo <you>/serenity-foo
New-Repo Smart.Tool console github smart-data-org public -Push
New-Repo Serenity.Foo library -Push                # later, on an existing local folder: only creates the GitHub repo
```

| Argument | Values | Default |
|---|---|---|
| Name | PascalCase dot name, used for projects and packages. Folder/repo = lowercase kebab (`Serenity.Foo` → `serenity-foo`) | |
| type | `library` (lib + xUnit v3 tests + Playground console), `console`, `desktop` (Avalonia), `aspnet` | |
| feed | `github` (GitHub Packages), `nuget.org`, `local` (homelab BaGet) | `github` |
| org | any GitHub user or organization | your `gh` login |
| visibility | `private`, `public` | `private` |

The solution opens in Visual Studio. The feed is saved in `release.json`.

## Your own packages

Every repo restores `<Prefix>.*` packages (the first part of the name, e.g. `Serenity.*`) from the org's GitHub Packages, plus nuget.org or homelab if that's its feed. Add more prefixes in `nuget.config`. Just add the package in **Manage NuGet Packages**.

- This PC: `New-Repo` gives NuGet your gh login (credentials in your user NuGet config, encrypted on Windows). After cloning on another PC, or if restore says 401, run `pwsh scripts\Connect-Feeds.ps1` once.
- CI: uses its own `GITHUB_TOKEN`. For a **private** package used by another repo, once per package: GitHub > package > **Package settings > Manage Actions access > Add repository**.

## Release

From the repo folder (VS: **View > Terminal**):

```powershell
pwsh scripts\Publish-Release.ps1             # 0.1.0 first, then the next patch
pwsh scripts\Publish-Release.ps1 -Bump minor
pwsh scripts\Publish-Release.ps1 nuget.org   # override the saved feed once
```

| | github / nuget.org | local |
|---|---|---|
| library | CI packs and pushes the package, creates the GitHub release | this PC pushes to homelab; GitHub release if the repo is on GitHub |
| app | CI attaches win-x64, linux-x64, osx-arm64 zips to the GitHub release | this PC builds the zips into `artifacts\`; GitHub release if the repo is on GitHub |

Versions come from git tags (`v1.2.3`, MinVer); never edit a version by hand.

- GitHub Packages uses the workflow's own `GITHUB_TOKEN`: no secrets.
- nuget.org uses trusted publishing: no API key. Once per repo, on nuget.org > **Trusted Publishing**, add the repo with workflow `ci.yml`. If your nuget.org user isn't the org name, change `nugetUser` in `release.json`.
- CI can't reach homelab, so `local` publishes from this PC. Its URL is `NUGET_LOCAL_FEED` (or `-LocalFeed`), its key `NUGET_LOCAL_API_KEY`; both user env vars are asked once.

## Add a type

Add a folder under `templates` (e.g. `templates/worker`). Its files are copied over `templates/common`; `__Name__` in names and content becomes the dot name. Every type except `library` releases as an app (`src/<Name>` zipped per runtime).
