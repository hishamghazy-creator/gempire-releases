# How a new version reaches an office PC

The rule is the one he already set for the Android app: a new version arrives
through an update button inside the app, and nobody is asked to download a
version by hand. He said it twice, and it has to hold for Windows the same way.

The pieces below exist in this tree or are one screen of Dart away from
existing; each says which.

## The shape of it

```
   build                    GitHub release                     office PC
   -----                    --------------                     ---------
   workflow (publish)  -->  desktop-v1.3.137/                  app starts
                            G-Empire-ERP-Setup-1.3.137-12.exe -> reads latest.json
                            desktop-latest/latest.json  ---->  compares
                                                               -> downloads the setup
                                                               -> checks sha256
                                                               -> updater.ps1
                                                               -> app restarts
```

Two releases in `hishamghazy-creator/gempire-releases`:

* `desktop-v<version>` holds the setup exe for that version and never changes
  after it is published. This is what a rollback or a reinstall fetches.
* `desktop-latest` holds `latest.json` and nothing else worth installing; it is
  overwritten on every release. It is the pointer, and the only URL the app has
  to know.

Neither release is allowed to become the repository's "latest" release
(`--latest=false` in the workflow). The same repository publishes the Android
APK, and the Android app reads `releases/latest`; a desktop release quietly
becoming "latest" would break the phones' updater. That is also why the channel
pointer has its own tag instead of using `releases/latest/download/...`.

Both are in a public repository, so the downloads need no token, no account and
no `gh` login on the PC.

The pointer:

```
https://github.com/hishamghazy-creator/gempire-releases/releases/download/desktop-latest/latest.json
```

Deliberately not `releases/latest/download/latest.json`: that resolves to the
newest release in the whole repository, which is also where the Android APKs
go. One Android release would take the desktop channel down with it.

`latest.json`, as the workflow writes it:

```json
{
  "channel": "windows-desktop",
  "version": "1.3.137",
  "build": 12,
  "display": "1.3.137 (12)",
  "file": "G-Empire-ERP-Setup-1.3.137-12.exe",
  "url": "https://github.com/hishamghazy-creator/gempire-releases/releases/download/desktop-v1.3.137/G-Empire-ERP-Setup-1.3.137-12.exe",
  "sha256": "…",
  "size": 41234567,
  "min_supported": "1.0.0",
  "revoked": [],
  "published_at": "2026-12-17T09:00:00Z",
  "commit": "…"
}
```

`revoked` is a list of versions that must not run. `min_supported` is the oldest
version still allowed to talk to the current server. Both are edited by hand in
the release notes file before publishing, and both are already in the manifest
the workflow generates.

## What the app does

Once per launch and then every six hours, in the background, never blocking
work:

1. `GET latest.json`, ten second timeout, and a failure is silent. The app is
   offline-first; an update check that cannot reach GitHub is not an error the
   person should see.
2. Strip a leading UTF-8 BOM before `jsonDecode`. PowerShell 5.1 writes one when
   it writes UTF-8, and a BOM makes Dart's decoder throw. The workflow uses
   PowerShell 7, which does not, but the guard costs one line.
3. Compare `(version, build)` with the running build: three integers, then the
   build counter. Never compare the strings. If the manifest is not strictly
   greater, there is nothing to do, and nothing is offered.
4. If the running version is in `revoked`, or below `min_supported`, say so once
   and offer the update. Do not refuse to work: queued writes are the whole
   point of the offline design, and a blocked client cannot even hand them over.
5. If a newer version is offered, show it the way the Android app does: the
   version, what changed, and an update button with a Windows-style progress
   bar, plus a cancel. He asked for exactly that on the Android app.
6. Download the setup into `%LOCALAPPDATA%\G-Empire\ERP\updates`, check its
   size and SHA-256 against the manifest, then hand it to the updater and exit.

Two guards, both from bugs that already happened on the Android app:

* **No update loop.** Remember the last version offered (`last_offered` in
  secure storage). If the running build is already that version and the
  manifest still offers it, stop offering it for this launch and log it. The
  Android app got stuck in an update loop once; a loop here would be a person
  clicking the same button forever.
* **The build must say what it is.** The workflow passes
  `--dart-define=GEMPIRE_VERSION=<pubspec version>`; read it with
  `const String.fromEnvironment('GEMPIRE_VERSION', defaultValue: 'dev')`. A
  build that cannot report its own version cannot be compared, and that is the
  shape of the other Android bug (1.3.60 shipped without the server address and
  nobody noticed until it could not reach the server).

And two the app owes the updater, so a version that already failed on this PC is
not installed again by itself, and the person is never left locked out:

* **Respect `rolled-back-versions.txt`, and leave a door open.** Before
  auto-installing, skip any version listed there. Then offer it anyway, by hand,
  in two places:
  * on the update screen, as "install this version anyway" beside the version it
    skipped;
  * on the screen that says the local data was written by a newer version, as
    the button that installs that newer version.

  The second one is the one that matters. A rollback after a schema change
  leaves the person on the old build holding a file the new build wrote, so
  without that button the skip list turns loop protection into a lockout: the
  data they can see and the version that wrote it are both out of reach.

  A rollback is allowed to be wrong. A full disk, an interrupted copy, a PC that
  was slow enough to miss the heartbeat once. The person needs a way back to the
  build that failed, and the block therefore lives in the app's automatic offer
  only: neither `updater.ps1` nor `install.ps1` reads that list, so a
  hand-started install always goes through. That is what makes the door real
  rather than decorative.
* **Write the heartbeat.** On the first frame that shows a screen, and not on
  the loading spinner, write
  `%LOCALAPPDATA%\G-EMPIRE\started.txt` with the version and a UTC timestamp.
  `app/lib/main.dart` does this now, in `_markStartedOk`. It is the only
  evidence the updater has that a new build actually works, as opposed to merely
  being alive.

Handing over, with no console window (see below):

```dart
final root = Directory('${Platform.environment['LOCALAPPDATA']}\\G-EMPIRE');
await Process.start(
  'wscript.exe',
  ['//nologo', '${root.path}\\updater.vbs', setupPath, Platform.resolvedExecutable],
  mode: ProcessStartMode.detached,
);
exit(0);
```

## The update itself

`%LOCALAPPDATA%\G-EMPIRE\` holds:

```
app\                        the running version (gempire_desktop.exe, data\, sqlite3.dll)
app.previous\               the version it replaced, kept for a rollback
app.new\                    staging, only while an update is running
updater.ps1                 replaces app, or puts app.previous back
updater.vbs                 runs updater.ps1 with no console window
rollback.cmd                a person's way back, for the desktop or the Start menu
install.ps1 / install.cmd   first install on a PC
update.log                  every decision the updater made, with times
started.txt                 written by the app on its first real screen
last-rollback.txt           why the last automatic rollback happened
rolled-back-versions.txt    versions that failed on this PC
```

Why it is laid out like this:

* **Per user, no administrator.** Everything is under `%LOCALAPPDATA%`, so an
  update needs no UAC prompt. An office PC where staff cannot approve an
  elevation prompt would otherwise never update.
* **The updater is a separate process, and the setup is what replaces the
  program.** A process cannot overwrite the files it is running from, and
  Windows locks the exe and every loaded DLL. `updater.ps1` waits for
  `gempire_desktop` to be gone (up to two minutes), keeps the setup that
  installed the running version as `previous-setup.exe`, then runs the new
  setup silently. Inno replaces the program in place, writes its own uninstall
  record and creates the shortcuts, so there is no folder for us to swap and no
  half-replaced build to leave behind. The database is outside the program
  folder and is never part of either step.
* **No black window.** He objected to console windows on the Android app's
  Windows sibling, and a `cmd` flash on every update is exactly that. The app
  starts `wscript.exe updater.vbs`, which starts PowerShell with
  `-WindowStyle Hidden`. Nothing is shown. `install.cmd` and `rollback.cmd` do
  show a console on purpose: a person runs those.
* **No mark-of-the-web on an update.** The app downloads the setup itself and
  writes the bytes, so Windows does not tag the file as downloaded, and
  `Unblock-File` runs on it anyway before it is started. The first manual
  install is different: a setup downloaded in a browser does get the tag, and an
  unsigned exe means "Windows protected your PC" once. That is a real cost of
  shipping unsigned, and it belongs in a conversation with him, not in a note
  telling people to click past security prompts.
* **Data is not in `app`.** The SQLCipher database lives in
  `%LOCALAPPDATA%\G-Empire\ERP\data`, so replacing the program cannot lose a
  queued
  write.

## Rollback, three ways

1. **Automatic, when the new build does not work.** The updater deletes any old
   heartbeat, starts the new version, and waits up to 120 seconds for
   `started.txt` to appear. It rolls back when the new process exits inside the
   window with a non-zero code (a missing DLL, a crash on start), and also when
   the process is still alive at the end of the window but never wrote the
   heartbeat. In that second case it closes the app, copies `app.previous` back
   over `app` and starts the previous version. An exit code of 0 before the
   heartbeat is the person closing the window, and the update stands. A
   heartbeat is the update working, whatever happens after it.

   Every automatic rollback writes `last-rollback.txt` (time, version, reason)
   and adds the version to `rolled-back-versions.txt`, so the app will not
   install that same build on this PC again on its own.

   Why a heartbeat and not just the exit code: the case that actually happens is
   not a clean crash. It is a build that starts, stays alive and draws nothing
   usable, and the person is left staring at it with no way out. An exit-code
   watchdog cannot see that at all, which is the whole reason for the file.
2. **By hand, when the new build starts but is worse.**
   `%LOCALAPPDATA%\G-EMPIRE\rollback.cmd`, or a shortcut to it in the Start
   menu. It installs `previous-setup.exe` silently and restarts. One previous
   version is kept, so a rollback is always one step.
3. **By the channel, when a version must not run at all.** Put the version in
   `revoked` in `latest.json`. Every client that reaches the channel is told its
   version is withdrawn and is offered the current one. This is the lever to pull
   from Cairo without touching a PC, and it is the reason the pointer is a file
   we can edit rather than a build number baked into the app.

What a rollback can promise about the database. The local file is shared across
versions, so the engine guards it at open, and that guard is in:

* it stamps `meta.schema_version` and `PRAGMA user_version` when it opens a
  file, and refuses a file written by a newer build on whichever of the two is
  higher, so a file written by a build that knew only one of them is still
  caught;
* it also refuses a file that is missing a column this build reads, which is the
  case the renamed-column experiment exposed;
* and it closes the file if migration throws, so a failed migrate cannot leave a
  half-open file behind.

A refusal is the honest failure, and it is a dead end for the person: the screen
says the file was written by a newer version, and the "install that version"
button described above is how they get out. So the rollback promise covers the
database as well as the code, within the rule below.

**Standing constraint, for as long as rollback exists: local schema changes are
additive only.** Add columns and tables. Never rename a column, never drop one.
An additive change opens fine in the older build, which simply does not know
about the new column. A rename used to fail silently: the older build opened the
file, read the old name, found nothing, and showed an empty field. That was
tested rather than assumed - a renamed column opened with no error and the task
came up with a blank title. The column check above now turns that into a
refusal, which is better than a lie and still worse than nothing, because a
refusal is the lockout the door exists for.

So the two things are for two different jobs. Additive-only is what keeps the
lockout rare. The door is for the times the rule is broken anyway.

## Version scheme

The same numbers the rest of the ERP uses. The web and the Android app have run
`1.1.0`, then `1.3.13` through `1.3.137`: three numbers, patch bumped for every
shipped release, minor bumped for a batch. The desktop client carries the same
three numbers as the release it belongs to, plus a build counter of its own:

```
version: 1.3.137+12     in app/pubspec.yaml
shown as               1.3.137 (12)
```

* The first three numbers are the ERP release. A desktop build that ships with
  web and Android `1.3.137` is also `1.3.137`, so one number names the state of the
  whole system on a support call.
* The number after `+` is this app's own counter. It goes up by one on every
  published desktop build, even when the ERP number does not change, and is
  never reused.
* Flutter writes both into the exe: `FILEVERSION 1,3,137,12` in Properties,
  Details, because `app/windows/runner/CMakeLists.txt` already passes
  `FLUTTER_VERSION_MAJOR/MINOR/PATCH/BUILD` to `Runner.rc`. So a person can read
  the version off the file without opening the app, and the updater can read it
  with `(Get-Item $exe).VersionInfo.FileVersion`.
* The workflow reads that one line for the artifact name, the version stamp and
  the manifest, and refuses anything that is not `MAJOR.MINOR.PATCH+BUILD`.
* Comparison is `(major, minor, patch, build)`, integers, left to right. A build
  is only ever replaced by a strictly greater one, except by an explicit
  rollback.

The version number must also be visible inside the app, which is his standing
requirement for web and mobile. The screen that shows it belongs to whoever owns
`app/lib/src/screens/`; the value is already compiled in as `GEMPIRE_VERSION`.

## Before publishing a desktop version

1. `app/pubspec.yaml` version bumped, and `app/pubspec.lock` regenerated and
   committed. The publish job refuses a lock that does not match.
2. The `windows` job green, with `SQLCipher library in the bundle: sqlite3.dll`
   in its log and no OpenSSL warning.
3. Download the artifact, run `install.cmd` on one office PC, sign in, edit a
   task offline, come back online and watch it sync. This is the check that
   would have caught the Android 1.3.60 release.
4. Run the workflow by hand with `publish` ticked.
5. Watch one PC take the update, then confirm the version it reports is the one
   that was published.

## What is still missing, in order

The engine side is no longer on this list. The schema stamp described above has
landed, and the rollback promise now covers the database as well as the code.

The Dart side of the update path has landed too. `app/lib/src/updater.dart`
reads `latest.json`, compares `(major, minor, patch, build)` against the build
it is running, downloads the package, checks its size and its SHA-256 against
the manifest, and only then hands it to `updater.vbs`. `app/lib/src/widgets/
update_banner.dart` is the strip that offers it. Three rules it keeps:

* nothing is installed without a press - a check that finds a new version
  changes a word on screen and nothing else;
* a package whose size or hash does not match is deleted, never installed;
* a version that must not keep running (listed in `revoked`, or below
  `min_supported`) is not offered as a choice, and the strip has no "later".

It checks once at launch and every six hours after that, plus once when the
machine wakes. The person works on this PC all day, so this is a background
check, not a poll: the request is a few hundred bytes.

What is still missing:

1. The two doors that override the rollback list. The app now reads
   `rolled-back-versions.txt` and does not offer a build this PC already rolled
   back, so the nag is gone; what is missing is the deliberate way past it when
   the person wants to try that build again anyway. The updater records
   `1.3.138+1` now rather than `1.3.138`, so a fixed build of the same release
   is not suppressed by an older failure - and an entry written by the older
   build still suppresses the release it names.
2. A progress screen. The strip shows a percentage and a bar while the package
   downloads; there is no separate screen for it.
3. Code signing, if the "unknown publisher" line in the first install's dialog
   ever bothers him. It is not needed for the update path, and a certificate
   costs money every year, which he has said he does not want to spend.
