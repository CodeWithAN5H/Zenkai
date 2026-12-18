# Releasing Zenkai

## Versioning

Zenkai uses semantic versioning in `pubspec.yaml`:

```
version: <major>.<minor>.<patch>+<build>
```

- Change `version` in `pubspec.yaml`.
- Tag the commit with the same version prefixed by `v` (for example `v0.2.0`).
- Pushing the tag starts `.github/workflows/release.yml`, which builds the
  Windows ZIP and Android APK, then creates a GitHub Release with automatic
  release notes and both assets.

## GitHub secrets for signed Android builds

The in-app Android updater hands the downloaded APK to the system installer.
Android only accepts an update when it is signed with the same key as the
installed app. Create one release key and keep it forever.

```powershell
keytool -genkey -v -keystore zenkai-release.jks -keyalg RSA -keysize 2048 `
  -validity 10000 -alias zenkai
```

Add these repository secrets (Settings → Secrets and variables → Actions):

| Secret | Value |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | base64 of `zenkai-release.jks` |
| `ANDROID_KEYSTORE_PASSWORD` | keystore password |
| `ANDROID_KEY_ALIAS` | `zenkai` |
| `ANDROID_KEY_PASSWORD` | key password |

Create the base64 text on Windows:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("zenkai-release.jks")) > keystore.b64
```

Paste the contents of `keystore.b64` into `ANDROID_KEYSTORE_BASE64`.

Never commit `zenkai-release.jks`, `android/key.properties` or passwords. Both
are listed in `.gitignore`. Without the secrets, CI builds an APK with the
debug key (fine for local testing, but it cannot update a release-signed app).

For local signed builds, create `android/key.properties`:

```
storeFile=C:/keys/zenkai-release.jks
storePassword=...
keyAlias=zenkai
keyPassword=...
```

## Windows update package

The release asset `Zenkai-<version>-windows-x64.zip` contains the contents of
`build/windows/x64/runner/Release` (`zenkai.exe`, DLLs and `data/`).

On update, Zenkai:

1. Downloads the ZIP to the temp folder.
2. Extracts it with PowerShell.
3. Starts a hidden PowerShell script that waits for Zenkai to exit, copies the
   new files over the install folder with `robocopy`, then restarts
   `zenkai.exe`.

Keep the app in a writable folder (for example `%LOCALAPPDATA%\Zenkai` or a
portable folder). If the app is in `Program Files`, run it once as
administrator when updating.

## In-app update flow

- **Automatic check**: once every 12 hours at startup, when *Check for updates
  automatically* is on in Settings.
- **Manual check**: Settings → About Zenkai → *Check for Updates*.
- Shows version, release notes, asset size and download progress.
- Android: opens the package installer via `open_filex`. The first time,
  allow **Install unknown apps** for Zenkai.
- Windows: applies the ZIP self-update described above.

## Manual release steps

```bash
# 1. Update version in pubspec.yaml (example 0.2.0+2)
flutter pub get
flutter test
git add -A && git commit -m "Release v0.2.0"
git tag v0.2.0
git push origin main
git push origin v0.2.0
```

The tag push runs the release workflow and publishes the GitHub Release.
