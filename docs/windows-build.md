# Building the Windows desktop client

Everything here was established by reading the code and the packages, not by
running a build. The build has never run. Where a claim needs a real run, the
workflow now proves it on every run and fails if it is wrong, and this page says
which step does that.

## What builds it

GitHub Actions, on a standard `windows-latest` runner, from
`.github/workflows/windows-desktop.yml`. The repository is public on purpose:
Actions minutes for standard runners are free in public repositories, so the
Windows build costs nothing and needs no card.

The workflow has to run with `app/` and `engine/` side by side at the repository
root, because `app/pubspec.yaml` points at the engine with `path: ../engine`.

Two jobs:

* `windows` runs on every push to `main` or `desktop-windows-build` that touches
  `app/**`, `engine/**` or the workflow, and on demand. It builds and keeps the
  zip as an artifact for 30 days. This is a dry run.
* `publish` runs only when the workflow is started by hand with `publish`
  ticked. It writes the zip and `latest.json` to the GitHub release
  `desktop-latest`, which is what office PCs read. Nothing is published by a
  push, and nothing is published from a build whose `pubspec.lock` moved.

## The same build by hand

```
flutter config --enable-windows-desktop
cd app
flutter pub get
flutter analyze --no-fatal-infos
flutter build windows --release --dart-define=GEMPIRE_VERSION=<pubspec version>
```

The app lands in `app/build/windows/x64/runner/Release/`. That folder is the
whole product: `gempire_desktop.exe`, `data\`, the plugin DLLs and
`sqlite3.dll`. Nothing is installed, nothing goes into the registry.

## Which SQLCipher file ends up beside the exe: `sqlite3.dll`

This was the one thing nobody could settle without a run. It is settled by the
plugin's own build script.

`sqlcipher_flutter_libs` 0.6.8, `windows/CMakeLists.txt`:

```cmake
set(OPENSSL_USE_STATIC_LIBS TRUE)
find_package(OpenSSL REQUIRED)
file(DOWNLOAD ".../sqlcipher/v4_10_0.c" ... EXPECTED_HASH SHA512=...)
add_library(sqlite3 SHARED "sqlite3_flutter.c")
target_link_libraries(sqlite3 PRIVATE OpenSSL::Crypto)
...
set(sqlcipher_flutter_libs_bundled_libraries
  "$<TARGET_FILE:sqlite3>"
  PARENT_SCOPE)
```

A CMake `SHARED` target called `sqlite3` produces `sqlite3.dll` on Windows, and
the plugin hands `$<TARGET_FILE:sqlite3>` to Flutter as a bundled library.
`app/windows/CMakeLists.txt` then installs `PLUGIN_BUNDLED_LIBRARIES` into
`INSTALL_BUNDLE_LIB_DIR`, which is the exe's own folder. So the file beside
`gempire_desktop.exe` is **`sqlite3.dll`**, holding SQLCipher 4.10.0.

Three consequences:

* `app/lib/main.dart` now looks for `sqlite3.dll` first, by full path in the
  app's folder, then `sqlcipher.dll`, then both again by bare name. If none of
  them loads, the error names every path it tried, so the failure on a staff PC
  says what is missing instead of guessing.
* The plugin's other DLL, `sqlcipher_flutter_libs_plugin.dll`, is the (empty)
  Flutter plugin wrapper. It is not the database.
* **The engine's SQL needs SQLite 3.24 or newer.** It uses the upsert form,
  `INSERT ... ON CONFLICT(key) DO UPDATE SET ...`, which arrived in 3.24
  (June 2018). The amalgamation above is 4.10.0 and is far above that, so the
  bundled `sqlite3.dll` is fine. The trap is a distro or system SQLCipher 3.x:
  it opens the file, reads it, and then dies on the first statement that uses
  the form - the schema stamp written at open, or the first write, depending on
  what the file already holds. That reads like a data problem rather than a
  library one, which is why nobody swaps this library later thinking it is
  equivalent. Check the version before shipping any other library:

  ```sql
  select sqlite_version();
  ```

  Below 3.24, the build must not ship.

The workflow step `Check the bundle is complete` prints the file list of the
bundle and fails if neither DLL is there. On the first real run, its log line
`SQLCipher library in the bundle: ...` is the confirmation of the paragraph
above. Nothing else has to be guessed afterwards.

Do not add `sqlite3_flutter_libs` to this app as well: both packages create a
CMake target called `sqlite3`, and the configure step would fail with a
duplicate target.

## What the build proves, and what it does not

Proven by the workflow: the Dart code compiles for Windows, the plugins resolve
and configure, SQLCipher compiles and links, the bundle is complete, and the
binaries need nothing from OpenSSL at run time.

Not proven, and still needing a person: that the app looks right on a real
screen, that the Arabic font renders as it does in the goldens, that signing in
against the live API works from a desktop, and that the local database opens
with a real PIN. The last one is the first thing a person will do.

The tests are not part of the runner job: the engine's tests need a SQLite
library the test process can load, and on Windows the only copy is inside the
built app. They run on a development machine.

## The lock check, and the false failure it used to report

A build is only the same build twice if `app/pubspec.lock` is the lock the
pubspec actually resolves to. The `Did the committed lock match?` step runs
`flutter pub get` and then asks whether the lock moved. When it moved, the
publish job refuses with
`app/pubspec.lock does not match app/pubspec.yaml. Regenerate and commit it, then publish.`

That refusal fired twice on 17 December 2026 for a lock that had not moved.
This is what it looked like, so nobody has to work it out again:

> I reproduced the signature on the real lock: take the committed lock, write
> the same bytes back with CRLF line endings, then run the workflow's two
> commands. With core.autocrlf=true (what GitHub's Windows runner uses)
> git status --porcelain says " M app/pubspec.lock" and git diff prints nothing,
> exactly the pair in both runs. With autocrlf=false the same file shows 542
> insertions and 542 deletions, all of them line endings. So the lock did not
> move; the check was reading a line-ending artifact. Committed blob sha256
> b904de8c1dedb8960e2c6068ed4e34591050222df83ded15456cd7ac392a41df, and
> normalising the working copy reproduces that same hash.

Two things changed because of it:

* The step compares the text of the committed lock, read with
  `git show HEAD:app/pubspec.lock`, against the text of the working copy, line
  by line, instead of asking `git status` whether the file is dirty. Line
  endings cannot decide it, and a lock whose dependency set really moved still
  differs and still blocks the publish.
* `.gitattributes` pins `app/pubspec.lock` to `eol=lf`, so a Windows checkout
  writes the same bytes the commit holds and the question does not come back.

## The read-through: what could still fail, and what was done about it

Ordered by what would cost the most if it bit.

1. **OpenSSL for the SQLCipher build.** The plugin does
   `find_package(OpenSSL REQUIRED)` and prefers static libraries. The
   `windows-latest` image carries OpenSSL 3.6.5, but CMake only finds it if it
   sits where `FindOpenSSL` looks. Fixed by the `Make OpenSSL findable` step,
   which locates an install with headers, installs one with Chocolatey if there
   is none, exports `OPENSSL_ROOT_DIR`, and prints the `libcrypto*` files it
   found. If OpenSSL ends up linked dynamically, `sqlite3.dll` would need
   `libcrypto-3-x64.dll` at run time, which no office PC has; the
   `Nothing may need an OpenSSL DLL at run time` step dumps the import table of
   every binary in the bundle and fails if `libcrypto` or `libssl` appears.
2. **The SQLCipher source is downloaded during configure.** The plugin fetches
   its amalgamation from a Hetzner object bucket, with a pinned SHA-512. If that
   host is unreachable or the object is removed, configure fails and the build
   stops there. Nothing on our side can prevent it; the hash means a changed
   file cannot slip in. If it ever breaks, the fix is to vendor `v4_10_0.c` and
   override the package with a fork.
3. **The lockfile in the tree pointed at another checkout.**
   `app/pubspec.lock` still said
   `gempire_sync: path: "../../dart/gempire_sync"` while `app/pubspec.yaml` says
   `../engine`, so `flutter pub get` re-resolved it and no two builds were the
   same build until that was fixed. It is fixed: the lock was regenerated on a
   machine with the SDK and now says `../engine`. Everything else in that lock
   turned out to be sound, and it is worth saying so because the opposite was
   claimed once: `jni` and `jni_flutter` arrive through `path_provider_android`
   2.3.1, `objective_c` through `path_provider_foundation` 2.6.0, and `jni`
   declares `windows: ffiPlugin: true` with its own `windows/CMakeLists.txt`, so
   `generated_plugins.cmake` listing it is correct and it really is configured
   and built on the runner. It needs no JDK to configure: its `src/CMakeLists.txt`
   looks for JNI without `REQUIRED` and, when it finds none, never creates the
   `jni` target, so `jni_bundled_libraries` comes back empty instead of failing.
   The step `Did the committed lock match?` still reports drift and the `publish`
   job still refuses to release while it moves.
4. **Nothing checked that the bundle is complete.** Covered by the bundle check
   above. Without it, a build that lost the DLL would look fine and die on a
   staff PC at first launch.
5. **The trigger did not watch the branch being built.** `push` was limited to
   `main` while the working branch is `desktop-windows-build`, so pushes there
   built nothing at all. Both branches are listed now, and `workflow_dispatch`
   always works.
6. **No timeout.** A configure stuck on the download above would have held the
   job for the 360-minute default. Now 60.
7. **`windows-latest` is Windows Server 2025 with Visual Studio 2022
   Enterprise**, including `Microsoft.VisualStudio.Workload.NativeDesktop` and
   `Microsoft.VisualStudio.Component.VC.Tools.x86.x64`, which is what Flutter
   needs. The image also now advertises Visual Studio 2027 and is deprecating
   the 2026 labels. If a future image makes Flutter pick a Visual Studio without
   the C++ workload, `flutter build windows` fails at configure with a missing
   compiler, and the `Which toolchain is this, exactly` step's
   `flutter doctor -v` output shows which instance was chosen. The fallback is
   to pin `runs-on: windows-2022` while that label still exists. On CMake: the
   plugins declare `cmake_minimum_required(VERSION 3.14)`
   (`sqlcipher_flutter_libs`) and 3.10 (`jni`), both above the 3.5 floor that
   CMake 4 stopped accepting, so a CMake 4 runner is not a problem either.
8. **The Flutter version.** `3.50.3` exists and was the current stable on
   2026-12-10 (Dart 3.14.3), which satisfies the app's `sdk: ^3.9.0`. If
   `subosito/flutter-action` cannot fetch that exact build, the fix is the one
   the comment already names: drop the `flutter-version` line and keep
   `channel: stable`.
9. **`flutter analyze` findings.** It runs with `--no-fatal-infos`, so lints
   cannot fail the build. One real finding is fixed here: `app/lib/main.dart`
   imports `package:sqlite3/open.dart` while `sqlite3` only arrived through
   `gempire_sync`, which is a `depend_on_referenced_packages` lint; `sqlite3` is
   now a declared dependency of the app.
10. **Golden test failures are in the tree.** `app/test/failures/` holds eight
    PNGs, which is what `flutter test` writes when a golden comparison fails
    (task card and work station). The README's claim that all thirteen app tests
    pass is therefore not true of this tree. The Windows build does not run
    them, but the first desktop build will be shipping screens whose goldens
    disagree with the code. That belongs to whoever owns `app/test/`.
11. **Unsigned exe, and the first install on each PC.** There is no code signing
    certificate, so a zip that a person downloads in a browser and extracts
    carries the mark-of-the-web and Windows shows "Windows protected your PC" on
    first launch. The in-app update path does not have this problem: the app
    writes the file itself, so no mark is attached, and the updater calls
    `Unblock-File` anyway. `install.cmd` downloads and extracts itself for the
    same reason.
12. **The Visual C++ runtime.** The bundle needs the Microsoft Visual C++
    2015-2022 redistributable (`vcruntime140.dll`, `msvcp140.dll`). Most Windows
    10 and 11 machines have it; a freshly installed PC may not. The dependency
    step warns when it is required, and the fix on such a PC is the redist
    installer from Microsoft, not a change to the app.

## On an office PC

* The app installs per Windows account, under
  `%LOCALAPPDATA%\G-EMPIRE\app`. No administrator rights, no UAC, no registry
  entries beyond the shortcuts.
* Local data lives in `%LOCALAPPDATA%\G-EMPIRE` too, in the folder
  `path_provider` gives the app (`getApplicationSupportDirectory`), one
  SQLCipher file per ERP user. Replacing the app never touches it.
* Several people on one Windows account is fine: each ERP user has their own
  database file. Several Windows accounts on one PC means one install each.
* First install per PC: download
  `https://github.com/hishamghazy-creator/gempire-releases/releases/download/desktop-latest/gempire-desktop-install-scripts.zip`,
  unpack it, and double-click `install.cmd`. It needs no administrator rights
  and it fetches the current version itself. Everything after that arrives
  through the app, as described in [desktop-updates.md](desktop-updates.md).

## If the folder is not the whole program

The app now checks its own folder before it opens a window: `data\flutter_assets`
and one of `sqlite3.dll` / `sqlcipher.dll` must sit beside the exe. If either is
missing it shows one Arabic sentence, names the missing files, and exits.

The case it exists for: the download is a zip, and double-clicking
`gempire_desktop.exe` inside the zip makes Explorer copy that one file to a temp
folder and run it there, with no `data` folder and no DLLs beside it. Before
this check the person got a window that drew nothing, which reads as "the
program is broken". The check lives in `windows/runner/main.cpp`, not in Dart:
when the assets are the missing thing, nothing written in Dart can draw the
message.

A person on a fresh PC should unpack the zip and run the exe from the folder it
creates. The supported install (shortcuts, self-updates) is `install.cmd` from
the separate install-scripts zip, which downloads whatever the update channel
publishes; it does not install a zip someone was handed by hand.

## The setup, and the one number that must never change

Releases are shipped as one setup exe built with Inno Setup on the Windows
runner (`choco install innosetup`, then `ISCC.exe /DAppVersion=<version>
windows\installer\gempire.iss`). It is a per-user install:

- into `%LOCALAPPDATA%\Programs\G-Empire ERP`, so there is no UAC prompt and no
  administrator on the office PC;
- with a desktop icon (ticked the first time only), a Start menu entry, and an
  entry in Add or Remove Programs that uninstalls like any other program;
- the database is **not** installed and **not** removed: it lives in
  `%LOCALAPPDATA%\G-Empire\ERP\data` and the uninstaller asks, in Arabic and
  English, before deleting it. A silent uninstall keeps it, always.

**AppId `{8B1F0E52-3C4A-4E7B-9F2D-6A1C5E8D4B37}` is immutable.** It is what
makes an upgrade replace the installed copy instead of adding a second one
beside it. Changing it is the one mistake that would leave two programs on a
person's machine with the same name, and it cannot be undone from our side.

The workflow proves the three things a person would notice, on every build:
install, install again over the top (one entry in Add or Remove Programs, the
version follows), then uninstall with a database file planted beforehand and
check the file is still there afterwards.
