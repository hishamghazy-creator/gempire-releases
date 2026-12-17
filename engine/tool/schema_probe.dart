/// The four cases that decide whether a rollback can hurt the person's data.
/// Run: GEMPIRE_SQLITE=libsqlite3.so.0 dart run tool/schema_probe.dart
library;

import 'dart:ffi';
import 'dart:io';

import 'package:gempire_sync/gempire_sync.dart';
import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart';

var failures = 0;

void check(String label, bool ok, String detail) {
  print('${ok ? 'PASS' : 'FAIL'}  $label: $detail');
  if (!ok) failures++;
}

void main() {
  open.overrideFor(OperatingSystem.linux,
      () => DynamicLibrary.open(Platform.environment['GEMPIRE_SQLITE'] ?? 'libsqlite3.so.0'));

  String freshFile(Directory dir, String name) {
    final path = '${dir.path}/$name';
    final store = LocalStore.open(path: path, key: null);
    store.upsertEntity(const ChangeItem(
      entityType: 'task',
      entityId: '1',
      version: 1,
      updatedAt: '2026-12-17T00:00:00Z',
      changeKind: 'created',
      data: {'task_id': 1, 'title': 'the words the person typed', 'status': 'Task', 'due_date': '2026-12-20'},
    ));
    store.close();
    return path;
  }

  Object? openOutcome(String path) {
    try {
      final s = LocalStore.open(path: path, key: null);
      s.close();
      return null;
    } catch (e) {
      return e;
    }
  }

  final dir = Directory.systemTemp.createTempSync('schema-probe');

  var path = freshFile(dir, 'added.db');
  var db = sqlite3.open(path);
  db.execute('ALTER TABLE task ADD COLUMN future_column TEXT');
  db.dispose();
  var e = openOutcome(path);
  check('added column opens', e == null, e == null ? 'no refusal' : '$e');

  path = freshFile(dir, 'renamed.db');
  db = sqlite3.open(path);
  db.execute('ALTER TABLE task RENAME COLUMN title TO title_v2');
  db.dispose();
  e = openOutcome(path);
  check('renamed column refused', e is SchemaMismatchException, '${e.runtimeType}: $e');

  path = freshFile(dir, 'dropped.db');
  db = sqlite3.open(path);
  db.execute('ALTER TABLE task DROP COLUMN due_date');
  db.dispose();
  e = openOutcome(path);
  check('dropped column refused', e is SchemaMismatchException, '${e.runtimeType}: $e');

  path = freshFile(dir, 'stamped.db');
  db = sqlite3.open(path);
  db.execute("INSERT INTO meta(key, value) VALUES('schema_version', '99') "
      "ON CONFLICT(key) DO UPDATE SET value = excluded.value");
  db.execute("INSERT INTO meta(key, value) VALUES('a_newer_build_wrote_this', 'yes') "
      "ON CONFLICT(key) DO UPDATE SET value = excluded.value");
  final before =
      db.select('SELECT key, value FROM meta ORDER BY key').map((r) => '${r['key']}=${r['value']}').join(',');
  db.dispose();
  e = openOutcome(path);
  db = sqlite3.open(path);
  final after =
      db.select('SELECT key, value FROM meta ORDER BY key').map((r) => '${r['key']}=${r['value']}').join(',');
  final titles = db.select('SELECT title FROM task').map((r) => r['title']).join(',');
  db.dispose();
  check('stamp 99 refused', e is SchemaTooNewException, '${e.runtimeType}: $e');
  check('stamp 99 refused before any write', before == after, before == after ? 'meta untouched' : 'meta changed');
  check('rows still there', titles == 'the words the person typed', titles);

  if (e is LocalFileUnreadableException) {
    final message = e.message;
    check('message is a sentence, not a class name',
        !message.contains('Exception') && !message.contains('Bad state'), '"$message"');
  }

  dir.deleteSync(recursive: true);
  print(failures == 0 ? '\nALL CHECKS PASSED' : '\n$failures CHECK(S) FAILED');
  exit(failures == 0 ? 0 : 1);
}
