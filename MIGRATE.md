# Migrate an existing app or library

You copy the standard files from a freshly generated repo into yours, then tidy the project files. Do it on a branch so you can compare.

## 1. Generate the files

From a PowerShell 7 terminal, with your real name and the closest type:

```powershell
New-Repo Contoso.App console -Path $env:TEMP
```

This makes `%TEMP%\contoso-app`, which you only copy from. Close the VS window it opens.

## 2. Copy them into your repo

In VS: **Git > New Branch** `migrate`. Then copy these from `%TEMP%\contoso-app` to your repo root (replace when asked):

| File | Note |
|---|---|
| `Directory.Build.props`, `Directory.Build.targets`, `Directory.Packages.props` | shared settings, versions, Use-Library |
| `global.json`, `nuget.config`, `release.json` | SDK, feeds, release settings |
| `.github\workflows\ci.yml`, `.github\dependabot.yml` | CI and updates (replace an old workflow that builds/publishes) |
| `scripts\` | Publish-Release, Use-Library, Connect-Feeds |
| `.editorconfig`, `.gitignore` | merge with yours if you changed them |
| `LICENSE` | only if you have none |

Then delete `%TEMP%\contoso-app`.

## 3. Fix release.json

- `project`: the folder of the project to ship, e.g. `src/MyApp`. Projects can stay where they are.
- `kind`: `library` or `app`. `runtimes`: what to zip for an app.

## 4. Tidy the projects

In each `.csproj` (double-click it in Solution Explorer), delete what `Directory.Build.props` now sets:

- `TargetFramework`, `Nullable`, `ImplicitUsings`, `LangVersion`
- `Version`, `VersionPrefix`, `AssemblyVersion`, `FileVersion` (versions now come from git tags)
- `Authors`, `Copyright`, `PackageLicenseExpression`

Keep anything specific, e.g. `OutputType`, `UseWPF`, a different `TargetFramework` (`net11.0-windows`).

- **Library:** add `<IsPackable>true</IsPackable>` to the project you publish (everything else is not packed).
- **Package versions:** move each `Version="..."` from `<PackageReference>` to a `<PackageVersion Include="..." Version="..." />` line in `Directory.Packages.props`. Too many? Set `ManagePackageVersionsCentrally` to `false` there and keep them as they are.
- **Packages from other feeds:** add those feeds to `nuget.config`. Your own packages are found by prefix (e.g. `Contoso.*`); add more prefixes there.

## 5. Solution and tests

- **Solution:** if you still have a `.sln`, right-click the solution > **Save Solution As...** and pick `.slnx` (or run `dotnet sln migrate`). Delete the old `.sln`.
- **Tests:** `global.json` runs tests on Microsoft.Testing.Platform (xUnit v3, or MSTest/NUnit with their Testing Platform runner). If your tests use xUnit v2 or older runners, delete the `"test"` section from `global.json`, or move them to xUnit v3 later.

Build (**Ctrl+Shift+B**) and run the tests (**Test > Run All Tests**). New analyzer warnings are fine; fix them when you like.

## 6. Versions

If you already released, tag the last version so the next release continues from it:

```powershell
git tag v1.4.2
```

## 7. Commit and push

Commit, then merge the `migrate` branch.

- **Already on GitHub:** push as usual. If it uses your own private packages, run `pwsh scripts\Connect-Feeds.ps1` once on each PC.
- **Not on GitHub yet:** rename the folder to the kebab name (`contoso-app`), then from its parent folder run `New-Repo Contoso.App console -Push`; it only creates the GitHub repo and pushes.

- **Private packages from your other repos:** once per package, GitHub > package > **Package settings > Manage Actions access > Add repository** (Read), so CI and Dependabot can restore it.

Release as usual: `pwsh scripts\Publish-Release.ps1`. It runs the tests first and continues from the tag you set in step 6.
