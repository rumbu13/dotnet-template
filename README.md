# dotnet-template

PowerShell 7 scripts for .NET 11 / C# 15 repos:

| Command | Does |
|---|---|
| `New-Repo <Name> <type> [feed] [org] [visibility] [-Push]` | creates a local folder with git; `-Push` also creates the GitHub repo |
| `scripts\Publish-Release.ps1 [feed] [-Bump minor\|major]` (inside a repo) | next version, GitHub release, publishes |
| `scripts\Use-Library.ps1 <Lib.Name>[, ...]` (inside a repo) | work on the repo and your libraries together |

## First-time setup (once per PC)

### 1. Install the tools

1. **Visual Studio 2026** with the workloads **.NET desktop development** and **ASP.NET and web development** (they include the .NET 11 SDK).
   Optional, for `desktop` repos: **Extensions > Manage Extensions**, install **Avalonia for Visual Studio** (XAML previewer).
2. Open **Terminal** (Windows key, type *Terminal*) and run:

   ```powershell
   winget install Microsoft.PowerShell GitHub.cli Git.Git
   ```

3. Close the Terminal and open it again. From now on use the **PowerShell** tab (PowerShell 7, black icon), not *Windows PowerShell*.
   Tip: Terminal > **Settings > Default profile > PowerShell** makes it the default.

### 2. Sign in to GitHub (the only login)

```powershell
gh auth login --web -s read:packages
```

Answer: **GitHub.com**, **HTTPS**, **Yes** (authenticate Git), then press Enter and confirm the code in the browser. `read:packages` lets NuGet read your own packages from GitHub Packages.

If Git doesn't know who you are yet:

```powershell
git config --global user.name "Your Name"
git config --global user.email "you@example.com"
```

### 3. Get the scripts

1. Pick the folder for your repos, e.g. `C:\git`, and clone this repo into it:

   ```powershell
   mkdir C:\git -Force; cd C:\git
   gh repo clone rumbu13/dotnet-template
   ```

2. Put `New-Repo` on your PATH: Windows key, type *environment*, open **Edit environment variables for your account**, select **Path** > **Edit** > **New**, enter `C:\git\dotnet-template`, **OK**, **OK**.
3. Close the Terminal and open it again.

### 4. Check it works

```powershell
cd C:\git
New-Repo Hello.World console
```

`C:\git\hello-world` is created and opens in Visual Studio; press **F5**. Delete the folder when you're done.

If PowerShell says the script *is not digitally signed*, run `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` once.

### Optional, only when you need them

- **nuget.org** (`feed nuget.org`): no API key. Once per repo, sign in to nuget.org > your name > **Trusted Publishing** > **Add**: owner = the GitHub org/user, repository = the repo name, workflow file = `ci.yml`. If your nuget.org user name isn't the org name, set `nugetUser` in the repo's `release.json`.
- **Homelab feed** (`feed local`): the first `local` repo asks for the feed URL (`https://.../v3/index.json`) and the first `local` release asks for its API key. Both are saved as user env vars (`NUGET_LOCAL_FEED`, `NUGET_LOCAL_API_KEY`).
- **Another PC**: repeat steps 1 to 3. In each repo you cloned there, run `pwsh scripts\Connect-Feeds.ps1` once.

## New repo

Have an existing app or library? See [MIGRATE.md](MIGRATE.md).


Repos are created in the current folder (or `-Path D:\src`). Keep them side by side, wherever you like.

```powershell
cd C:\git
New-Repo Contoso.Foo library                      # local only: .\contoso-foo
New-Repo Contoso.Foo library -Push                # same, plus private GitHub repo <you>/contoso-foo
New-Repo Smart.Tool console github smart-data-org public -Push
New-Repo Contoso.Foo library -Push                # later, on an existing local folder: only creates the GitHub repo
```

| Argument | Values | Default |
|---|---|---|
| Name | PascalCase dot name, used for projects and packages. Folder/repo = lowercase kebab (`Contoso.Foo` → `contoso-foo`) | |
| type | see the table below | |
| feed | `github` (GitHub Packages), `nuget.org`, `local` (homelab BaGet) | `github` |
| org | any GitHub user or organization | your `gh` login |
| visibility | `private`, `public` | `private` |

| Type | Creates | Release |
|---|---|---|
| `library` | class library + xUnit v3 tests + Playground console | NuGet package |
| `console` | console app | zips for win-x64, linux-x64, osx-arm64 |
| `worker` | background service (runs as a Windows or systemd service) | same |
| `aspnet` | ASP.NET Core minimal API | same |
| `blazor-server` | Blazor Web App, interactive server | same |
| `mudblazor` | Blazor Server with MudBlazor components | same |
| `blazor-pwa` | Blazor WebAssembly, installable and offline (static files) | one zip of static files, host anywhere |
| `desktop` | Avalonia, cross-platform desktop | zips for win-x64, linux-x64, osx-arm64 |
| `wpf` | WPF, Windows only (CI runs on Windows) | zips for win-x64, win-arm64 |

Every type has an xUnit v3 test project (the library's is listed above). New-Repo opens the new solution in Visual Studio, and saves your feed choice in `release.json` so `Publish-Release` uses it by default.

## Your own packages

Every repo restores `<Prefix>.*` packages (the first part of the name, e.g. `Contoso.*`) from the org's GitHub Packages, plus nuget.org or homelab if that's its feed. Add more prefixes in `nuget.config`. Just add the package in **Manage NuGet Packages**.

- This PC: `New-Repo` gives NuGet your gh login (credentials in your user NuGet config, encrypted on Windows). After cloning on another PC, or if restore says 401, run `pwsh scripts\Connect-Feeds.ps1` once.
- CI and Dependabot: use GitHub's own token, no secrets. For a **private** package used by another repo, once per package: GitHub > package > **Package settings > Manage Actions access > Add repository** (Read). That one step covers both.

## App + library together

From the app's folder (VS: **View > Terminal**):

```powershell
pwsh scripts\Use-Library.ps1 Contoso.Foo              # or several: Contoso.Foo, Contoso.Bar
```

- Opens `<App>.Dev.slnx`: your solution plus the library projects. Where the app references the `Contoso.Foo` package, it now uses the project, so you edit, debug and test both.
- The library repo must be next to the app (`..\contoso-foo`); if it isn't, it's cloned from the same GitHub owner.
- Open `<App>.slnx` to go back to the package. Both dev files are git-ignored, and CI always uses packages.
- `pwsh scripts\Use-Library.ps1` with no name removes the dev solution.
- To ship: release the library, update its version in the app's `Directory.Packages.props` (or **Manage NuGet Packages**), release the app.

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

It first gets the latest commits and tags from GitHub (so releases from another PC count), refuses if this commit is already released, and runs the tests before it tags anything.

Versions come from git tags (`v1.2.3`, MinVer); never edit a version by hand.

- GitHub Packages uses the workflow's own `GITHUB_TOKEN`: no secrets.
- nuget.org uses trusted publishing: no API key (see *Optional* in the setup).
- CI can't reach homelab, so `local` publishes from this PC.

## Add a type

Add a folder under `templates` (e.g. `templates/worker`). Its files are copied over `templates/common`; `__Name__` in names and content becomes the dot name. Every type except `library` releases as an app: `src/<Name>` zipped per runtime in its `release.json` (no runtimes: one zip). A type can bring its own `release.json` (runtimes, `os` for CI) and `Directory.Packages.props`.
