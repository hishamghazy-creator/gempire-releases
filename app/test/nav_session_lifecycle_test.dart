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
    'offline restore is origin scoped; explicit 401 purges the encrypted cache',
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
      expect(app.locked, isTrue);
      expect(app.signedIn, isFalse);
      expect(await secure.token, isNull);
      expect(count(), 0);
      await openAccount(1);
      expect(
        count(),
        0,
        reason: '401 cleared the actual store before closing it',
      );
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
