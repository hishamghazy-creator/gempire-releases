# gempire_sync — the ERP's offline engine

One Dart implementation of offline-first sync, shared by the Android app and the Windows desktop build.
The web ERP is untouched and stays online-only in v1.

The server half already exists and is live (`GET /sync/capabilities`, `GET /sync/changes`,
`POST /sync/mutations`). This package is the client half: the local database, the outbox, the
visibility sweep, and the meaning of every answer the server can give.

## What it guarantees

| Rule | Where it lives |
|---|---|
| A write is saved locally first and queued; the person sees "saved here · waiting", never a spinner or an error | `SyncEngine.editTask`, `LocalStore.queueTaskEdit` |
| Two people editing different fields of the same record both keep their change | server (`app/sync/merge.py`); the client only sends `changes` + `base_values` |
| The same field changed by someone else is a conflict: the server keeps its copy, the person keeps their own text on screen with the server's value beside it | `LocalStore.recordOutcome` |
| A write the server refuses stays visible with the server's own reason and is never retried forever | `LocalStore.recordOutcome` |
| A record the server stops returning for this person is removed from the mirror and its content is blanked in the file itself | `SyncEngine.sweep`, `LocalStore.hideMissing` |
| A refused write about a record that is no longer theirs still shows the person their own words, and nothing else about it | `LocalStore.refusedAndGone` |
| A second account on the same PC opens its own file and cannot read the first account's rows | `LocalStore.accountPath`, `wipeMirrorKeepOutbox` |
| The local file is encrypted at rest (SQLCipher) when a key is supplied, and refuses to open if this build has no SQLCipher | `LocalStore.open` |

## Layout

```
lib/src/models.dart      wire types (capabilities, change items, outbox ops, mutation outcomes)
lib/src/transport.dart   SyncTransport (the test seam) + HttpSyncTransport (the real API)
lib/src/store.dart       the SQLite mirror, the outbox, the blanking rules
lib/src/engine.dart      pull, sweep, push, sync
bin/gsync.dart           command-line harness used to drive the engine against the real API
test/                    unit tests (fake server) + the SQLCipher test
demo.sh                  the real-API run: offline write, merge, conflict, refusal
```

## Order of a sync

1. **pull** — incremental, per entity type, by cursor.
2. **sweep** — re-read the full visible list per entity type and blank anything that no longer
   comes back. This is what makes losing access look like a deletion instead of stale data.
3. **push** — the outbox, in order, one operation at a time (the operation id makes a retry safe).
4. **pull + sweep again** for whatever the push touched, so the screen ends on server truth.

The sweep is a full re-read today. At this data size (hundreds of rows, nine entity types) that is a
handful of requests; at scale the server should offer an ids-only sweep
(`GET /sync/ids?entity_type=`) so it costs one small response per type.

## Running the tests

```
GEMPIRE_SQLITE=libsqlite3.so.0 dart test
```

On a bare Dart VM nothing provides SQLite; the tests name the library explicitly (the Flutter app gets
it, and SQLCipher, from `sqlite3_flutter_libs` / `sqlcipher_flutter_libs`). To run the encryption test
for real, point `GEMPIRE_SQLCIPHER` at a SQLCipher library:

```
GEMPIRE_SQLITE=libsqlite3.so.0 \
GEMPIRE_SQLCIPHER=/path/to/libsqlcipher.so \
dart test
```

## In the app (not in this package)

* the native SQLite/SQLCipher libraries (`sqlite3_flutter_libs`, `sqlcipher_flutter_libs`);
* the key: derived from the person's local PIN and held in Windows DPAPI / Credential Manager, never
  written into the database or a config file;
* the screens: Work Station board, My Work, task card, notifications, leave request.
