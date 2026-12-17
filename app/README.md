# G-EMPIRE ERP — desktop client (offline-first)

Flutter desktop app carrying `gempire_sync`, the same engine the Android app uses. The web ERP is
untouched and stays online-only in v1.

## What works in this build

* Sign in once online; after that the app opens with a PIN, with or without internet.
* The PIN derives the key for the local database, which is SQLCipher-encrypted. The key never
  touches disk; the PIN itself is only stored as a verifier.
* Work Station screen: the tasks assigned to this person, their status, and the sync state of each
  one (`synced`, `saved here · waiting`, `not saved · conflict`, `not saved · refused`).
* Edits are saved locally first and queued; a 30-second sync pushes them when the line is back.
* A record that stops being theirs disappears from the list, its content is blanked in the local
  file, and any write they had queued about it stays visible as their own text with the server's
  reason.
* Signing out wipes the local mirror and keeps the queue.

## Not wired yet

Board columns by stage, the full task card (comments, attachments, approvals), notifications, the
leave/permission request form. Those are the next screens, in that order.

## Run and test

```
flutter pub get
flutter test                      # needs GEMPIRE_SQLITE on a bare Linux VM, see below
flutter run -d linux              # needs clang, ninja and the GTK 3 dev headers
```

On this build machine the Linux desktop target cannot link (no clang, ninja or GTK dev headers, and
no root to install them), so the app is proven by `flutter analyze`, the test suite and a golden
render of the Work Station screen. Windows packaging is described in `../docs/windows-build.md`, and how a new version reaches an
office PC in `../docs/desktop-updates.md`.
