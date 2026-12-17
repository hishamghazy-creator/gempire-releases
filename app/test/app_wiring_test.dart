/// Wiring tests: the desktop app driving the real engine, real SQLite and a
/// fake server. This is the "does the app actually carry the engine" proof
/// that runs without a GPU, a window or a network.
library;

import 'dart:ffi';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/secure_store.dart';
import 'package:gempire_desktop/src/strings.dart';
import 'package:gempire_sync/gempire_sync.dart';
import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart';

/// In-memory stand-in for the OS key store (DPAPI on Windows).
class FakeSecureStore extends SecureStore {
  final Map<String, String> data = {};

  @override
  Future<String?> get token async => data['token'];
  @override
  Future<void> setToken(String? value) async {
    if (value == null) {
      data.remove('token');
    } else {
      data['token'] = value;
    }
  }

  @override
  Future<Map<String, dynamic>?> get account async => null;
  @override
  Future<void> setAccount(Map<String, dynamic>? value) async {}
  @override
  Future<String?> get server async => data['server'];
  @override
  Future<void> setServer(String value) async => data['server'] = value;
  @override
  Future<bool> get hasPin async => data.containsKey('pin') || await hasLegacyPin;

  @override
  Future<String> setPin(String pin) async {
    data['pin'] = pin;
    return 'plain-key-for-test';
  }

  @override
  Future<String?> unlock(String pin) async => data['pin'] == pin ? 'plain-key-for-test' : null;

  // The base class reaches the real OS key store for these, which never answers
  // in a widget test: the fake has to answer them too, or "start fresh" hangs
  // instead of doing what the test is watching for.
  @override
  Future<bool> get hasLegacyPin async => data.containsKey('pin_check');

  @override
  Future<void> forgetLegacyRecord() async {
    data.remove('pin_salt');
    data.remove('db_salt');
    data.remove('pin_check');
  }

  @override
  Future<void> forget() async {
    data.remove('pin');
    await forgetLegacyRecord();
  }
}

/// The smallest server that behaves like the ERP's sync endpoints.
class FakeServer implements SyncTransport {
  final List<String> directCalls = [];
  final List<String> createdCorrectionOps = [];
  final List<String> createdLeaveOps = [];

  FakeServer() {
    for (final task in [
      {'task_id': 1, 'title': 'كتابة سكريبت ريلز الشتاء', 'description': 'سكريبت 30 ثانية لحملة الشتاء', 'status': 'In Progress'},
      {'task_id': 2, 'title': 'تجميع صور الكاروسيل', 'description': 'خمس صور للمنتجات الجديدة', 'status': 'Task'},
    ]) {
      rows['task']!['${task['task_id']}'] = Map<String, dynamic>.from(task);
      versions['${task['task_id']}'] = 1;
      visible.add('${task['task_id']}');
    }
  }

  final Map<String, Map<String, Map<String, dynamic>>> rows = {
    'employee': {},
    'client': {},
    'service': {},
    'project': {},
    'monthly_plan': {},
    'workflow': {},
    'stage': {},
    'task': {},
    'notification': {},
    'attendance_correction': {},
    'hr_leave_request': {},
  };
  final Map<String, int> versions = {};
  final Set<String> visible = {};
  final Set<String> seen = {};
  bool online = true;

  @override
  Future<bool> ping() async => online;

  @override
  Future<Capabilities> capabilities() async => const Capabilities(
        protocolVersion: 2,
        pullTypes: ['task', 'employee', 'hr_leave_request', 'attendance_correction'],
        mutations: [
          MutationType(entityType: 'task', action: 'update'),
          MutationType(entityType: 'task', action: 'transition'),
          MutationType(entityType: 'task_comment', action: 'create'),
          MutationType(entityType: 'hr_leave_request', action: 'create'),
          MutationType(entityType: 'attendance_correction', action: 'create'),
        ],
      );

  @override
  Future<ChangePage> changes({required String entityType, String? cursor, int limit = 100}) async {
    final items = <ChangeItem>[];
    for (final entry in (rows[entityType] ?? {}).entries) {
      if (entityType == 'task' && !visible.contains(entry.key)) continue;
      items.add(ChangeItem(
        entityType: entityType,
        entityId: entry.key,
        version: versions[entry.key],
        updatedAt: DateTime.now().toUtc().toIso8601String(),
        changeKind: 'updated',
        data: entry.value,
      ));
    }
    return ChangePage(items: items, nextCursor: null);
  }

  @override
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async {
    if (!online) throw SyncCallException('offline');
    directCalls.add('$path $body');
    return {'ok': true};
  }

  @override
  Future<List<MutationOutcome>> mutate(List<OutboxOp> ops) async {
    final out = <MutationOutcome>[];
    for (final op in ops) {
      if (op.entityType == 'hr_leave_request' && op.action == 'create') {
        final key = (op.payload['client_operation_id'] as String?) ?? op.operationId;
        final body = (op.payload['body'] as Map).cast<String, dynamic>();
        final row = rows['hr_leave_request']![key] ??= {
          'leave_id': createdLeaveOps.length + 1,
          'user_id': 7,
          'start_date': body['start_date'],
          'end_date': body['end_date'],
          'reason': body['reason'],
          'status': 'requested',
          'client_operation_id': key,
          'requested_at': DateTime.now().toUtc().toIso8601String(),
        };
        createdLeaveOps.add(key);
        out.add(MutationOutcome(
          operationId: op.operationId,
          status: 'applied',
          data: Map<String, dynamic>.from(row),
          serverEntityId: '${row['leave_id']}',
        ));
        continue;
      }
      if (op.entityType == 'attendance_correction' && op.action == 'create') {
        // Idempotent the way the real server is: the client operation id is
        // the key, so a replay is the same request.
        final key = (op.payload['client_operation_id'] as String?) ?? op.operationId;
        createdCorrectionOps.add(key);
        final row = rows['attendance_correction']![key] ??= {
          'correction_id': createdCorrectionOps.toSet().toList().indexOf(key) + 1,
          'work_date': (op.payload['body'] as Map)['work_date'],
          'reason': (op.payload['body'] as Map)['reason'],
          'status': 'pending',
          'requested_at': DateTime.now().toUtc().toIso8601String(),
        };
        out.add(MutationOutcome(
          operationId: op.operationId,
          status: 'applied',
          data: Map<String, dynamic>.from(row),
          serverEntityId: '${row['correction_id']}',
        ));
        continue;
      }
      final row = rows[op.entityType]![op.entityId];
      if (row == null || !visible.contains(op.entityId)) {
        out.add(MutationOutcome(
            operationId: op.operationId,
            status: 'rejected',
            error: {'code': 'not_found', 'message': 'Task not found.'}));
        continue;
      }
      final changes = (op.payload['changes'] as Map).cast<String, dynamic>();
      final base = ((op.payload['base_values'] as Map?) ?? {}).cast<String, dynamic>();
      final conflicts = <String>[];
      final apply = <String, dynamic>{};
      changes.forEach((key, value) {
        if (row[key] == value) return;
        if (base[key] == row[key]) {
          apply[key] = value;
        } else {
          conflicts.add(key);
        }
      });
      if (conflicts.isNotEmpty) {
        out.add(MutationOutcome(
          operationId: op.operationId,
          status: 'conflict',
          data: Map<String, dynamic>.from(row),
          error: {'code': 'version_conflict', 'message': 'The record changed on the server.', 'conflicting_fields': conflicts},
        ));
        continue;
      }
      row.addAll(apply);
      versions[op.entityId] = (versions[op.entityId] ?? 1) + 1;
      out.add(MutationOutcome(
          operationId: op.operationId, status: 'applied', serverVersion: versions[op.entityId], data: row));
    }
    return out;
  }
}

void main() {
  late Directory tmp;
  late FakeServer server;
  late FakeSecureStore secure;

  setUpAll(() {
    open.overrideFor(OperatingSystem.linux,
        () => DynamicLibrary.open(Platform.environment['GEMPIRE_SQLITE'] ?? 'libsqlite3.so.0'));
  });

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('gempire-desktop-test');
    server = FakeServer();
    secure = FakeSecureStore();
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  AppState buildApp() {
    final app = AppState(
        secure: secure,
        storeOpener: (userId, key) async =>
            LocalStore.openForAccount(directory: tmp.path, userId: userId, key: null),
        // The same place the opener looks, so the recovery path deletes the
        // file this test actually made.
        accountPathFor: (userId) async => LocalStore.accountPath(tmp.path, userId),
        transportFactory: (baseUrl, token) => server,
    );
    addTearDown(app.dispose);
    return app;
  }

  String filePath(int userId) => LocalStore.accountPath(tmp.path, userId);

  testWidgets('start fresh that cannot delete the file changes nothing and says why', (tester) async {
    final old = LocalStore.openForAccount(directory: tmp.path, userId: 7, key: null);
    old.close();
    final raw = sqlite3.open(filePath(7));
    raw.execute('PRAGMA user_version = 99');
    raw.dispose();

    final app = buildApp();
    await app.load();
    app.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
    secure.bindAccount(7);

    expect(await app.choosePin('123456'), isFalse);
    expect(app.fileBlocked, isA<SchemaTooNewException>());
    expect(await secure.hasPin, isTrue, reason: 'the PIN record is written before the open fails');

    // What a held file looks like from here: the directory will not let it go.
    // On Windows the same failure comes from another copy of the program, a
    // backup agent or a virus scanner reading the file.
    Process.runSync('chmod', ['0555', tmp.path]);
    addTearDown(() => Process.runSync('chmod', ['0755', tmp.path]));

    await app.startFreshOnThisPc();

    expect(File(filePath(7)).existsSync(), isTrue, reason: 'the file was not deleted');
    expect(await secure.hasPin, isTrue, reason: 'and nothing was forgotten behind it');
    expect(app.error, Ar.startFreshFileBusy, reason: 'the person is told why');
    expect(app.fileBlocked, isA<SchemaTooNewException>(), reason: 'the panel can still explain itself');

    Process.runSync('chmod', ['0755', tmp.path]);
    await app.startFreshOnThisPc();
    expect(File(filePath(7)).existsSync(), isFalse);
    expect(await secure.hasPin, isFalse);
    expect(app.error, isNull, reason: 'the reason for the failed press is not still on the panel');
    expect(await app.choosePin('123456'), isTrue);
    expect(app.ready, isTrue);
  });

  testWidgets('start fresh on a corrupt file: the button does something', (tester) async {
    // A file that is not a database at all. The PIN is written before the open,
    // so without clearing it the person can never get back to the choose-a-PIN
    // step and the panel repeats itself for ever.
    File(filePath(7)).writeAsBytesSync(List<int>.filled(4096, 0x41));

    final app = buildApp();
    await app.load();
    app.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
    secure.bindAccount(7);

    expect(await app.choosePin('123456'), isFalse);
    expect(app.fileBlocked, isA<StoreKeyException>());
    expect(app.ready, isFalse);

    await app.startFreshOnThisPc();
    expect(File(filePath(7)).existsSync(), isFalse, reason: 'the corrupt file is gone');
    expect(await secure.hasPin, isFalse, reason: 'so the person is offered a new PIN again');

    expect(await app.choosePin('123456'), isTrue);
    expect(app.ready, isTrue);
    await app.syncNow();
    expect(app.tasks, isNotEmpty, reason: 'a fresh file pulls the work back');
  });

  testWidgets('start fresh on a file this build cannot read really starts fresh', (tester) async {
    // A file from a newer build: the open refuses, so there is no store to ask
    // for its path - which is exactly the case the button exists for.
    final old = LocalStore.openForAccount(directory: tmp.path, userId: 7, key: null);
    old.close();
    final raw = sqlite3.open(filePath(7));
    raw.execute('PRAGMA user_version = 99');
    raw.dispose();
    expect(File(filePath(7)).existsSync(), isTrue);

    final app = buildApp();
    await app.load();
    app.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
    secure.bindAccount(7);

    expect(await app.choosePin('123456'), isFalse);
    expect(app.fileBlocked, isA<SchemaTooNewException>());
    expect(app.ready, isFalse);

    // The button the panel offers.
    await app.startFreshOnThisPc();
    expect(File(filePath(7)).existsSync(), isFalse, reason: 'the file it could not read is gone');

    // And the person can work again, on a new file, with the same PIN.
    expect(await app.choosePin('123456'), isTrue);
    expect(app.ready, isTrue);
    await app.syncNow();
    expect(app.tasks, isNotEmpty, reason: 'a fresh file pulls the work back');
  });

  testWidgets('the app opens the local copy with a PIN and shows the assigned work', (tester) async {
    final app = buildApp();
    await app.load();
    app.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
    await app.choosePin('123456');
    await app.syncNow();

    expect(app.ready, isTrue);
    expect(app.tasks.map((t) => t.title), containsAll(['كتابة سكريبت ريلز الشتاء', 'تجميع صور الكاروسيل']));
    expect(app.tasks.every((t) => t.syncState == 'synced'), isTrue);
  });

  testWidgets('a write made offline is saved here and goes out when the line is back', (tester) async {
    final app = buildApp();
    await app.load();
    app.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
    await app.choosePin('123456');
    await app.syncNow();

    server.online = false;
    await app.syncNow();
    await app.editTask(1, title: 'كتابة سكريبت ريلز الشتاء (مسودتي)');

    final queued = app.tasks.firstWhere((t) => t.taskId == 1);
    expect(queued.title, 'كتابة سكريبت ريلز الشتاء (مسودتي)');
    expect(queued.syncState, 'pending');
    expect(app.queued, 1);

    server.online = true;
    await app.syncNow();
    expect(app.tasks.firstWhere((t) => t.taskId == 1).syncState, 'synced');
    expect(app.queued, 0);
  });

  testWidgets('losing the record while offline leaves the person their own text and nothing else', (tester) async {
    final app = buildApp();
    await app.load();
    app.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
    await app.choosePin('123456');
    await app.syncNow();

    server.online = false;
    await app.editTask(2, title: 'تجميع صور الكاروسيل (مسودتي)');
    server.online = true;
    server.visible.remove('2'); // the owner takes the task away meanwhile
    await app.syncNow();

    expect(app.tasks.map((t) => t.taskId), [1]);
    expect(app.refused.single.ownChanges['title'], 'تجميع صور الكاروسيل (مسودتي)');
    expect(app.refused.single.serverSays, 'Task not found.');
  });

  testWidgets('signing out wipes the mirror but keeps the queue', (tester) async {
    final app = buildApp();
    await app.load();
    app.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
    await app.choosePin('123456');
    await app.syncNow();
    server.online = false;
    await app.editTask(1, title: 'written with no line');

    await app.signOut();
    expect(app.tasks, isEmpty);
    final reopened = LocalStore.openForAccount(directory: tmp.path, userId: 7, key: null);
    expect(reopened.count('task'), 0);
    expect(reopened.queuedOps(), hasLength(1));
    reopened.close();
  });

  testWidgets('a correction request made offline goes out once, even if it is sent twice', (tester) async {
    final app = buildApp();
    await app.load();
    app.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
    await app.choosePin('123456');
    await app.syncNow();

    server.online = false;
    await app.syncNow();
    await app.requestCorrection(
      workDate: '2026-12-16',
      checkInAt: '2026-12-16T09:10:00',
      reason: 'النت كان قاطع الصبح',
    );
    expect(app.queuedCorrections, hasLength(1), reason: 'the claim is saved here with no line');
    expect(app.queuedCorrections.single.state, 'pending');

    server.online = true;
    await app.syncNow();
    expect(app.queuedCorrections.where((o) => o.state == 'pending'), isEmpty);
    expect(server.createdCorrectionOps, hasLength(1));

    // The same queue sent again must not become a second request: the client
    // operation id is the key on both sides.
    await app.syncNow();
    expect(server.createdCorrectionOps.toSet(), hasLength(1));
    expect(server.rows['attendance_correction'], hasLength(1));
  });

  testWidgets('a leave request the server answered shows once, with the decider\'s note', (tester) async {
    final app = buildApp();
    await app.load();
    app.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
    await app.choosePin('123456');
    await app.syncNow();

    server.online = false;
    await app.syncNow();
    await app.requestLeave(
      startDate: '2026-12-21',
      endDate: '2026-12-23',
      reason: 'سفر للعيلة في أسوان',
    );
    expect(app.leaveRequests, hasLength(1), reason: 'saved here, waiting for a line');
    expect(app.leaveRequests.single.state, 'pending');

    server.online = true;
    await app.syncNow();
    expect(server.rows['hr_leave_request'], hasLength(1), reason: 'the server took the request');

    // The coordinator declines it. That row is now the truth for this request.
    final row = server.rows['hr_leave_request']!.values.single;
    row['status'] = 'declined';
    row['decision_note'] = 'الأسبوع ده فيه تسليم، خلّيها بعد العيد';
    await app.syncNow();

    expect(app.leaves, hasLength(1));
    expect(app.leaves.single['status'], 'declined');
    expect(app.leaveRequests, isEmpty, reason: 'one request, one row: the queued copy is not shown beside it');
  });
}
