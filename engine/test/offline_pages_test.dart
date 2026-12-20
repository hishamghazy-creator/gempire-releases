/// What the local file keeps so a page can draw with no line.
///
/// The pull already carried the staff directory, the client book and the
/// client service lines - the protocol's own `pull_entity_types` lists them -
/// but nothing kept them in a shape a page could ask for, so every screen
/// fetched them live and threw them away. These are the cases that say the
/// three of them are now kept, read back, and kept honest when access changes;
/// and that the file they are kept in is one an older build still opens.
library;

import 'dart:convert';
import 'dart:io';

import 'package:gempire_sync/gempire_sync.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'support/fake_server.dart';
import 'support/sqlite_libs.dart';

late Directory tmp;

/// The rows the fake ERP returns for the three types the pages draw.
void seedPages(FakeServer server) {
  server.rows['employee']!.addAll({
    '7': {
      'user_id': 7,
      'name': 'منى عبد الرحمن',
      'department_id': 2,
      'organizational_role_id': 3,
      'job_title': 'مونتير',
      'phone': '01000000007',
      'is_active': true,
      'is_technical_administrator': false,
      'created_at': '2026-01-04T09:00:00Z',
    },
    '9': {
      'user_id': 9,
      'name': 'Ahmed Samir',
      'department_id': 2,
      'organizational_role_id': 4,
      'job_title': 'مصور',
      'is_active': true,
      'created_at': '2026-02-11T09:00:00Z',
    },
  });
  server.rows['client']!.addAll({
    '31': {
      'client_id': 31,
      'name': 'بيت الحلويات',
      'classification_tier_id': 1,
      'onboarding_status': 'Active',
      'status': 'Active',
      'account_manager_user_id': 7,
      'created_at': '2026-03-02T09:00:00Z',
      'phone': '01000000031',
    },
    '32': {
      'client_id': 32,
      'name': 'Nile Motors',
      'onboarding_status': 'Prospect',
      'status': 'Suspended',
      'created_at': '2026-04-19T09:00:00Z',
    },
  });
  server.rows['service']!.addAll({
    '5': {'service_line_id': 5, 'name': 'تصوير', 'status': 'active'},
    '6': {'service_line_id': 6, 'name': 'مونتاج', 'status': 'active'},
  });
}

LocalStore openStore({String? path}) => path == null
    ? LocalStore.openForAccount(directory: tmp.path, userId: 1)
    : LocalStore.open(path: path);

void main() {
  setUpAll(() => useSqliteLibrary(plainSqliteLibrary));

  setUp(() => tmp = Directory.systemTemp.createTempSync('gempire-offline-pages'));
  tearDown(() => tmp.deleteSync(recursive: true));

  group('the pull keeps what the pages draw', () {
    test('the staff directory, the client book and the service lines survive a sync and a reopen', () async {
      final server = FakeServer();
      seedPages(server);
      final store = openStore();
      final engine = SyncEngine(store: store, transport: server);
      final report = await engine.pull();

      expect(report['employee'], 2);
      expect(report['client'], 2);
      expect(report['service'], 2);
      expect(store.employees().map((e) => e['name']), containsAll(['منى عبد الرحمن', 'Ahmed Samir']));
      expect(store.clients().map((c) => c['name']), containsAll(['بيت الحلويات', 'Nile Motors']));
      expect(store.serviceLines().map((s) => s['name']), containsAll(['تصوير', 'مونتاج']));

      // The proof that matters: the file, not the process. Closed, opened
      // again, and read with the server gone.
      final path = store.path;
      store.close();
      final reopened = openStore(path: path);
      expect(reopened.employees(), hasLength(2));
      expect(reopened.client(31)?['name'], 'بيت الحلويات');
      expect(reopened.clients(status: 'Suspended').single['client_id'], 32);
      expect(reopened.serviceLines(), hasLength(2));
      reopened.close();
    });

    test('the row a page is given is the server\'s own copy, field for field', () async {
      final server = FakeServer();
      seedPages(server);
      server.rows['client']!['31']!['short_brief'] = 'حملة الشتاء';
      final store = openStore();
      await SyncEngine(store: store, transport: server).pull();

      final row = store.client(31)!;
      expect(row['short_brief'], 'حملة الشتاء', reason: 'a field this build never heard of still reaches the page');
      expect(row['account_manager_user_id'], 7);
      expect(row['onboarding_status'], 'Active');
      store.close();
    });

    test('a type the server does not carry is named as missing, not faked', () async {
      final store = openStore();
      final engine = SyncEngine(store: store, transport: _NarrowServer());
      await engine.capabilities(refresh: true);

      expect(engine.missingOfflineTypes, containsAll(['employee', 'client', 'service']));
      expect(store.employees(), isEmpty);
      expect(store.hasProjectedRows('employee'), isFalse);

      // And a server that carries them leaves nothing missing.
      final full = SyncEngine(store: store, transport: FakeServer());
      await full.capabilities(refresh: true);
      expect(full.missingOfflineTypes, isEmpty);
      store.close();
    });
  });

  group('access changes stay honest', () {
    test('a client the server stops returning is blanked in the file, and comes back with its content', () async {
      final server = FakeServer();
      seedPages(server);
      final store = openStore();
      final engine = SyncEngine(store: store, transport: server);
      await engine.pull();
      expect(store.client(32), isNotNull);

      server.rows['client']!.remove('32');
      await engine.sweep();
      expect(store.client(32), isNull, reason: 'a record this person may no longer see is not readable offline');
      expect(store.clients().map((c) => c['client_id']), isNot(contains(32)));

      // The content is gone from the file, not just from the answer: opening
      // the database and reading the row finds nothing.
      final path = store.path;
      store.close();
      final raw = sqlite3.open(path);
      final row = raw.select('SELECT name, server_data, hidden FROM client WHERE client_id = 32');
      expect(row.single['name'], isNull);
      expect(row.single['server_data'], isNull);
      expect(row.single['hidden'], 1);
      raw.dispose();

      final back = openStore(path: path);
      final again = SyncEngine(store: back, transport: server);
      server.rows['client']!['32'] = {'client_id': 32, 'name': 'Nile Motors', 'status': 'Active'};
      await again.pull();
      expect(back.client(32)?['name'], 'Nile Motors');
      back.close();
    });
  });

  group('opening never needs a write', () {
    test('a file that already has its projections is opened without writing one', () async {
      final path = '${tmp.path}/client-1.db';
      final server = FakeServer();
      seedPages(server);
      final first = openStore(path: path);
      await SyncEngine(store: first, transport: server).pull();
      first.close();

      // Every insert into the three tables now leaves a mark instead of
      // happening. The log is what makes this a proof rather than a hope: an
      // attempt that was swallowed by the backfill's own error handling would
      // still show up here.
      _logProjectionWrites(path, const ['employee', 'client', 'service_line']);

      final again = openStore(path: path);
      expect(again.employees(), hasLength(2));
      expect(again.clients(), hasLength(2));
      again.close();
      expect(_writeLog(path), isEmpty, reason: 'opening a complete file wrote nothing');
    });

    test('a backfill that cannot be written leaves the file readable and opens anyway', () {
      final path = '${tmp.path}/client-1.db';
      _writePreviousBuildFile(path);
      // The tables exist - as they do after any open of this build - and every
      // insert into `employee` fails. That is the full disk, made to happen at
      // the one moment this build writes on open.
      final raw = sqlite3.open(path);
      raw.execute('''
        CREATE TABLE employee(
          user_id INTEGER PRIMARY KEY, name TEXT, department_id INTEGER, role_id INTEGER,
          job_title TEXT, phone TEXT, is_active INTEGER, is_admin INTEGER, created_at TEXT,
          server_data TEXT, hidden INTEGER NOT NULL DEFAULT 0)
      ''');
      raw.execute(
        "CREATE TRIGGER disk_full BEFORE INSERT ON employee BEGIN SELECT RAISE(ABORT, 'disk full'); END",
      );
      raw.dispose();

      final store = openStore(path: path);
      // The file opened, and everything that was in it is readable.
      expect(store.task(42)?.title, 'لوحة إعلانية');
      expect(store.allOps().single.operationId, 'op-previous-build');
      // The projection could not be written, and says so by being empty rather
      // than by pretending.
      expect(store.employees(), isEmpty);
      store.close();

      // The row was pending, not absent: with the refusal lifted, the same
      // open projects it. That is what makes the empty answer above a refused
      // write rather than a backfill that quietly did nothing.
      final lifted = sqlite3.open(path);
      lifted.execute('DROP TRIGGER disk_full');
      lifted.dispose();
      final after = openStore(path: path);
      expect(after.employees().single['user_id'], 7);
      after.close();
    });
  });

  group('the file an older build opens', () {
    test('a file the previous build wrote keeps every row and gains the new tables', () {
      final path = '${tmp.path}/client-1.db';
      _writePreviousBuildFile(path);

      final store = openStore(path: path);
      // Everything that was in the file is still there, unchanged.
      expect(store.task(42)?.title, 'لوحة إعلانية');
      expect(store.allOps().single.operationId, 'op-previous-build');
      expect(store.meta('user'), '1');
      final count = _count(path, 'entity');
      expect(count, 3, reason: 'no mirror row was dropped by the migration');

      // And the rows the previous build pulled are readable without a sync,
      // because the backfill projected them from the mirror.
      expect(store.employees().single['name'], 'منى عبد الرحمن');
      expect(store.clients().single['client_id'], 31);
      expect(store.serviceLines().single['service_line_id'], 5);
      store.close();

      // The build that wrote it opens it again afterwards, with its own rows
      // and its own queue intact.
      _openAsPreviousBuild(path, expectOwnData: true);
    });

    test('the new build does not move the stamp, so the older build still opens what it wrote', () async {
      final path = '${tmp.path}/client-1.db';
      final server = FakeServer();
      seedPages(server);
      final store = openStore(path: path);
      await SyncEngine(store: store, transport: server).pull();
      store.setMeta('cursor:employee', '2');
      store.close();

      // The older build's own two refusals, run against the file this build
      // just wrote: the stamp it reads, and the columns it reads.
      _openAsPreviousBuild(path);
    });
  });
}

/// A server whose `pull_entity_types` is the list the deployed ERP answers
/// today: the pages' three types are not in it.
class _NarrowServer extends FakeServer {
  @override
  Future<Capabilities> capabilities() async => const Capabilities(
        protocolVersion: 2,
        pullTypes: ['project', 'monthly_plan', 'workflow', 'stage', 'task', 'notification'],
        mutations: [
          MutationType(entityType: 'task', action: 'update'),
          MutationType(entityType: 'notification', action: 'read'),
        ],
      );
}

int _count(String path, String table) {
  final db = sqlite3.open(path);
  try {
    return db.select('SELECT count(*) AS n FROM $table').single['n'] as int;
  } finally {
    db.dispose();
  }
}

/// The file exactly as build 1.3.144 wrote it: the same tables, the same
/// stamp, the same rows, and no table for the pages.
void _writePreviousBuildFile(String path) {
  final db = sqlite3.open(path);
  db.execute('''
    CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT);
    CREATE TABLE entity(
      entity_type TEXT NOT NULL, entity_id TEXT NOT NULL,
      version INTEGER, updated_at TEXT, data TEXT, server_data TEXT,
      hidden INTEGER NOT NULL DEFAULT 0,
      PRIMARY KEY(entity_type, entity_id));
    CREATE TABLE task(
      task_id INTEGER PRIMARY KEY,
      title TEXT, description TEXT, status TEXT, due_date TEXT,
      performer_user_id INTEGER, project_id INTEGER, stage_id INTEGER,
      server_version INTEGER, sync_state TEXT NOT NULL DEFAULT 'synced',
      sync_note TEXT, server_data TEXT, local_updated_at TEXT,
      hidden INTEGER NOT NULL DEFAULT 0);
    CREATE TABLE outbox(
      op_id TEXT PRIMARY KEY, entity_type TEXT, entity_id TEXT, action TEXT,
      payload TEXT, base_version INTEGER, state TEXT NOT NULL DEFAULT 'pending',
      attempts INTEGER NOT NULL DEFAULT 0, last_error TEXT, server_response TEXT,
      created_at TEXT, confirmed INTEGER NOT NULL DEFAULT 1,
      seq INTEGER NOT NULL DEFAULT 0);
    CREATE INDEX outbox_state ON outbox(state, created_at);
    CREATE INDEX outbox_entity ON outbox(entity_type, entity_id);
  ''');
  db.execute("INSERT INTO meta(key, value) VALUES('schema_version', '1')");
  db.execute("INSERT INTO meta(key, value) VALUES('user', '1')");
  db.execute('PRAGMA user_version = 1');

  final employee = jsonEncode({'user_id': 7, 'name': 'منى عبد الرحمن', 'department_id': 2});
  final client = jsonEncode({'client_id': 31, 'name': 'بيت الحلويات', 'status': 'Active'});
  final service = jsonEncode({'service_line_id': 5, 'name': 'تصوير', 'status': 'active'});
  db.execute(
    "INSERT INTO entity(entity_type, entity_id, version, updated_at, data, server_data, hidden) "
    "VALUES('employee', '7', 3, '2026-12-19T10:00:00Z', ?, ?, 0)",
    [employee, employee],
  );
  db.execute(
    "INSERT INTO entity(entity_type, entity_id, version, updated_at, data, server_data, hidden) "
    "VALUES('client', '31', 4, '2026-12-19T10:05:00Z', ?, ?, 0)",
    [client, client],
  );
  db.execute(
    "INSERT INTO entity(entity_type, entity_id, version, updated_at, data, server_data, hidden) "
    "VALUES('service', '5', 1, '2026-12-19T10:06:00Z', ?, ?, 0)",
    [service, service],
  );
  db.execute(
    "INSERT INTO task(task_id, title, status, sync_state, hidden) VALUES(42, 'لوحة إعلانية', 'Task', 'synced', 0)",
  );
  db.execute(
    "INSERT INTO outbox(op_id, entity_type, entity_id, action, payload, base_version, state, attempts, created_at, confirmed, seq) "
    "VALUES('op-previous-build', 'task', '42', 'update', '{\"changes\":{\"title\":\"لوحة\"}}', 1, 'pending', 0, '2026-12-19T10:07:00Z', 1, 1)",
  );
  db.dispose();
}

/// The previous build's open, reproduced: it refuses a stamp above its own,
/// and it refuses a table missing a column it reads. If this returns without
/// throwing, the older build opens the file this build wrote.
void _openAsPreviousBuild(String path, {bool expectOwnData = false}) {
  const previousSchemaVersion = 1;
  const previousColumns = <String, Set<String>>{
    'meta': {'key', 'value'},
    'entity': {'entity_type', 'entity_id', 'version', 'updated_at', 'data', 'hidden'},
    'task': {
      'task_id', 'title', 'description', 'status', 'due_date', 'performer_user_id',
      'project_id', 'stage_id', 'server_version', 'sync_state', 'sync_note',
      'server_data', 'local_updated_at', 'hidden',
    },
    'outbox': {
      'op_id', 'entity_type', 'entity_id', 'action', 'payload', 'base_version',
      'state', 'attempts', 'last_error', 'server_response', 'created_at',
    },
  };

  final db = sqlite3.open(path);
  try {
    final fromMeta = int.tryParse(
          db.select("SELECT value FROM meta WHERE key = 'schema_version'").isEmpty
              ? ''
              : '${db.select("SELECT value FROM meta WHERE key = 'schema_version'").single['value']}',
        ) ??
        0;
    final header = db.select('PRAGMA user_version').single.values.first as int;
    final stamp = fromMeta > header ? fromMeta : header;
    expect(stamp, lessThanOrEqualTo(previousSchemaVersion),
        reason: 'the older build refuses a file stamped above its own shape');
    expect(stamp, previousSchemaVersion);

    for (final entry in previousColumns.entries) {
      final present = db
          .select('PRAGMA table_info(${entry.key})')
          .map((r) => r['name'] as String)
          .toSet();
      expect(present.containsAll(entry.value), isTrue,
          reason: 'the older build refuses a table missing a column it reads: ${entry.key}');
    }

    if (expectOwnData) {
      // And it reads its own data back: the task it wrote and the queue it
      // left, in the file this build has since migrated.
      expect(db.select('SELECT title FROM task WHERE task_id = 42').single['title'], 'لوحة إعلانية');
      expect(db.select('SELECT op_id FROM outbox').single['op_id'], 'op-previous-build');
    }
  } finally {
    db.dispose();
  }
}

/// A table the triggers below write a row into, so a test can see whether an
/// insert was even attempted. The backfill swallows its own failures, so an
/// attempt is otherwise invisible.
void _logTable(Database db) {
  db.execute('CREATE TABLE IF NOT EXISTS projection_writes(marker TEXT)');
}

/// Every insert into [tables] leaves a mark instead of happening.
void _logProjectionWrites(String path, List<String> tables) {
  final db = sqlite3.open(path);
  try {
    _logTable(db);
    for (final table in tables) {
      db.execute(
        'CREATE TRIGGER mark_$table BEFORE INSERT ON $table '
        "BEGIN INSERT INTO projection_writes(marker) VALUES('$table'); END",
      );
    }
  } finally {
    db.dispose();
  }
}

List<String> _writeLog(String path) {
  final db = sqlite3.open(path);
  try {
    return db
        .select('SELECT marker FROM projection_writes')
        .map((r) => r['marker'] as String)
        .toList();
  } finally {
    db.dispose();
  }
}
