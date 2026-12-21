# __Name__

## Develop

Open `__Name__.slnx` in Visual Studio. Code, test, commit, push. CI builds and tests every push.

## Work on a library at the same time

```powershell
pwsh scripts/Use-Library.ps1 Some.Library   # opens __Name__.Dev.slnx; open __Name__.slnx to go back
```

## Release

```powershell
pwsh scripts/Publish-Release.ps1            # next patch, to the feed in release.json (__Feed__)
pwsh scripts/Publish-Release.ps1 nuget.org  # override the feed once
pwsh scripts/Publish-Release.ps1 -Bump minor
```

## New PC

`gh auth login`, clone. If the repo uses your own private packages, run `pwsh scripts/Connect-Feeds.ps1` once.
