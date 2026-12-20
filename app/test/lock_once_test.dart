/// One sign-in per run.
///
/// The PIN opens this PC's encrypted file when the program starts, and nothing
/// the program does afterwards puts the gate back in front of the person: not
/// idleness, not the window going away, not the machine sleeping. The file
/// stays encrypted at rest and the queue stays in it.
///
/// The last two tests are the upgrade proof. They keep one key store and one
/// data folder across two separate AppStates, which is what an update leaves on
/// the PC: the PIN record written by the previous build, and the encrypted file
/// that build wrote. The new build has to open both, with the same PIN, and
/// find the unsent work where it left it.
library;

import 'dart:ffi';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/secure_store.dart';
import 'package:gempire_sync/gempire_sync.dart';
import 'package:sqlite3/open.dart';

/// The OS key store on this machine (DPAPI on Windows), held in memory so two
/// AppStates can share it the way two runs share the real one.
class MemoryKeyStore implements KeyValueStore {
  final Map<String, String> data = {};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
  @override
  Future<void> delete(String key) async => data.remove(key);
}

/// Nothing is reachable: these tests are about the lock, not the network.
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
  late MemoryKeyStore keys;

  setUpAll(() {
    open.overrideFor(OperatingSystem.linux,
        () => DynamicLibrary.open(Platform.environment['GEMPIRE_SQLITE'] ?? 'libsqlite3.so.0'));
  });

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('gempire-once');
    keys = MemoryKeyStore();
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  /// One run of the program against this PC's key store and data folder.
  AppState startRun() {
    final app = AppState(
      secure: SecureStore(keyStore: keys),
      // key: null on purpose: this process has plain SQLite, and these tests
      // are about the lock, not about encryption (the engine's encryption test
      // covers that with a SQLCipher library).
      storeOpener: (userId, key) async =>
          LocalStore.openForAccount(directory: tmp.path, userId: userId, key: null),
      transportFactory: (_, _) => OfflineTransport(),
    );
    return app;
  }

  testWidgets('after the PIN opens the file, ten minutes of nothing does not lock it', (tester) async {
    final app = startRun();
    await app.load();
    app.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
    app.secure.bindAccount(7);
    expect(await app.choosePin('123456'), isTrue);
    expect(app.unlockedThisRun, isTrue);

    await app.addComment(1, 'written with no line');
    expect(app.queued, 1);

    // The program's own timers get their chance: the sync timer fires every
    // thirty seconds, and a suspended machine would show up as one very late
    // tick. Ten minutes of clock, twenty timer fires, no gate.
    await tester.pump(const Duration(minutes: 10));

    expect(app.locked, isFalse, reason: 'the PIN was given; nothing asks for it again');
    expect(app.ready, isTrue, reason: 'the database is still open');
    expect(app.queued, 1);
    app.dispose();
  });

  testWidgets('the window going away sends what is queued and does not lock', (tester) async {
    final app = startRun();
    await app.load();
    app.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
    app.secure.bindAccount(7);
    await app.choosePin('123456');
    await app.addComment(1, 'written with no line');

    // What the shell does on hidden / paused / detached.
    await app.pushQueued();

    expect(app.locked, isFalse, reason: 'switching to another program is not a sign-in');
    expect(app.ready, isTrue);
    expect(app.queued, 1, reason: 'nothing was sent, and nothing was dropped');
    app.dispose();
  });

  testWidgets('the moon button still locks, and the queue is there when it opens again', (tester) async {
    final app = startRun();
    await app.load();
    app.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
    app.secure.bindAccount(7);
    await app.choosePin('123456');
    await app.addComment(1, 'written with no line');
    expect(app.queued, 1);

    // He pressed it. That is the one lock left.
    app.lockNow();
    expect(app.locked, isTrue);
    expect(app.ready, isFalse, reason: 'the database is closed, so the key is gone from this process');
    expect(app.tasks, isEmpty);

    await app.unlock('123456');
    expect(app.locked, isFalse);
    expect(app.queued, 1, reason: 'locking must not cost the person their unsent work');
    app.dispose();
  });

  testWidgets('the next run asks for the PIN again and opens the same file', (tester) async {
    // Run one: choose a PIN, write something that cannot be sent.
    final first = startRun();
    await first.load();
    first.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
    first.secure.bindAccount(7);
    // Saved the way a sign-in saves it, so the next run starts as the same
    // person with the same file.
    await first.secure.setAccount(first.account!);
    expect(await first.choosePin('123456'), isTrue);
    await first.addComment(1, 'written with no line');
    expect(first.queued, 1);
    first.lockNow();
    first.dispose();

    // Run two: a new process over the same key store and the same folder. This
    // is the state an update leaves behind, and it must still open.
    final second = startRun();
    await second.load();
    expect(second.locked, isTrue, reason: 'a new run starts behind the gate');
    expect(second.ready, isFalse);

    expect(await second.unlock('123456'), isTrue);
    expect(second.locked, isFalse);
    expect(second.queued, 1, reason: 'the unsent work is where the last run left it');
    second.dispose();
  });

  testWidgets('a wrong PIN still does not open the file', (tester) async {
    final first = startRun();
    await first.load();
    first.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
    first.secure.bindAccount(7);
    await first.secure.setAccount(first.account!);
    expect(await first.choosePin('123456'), isTrue);
    first.lockNow();
    first.dispose();

    final second = startRun();
    await second.load();
    expect(await second.unlock('654321'), isFalse);
    expect(second.ready, isFalse);
    expect(second.locked, isTrue);
    second.dispose();
  });
}
