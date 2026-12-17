/// Locking the app, end to end through AppState: the queue survives the lock
/// and the same PIN opens it again.
library;

import 'dart:ffi';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/secure_store.dart';
import 'package:gempire_sync/gempire_sync.dart';
import 'package:sqlite3/open.dart';

class MemoryKeyStore implements KeyValueStore {
  final Map<String, String> data = {};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
  @override
  Future<void> delete(String key) async => data.remove(key);
}

/// Nothing is reachable: this test is about the lock, not about the network.
class OfflineTransport implements SyncTransport {
  @override
  Future<bool> ping() async => false;
  @override
  Future<Capabilities> capabilities() async => throw StateError('offline');
  @override
  Future<ChangePage> changes({required String entityType, String? cursor, int limit = 100}) async =>
      throw StateError('offline');
  @override
  Future<List<MutationOutcome>> mutate(List<OutboxOp> ops) async => throw StateError('offline');
  @override
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async =>
      throw StateError('offline');
}

void main() {
  late Directory tmp;

  setUpAll(() {
    open.overrideFor(OperatingSystem.linux,
        () => DynamicLibrary.open(Platform.environment['GEMPIRE_SQLITE'] ?? 'libsqlite3.so.0'));
  });

  setUp(() => tmp = Directory.systemTemp.createTempSync('gempire-idle'));
  tearDown(() => tmp.deleteSync(recursive: true));

  AppState buildApp() {
    final app = AppState(
      secure: SecureStore(keyStore: MemoryKeyStore()),
      // key: null on purpose: this process has plain SQLite, and this test is
      // about the lock, not about encryption (the engine's encryption test
      // covers that with a SQLCipher library).
      storeOpener: (userId, key) async =>
          LocalStore.openForAccount(directory: tmp.path, userId: userId, key: null),
      transportFactory: (baseUrl, token) => OfflineTransport(),
    );
    addTearDown(app.dispose);
    return app;
  }

  testWidgets('an idle app locks, and the queue is still there when it opens again', (tester) async {
    final app = buildApp();
    await app.load();
    app.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
    app.secure.bindAccount(7);
    await app.choosePin('123456');
    expect(app.ready, isTrue);

    await app.addComment(1, 'written with no line');
    expect(app.queued, 1);

    expect(app.tickIdle(DateTime.now().add(const Duration(minutes: 6))), isTrue);
    expect(app.locked, isTrue);
    expect(app.ready, isFalse, reason: 'the database is closed, so the key is gone from this process');
    expect(app.tasks, isEmpty);

    await app.unlock('123456');
    expect(app.locked, isFalse);
    expect(app.queued, 1, reason: 'locking must not cost the person their unsent work');
  });

  testWidgets('a touch keeps the app open', (tester) async {
    final app = buildApp();
    await app.load();
    app.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
    app.secure.bindAccount(7);
    await app.choosePin('123456');

    app.noteActivity();
    expect(app.tickIdle(DateTime.now().add(const Duration(minutes: 1))), isFalse);
    expect(app.locked, isFalse);
  });

  testWidgets('four digits is refused at the point it is set', (tester) async {
    final app = buildApp();
    await app.load();
    app.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
    app.secure.bindAccount(7);

    expect(await app.choosePin('12345'), isFalse, reason: 'one digit short of the minimum');
    expect(app.error, contains('6'));
    expect(app.ready, isFalse);
  });
}
