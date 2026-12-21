# __Name__

## Develop

Open `__Name__.slnx` in Visual Studio. Code, test, commit, push. CI builds and tests every push.

## Release

```powershell
pwsh scripts/Publish-Release.ps1            # next patch, to the feed in release.json (__Feed__)
pwsh scripts/Publish-Release.ps1 nuget.org  # override the feed once
pwsh scripts/Publish-Release.ps1 -Bump minor
```

## New PC

`gh auth login`, clone, then `pwsh scripts/Connect-Feeds.ps1` once so NuGet can read your GitHub Packages.
