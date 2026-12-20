import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_sync/gempire_sync.dart';
import 'package:sqlite3/open.dart';

import 'app_wiring_test.dart' show FakeSecureStore, FakeServer;
import 'nav_manifest_test.dart' show payload;

class _Secure extends FakeSecureStore {
  Map<String, dynamic>? accountValue;
  @override
  Future<Map<String, dynamic>?> get account async => accountValue;
  @override
  Future<void> setAccount(Map<String, dynamic>? value) async =>
      accountValue = value;
}

/// A transport that answers the sign-in itself and has no line for anything
/// else. `signIn` reaches the login through the same factory the engine uses,
/// so the two have to coexist here.
class _LoginTransport extends HttpSyncTransport {
  _LoginTransport({required super.baseUrl, super.sessionToken, required this.reply});

  Map<String, dynamic> reply;

  @override
  Future<Map<String, dynamic>> login(String email, String password) async {
    sessionToken = 'fresh-session';
    return reply;
  }

  @override
  Future<bool> ping() async => false;
}

class _NavigationTransport implements ApiTransport {
  final List<Completer<ApiResult>> requests = [];
  @override
  Future<ApiResult> send(ApiRequest request) async {
    if (request.path != '/internal/workspace/nav')
      return const ApiResult.ok([]);
    final result = Completer<ApiResult>();
    requests.add(result);
    return result.future;
  }
}

void main() {
  setUpAll(
    () => open.overrideFor(
      OperatingSystem.linux,
      () => DynamicLibrary.open(
        Platform.environment['GEMPIRE_SQLITE'] ?? 'libsqlite3.so.0',
      ),
    ),
  );
  late AppState app;
  late _Secure secure;
  late Directory temp;
  late Map<String, _NavigationTransport> channels;
  const origin = 'https://erp.example.invalid';
  const otherOrigin = 'https://other.erp.example.invalid';

  setUp(() {
    temp = Directory.systemTemp.createTempSync('nav-session-test');
    secure = _Secure();
    channels = {};
    final sync = FakeServer()..online = false;
    app = AppState(
      secure: secure,
      transportFactory: (_, _) => sync,
      pageTransportFactory: (base, token) =>
          channels.putIfAbsent('$base:$token', _NavigationTransport.new),
      storeOpener: (user, _) async => LocalStore.openForAccount(
        directory: temp.path,
        userId: user,
        key: null,
      ),
    );
  });
  tearDown(() {
    app.dispose();
    temp.deleteSync(recursive: true);
  });

  Future<void> openAccount(int id, {String at = origin}) async {
    await secure.setServer(at);
    await secure.setAccount({'user_id': id, 'name': 'Fixture $id'});
    await secure.setToken('fixture-$id');
    await app.load();
    expect(await app.choosePin('1234'), isTrue);
  }

  _NavigationTransport transport(int id, {String at = origin}) =>
      channels['$at:fixture-$id']!;
  int count() => app.navRail.groups.fold<int>(
    app.navRail.standalone.length,
    (sum, g) => sum + g.rows.length,
  );

  test(
    'switch during GET: late owner response can neither appear in manager rail nor poison disk',
    () async {
      await openAccount(1);
      final ownerApi = app.pageApi!;
      expect(app.navLoading, isTrue);
      final oldFetch = app.refreshNavigation();
      expect(transport(1).requests, hasLength(1));
      app.lockNow();
      expect(app.navRail.isEmpty, isTrue);
      await openAccount(21);
      final newFetch = app.refreshNavigation();
      expect(transport(21).requests, hasLength(1));
      transport(21).requests.single.complete(ApiResult.ok(payload('manager')));
      await newFetch;
      expect(count(), 19);
      transport(1).requests.single.complete(ApiResult.ok(payload('owner')));
      await oldFetch;
      expect(count(), 19);
      expect(
        (await ownerApi.get('/internal/workspace/nav')).kind,
        ApiResultKind.locked,
      );
      expect(transport(1).requests, hasLength(1));
      app.lockNow();
      await openAccount(21);
      expect(count(), 19, reason: 'after reopening the real manager database');
    },
  );

  test(
    'offline restore is origin scoped; an explicit 401 drops the session and keeps the page',
    () async {
      await openAccount(1);
      final fetch = app.refreshNavigation();
      transport(1).requests.last.complete(ApiResult.ok(payload('owner')));
      await fetch;
      expect(count(), 57);
      app.lockNow();
      expect(app.navRail.isEmpty, isTrue);
      await openAccount(1, at: otherOrigin);
      expect(count(), 0, reason: 'same account number on another server');
      app.lockNow();
      await openAccount(1);
      expect(count(), 57, reason: 'last valid navigation is available offline');
      final outage = app.refreshNavigation();
      transport(1).requests.last.complete(const ApiResult.offline());
      await outage;
      expect(count(), 57);
      final revoked = app.refreshNavigation();
      transport(1).requests.last.complete(const ApiResult.unauthorized());
      await revoked;
      // A refused session used to lock the app, close the database and empty
      // the menu, which is how the person lost the page he was working on and
      // got the PIN gate back. It no longer does: the file stays open, the
      // page and the menu stay, and only the dead session goes.
      expect(app.locked, isFalse, reason: 'one sign-in per run: the gate does not come back');
      expect(app.ready, isTrue, reason: 'the database is still open');
      expect(app.signedIn, isTrue);
      expect(app.sessionExpired, isTrue);
      expect(await secure.token, isNull, reason: 'nothing keeps retrying with a dead session');
      expect(count(), 57, reason: 'the menu he was using is still there');
    },
  );

  test(
    'signing in again after a refused session keeps the file, the page and the queue, and asks no PIN',
    () async {
      final store = _Secure();
      final channel = <String, _NavigationTransport>{};
      final login = AppState(
        secure: store,
        transportFactory: (base, token) => _LoginTransport(
          baseUrl: base,
          sessionToken: token,
          reply: {'user_id': 1, 'name': 'Fixture 1', 'email': 'f1@example.invalid'},
        ),
        pageTransportFactory: (base, token) =>
            channel.putIfAbsent('$base:$token', _NavigationTransport.new),
        storeOpener: (user, _) async => LocalStore.openForAccount(
          directory: temp.path,
          userId: user,
          key: null,
        ),
      );
      addTearDown(login.dispose);

      await store.setServer(origin);
      await store.setAccount({'user_id': 1, 'name': 'Fixture 1'});
      await store.setToken('fixture-1');
      await login.load();
      expect(await login.choosePin('1234'), isTrue);

      // Work that cannot be sent yet: it lives in the encrypted file.
      await login.addComment(1, 'written with no line');
      expect(login.queued, 1);

      final first = login.refreshNavigation();
      channel['$origin:fixture-1']!.requests.last.complete(ApiResult.ok(payload('owner')));
      await first;

      // The server refuses the session.
      final revoked = login.refreshNavigation();
      channel['$origin:fixture-1']!.requests.last.complete(const ApiResult.unauthorized());
      await revoked;
      expect(login.sessionExpired, isTrue);
      expect(login.locked, isFalse);
      final openFile = login.store;
      expect(openFile, isNotNull);

      // He presses "sign in again" on the bar.
      login.requestSignIn();
      expect(login.signingIn, isTrue);
      expect(await login.signIn(email: 'f1@example.invalid', password: 'x', serverAddress: origin), isTrue);

      expect(login.signingIn, isFalse);
      expect(login.sessionExpired, isFalse);
      expect(login.locked, isFalse, reason: 'the PIN is not asked twice in one run');
      expect(login.ready, isTrue);
      expect(identical(login.store, openFile), isTrue, reason: 'the same file, never reopened');
      expect(login.queued, 1, reason: 'the queue never left the file');

      // The new session is the one in use: the menu is fetched with it.
      final again = login.refreshNavigation();
      final fresh = channel['$origin:fresh-session'];
      expect(fresh, isNotNull);
      expect(fresh!.requests, isNotEmpty);
      fresh.requests.last.complete(ApiResult.ok(payload('owner')));
      await again;
      expect(
        login.navRail.groups.fold<int>(
          login.navRail.standalone.length,
          (sum, g) => sum + g.rows.length,
        ),
        57,
      );
    },
  );

  test(
    'a different person signing in on this PC does not inherit the open file',
    () async {
      final store = _Secure();
      final channel = <String, _NavigationTransport>{};
      AppState build(Map<String, dynamic> reply) => AppState(
        secure: store,
        transportFactory: (base, token) =>
            _LoginTransport(baseUrl: base, sessionToken: token, reply: reply),
        pageTransportFactory: (base, token) =>
            channel.putIfAbsent('$base:$token', _NavigationTransport.new),
        storeOpener: (user, _) async => LocalStore.openForAccount(
          directory: temp.path,
          userId: user,
          key: null,
        ),
      );

      final first = build({'user_id': 1, 'name': 'Fixture 1'});
      addTearDown(first.dispose);
      await store.setServer(origin);
      await store.setAccount({'user_id': 1, 'name': 'Fixture 1'});
      await store.setToken('fixture-1');
      await first.load();
      expect(await first.choosePin('1234'), isTrue);
      expect(first.store, isNotNull);

      // Someone else, in the same run, while this PC has a file open.
      final second = build({'user_id': 21, 'name': 'Fixture 21'});
      addTearDown(second.dispose);
      await second.load();
      expect(await second.signIn(email: 'f21@example.invalid', password: 'x', serverAddress: origin), isTrue);

      expect(second.account?['user_id'], 21);
      expect(second.store, isNull, reason: 'the previous person\'s file is not this person\'s to open');
      expect(second.ready, isFalse);
      expect(second.locked, isTrue, reason: 'a different person gets the gate and their own PIN');
      expect(second.sessionExpired, isFalse);
    },
  );

  test(
    'fresh unlock gets navigation without a sync, and a dropped row is removed from disk',
    () async {
      await openAccount(1);
      expect(app.navLoading, isTrue);
      expect(transport(1).requests, hasLength(1));
      final first = app.refreshNavigation();
      transport(1).requests.last.complete(ApiResult.ok(payload('owner')));
      await first;
      expect(app.navLoading, isFalse);
      expect(count(), 57);
      final removed = (payload('owner') as List)
          .where((row) => row['permission_scoped'] != true)
          .toList();
      final next = app.refreshNavigation();
      transport(1).requests.last.complete(ApiResult.ok(removed));
      await next;
      expect(count(), 56);
      expect(
        app.navRail.groups
            .expand((group) => group.rows)
            .any((row) => row.permissionScoped),
        isFalse,
      );
      app.lockNow();
      await openAccount(1);
      expect(
        count(),
        56,
        reason: 'the refresh replaced the stored menu, not just memory',
      );
    },
  );
}
