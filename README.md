# G-EMPIRE ERP desktop client: Windows build package

This package is everything a Windows build needs and nothing else: the Flutter
desktop client (`app/`), the sync engine it carries (`engine/`), their pubspec
and lock files, the app's Windows runner project, and one workflow that builds
it on a Windows runner.

It contains no ERP server source, no secrets, no credentials, no local paths.

## What a runner does

From the repository root:

```
flutter config --enable-windows-desktop
cd app
flutter pub get
flutter analyze --no-fatal-infos
flutter build windows --release
```

`engine/` is a path dependency of `app/` (`path: ../engine`), so the two
folders must sit side by side exactly as they do here.

The tests are not part of the runner job. They need a SQLite library the test
process can load, and on Windows the only copy lives inside the built app
bundle, so they run on the development machine (13 app tests, 11 engine tests,
all passing there). This job's job is to produce the exe.

The built app lands in `app/build/windows/x64/runner/Release/`. The workflow
then builds the setup people actually install (`windows/installer/gempire.iss`,
Inno Setup, per-user, no administrator), proves on the runner that it installs,
upgrades and uninstalls without losing the database, and uploads the setup as
the `gempire-desktop-windows` artifact alongside a zip of the same folder for
anyone who needs to look inside a build.

## What the app is

Sign in once against the ERP with a line, choose a PIN, and from then on the
client opens with the PIN alone: the session token and the database key live in
Windows' own credential store (DPAPI), and the local database is SQLCipher,
encrypted at rest, one file per account. Writes made with no line are saved
locally and queued, and the screen says for each one whether it has landed.
The punch is the one thing that stays online-only, and the screen says so in
Arabic instead of pretending.

## What is unproven

- The build has not run yet. It cannot run here: this machine has no Windows
  toolchain, so the app is proven by tests and rendered screens, not by an exe.
- The Windows database library is loaded by name at startup
  (`sqlcipher.dll`, falling back to `sqlite3.dll`). `sqlcipher_flutter_libs`
  bundles the library for Windows, but which file name it installs next to the
  exe is the one thing that needs a real run to confirm. If it is neither of
  those two names, the app throws on first launch with a message naming what it
  looked for.
- `flutter-version: '3.50.3'` is the SDK this was developed against. If the
  runner cannot fetch that exact version, switching those two lines to
  `channel: stable` is the fix.
- Nothing in this package has been pushed anywhere or built by a runner.
