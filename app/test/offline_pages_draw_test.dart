// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

/// What a page draws with the internet off.
///
/// The proof the review asks for, in one test: a sync runs against the fake ERP
/// server, the local file is closed and opened again, and the pages are then
/// mounted with a transport that answers every request the way the app's own
/// transport answers a dead socket - `ApiResult.offline`, which is what
/// `HttpApiTransport` returns for a refused connection, a reset connection or a
/// timeout (engine/lib/src/transport.dart). The rows on screen come from the
/// file, because there is nothing else left to answer.
///
/// A widget test cannot dial a real port: the test binding intercepts every
/// HttpClient. So the dead line is put under the app's own HTTP transport
/// instead: its client throws the same `SocketException` a refused connection
/// throws, and everything above it - the transport, its offline answer, the
/// page seam, the file - is the real code path.
library;

import 'dart:ffi' as ffi;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:gempire_desktop/src/design/desktop_theme.dart';
import 'package:gempire_desktop/src/offline_bodies.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/clients/client_page.dart';
import 'package:gempire_desktop/src/screens/clients/clients_list_page.dart';
import 'package:gempire_desktop/src/screens/hr/employees_page.dart';
import 'package:gempire_sync/gempire_sync.dart';
import 'package:sqlite3/open.dart';

/// The ERP's three carried entity types, as the fake server holds them.
const _employees = [
  {
    'user_id': 7,
    'name': 'منى عبد الرحمن',
    'department_id': 2,
    'organizational_role_id': 3,
    'job_title': 'مونتير',
    'is_active': true,
    'is_technical_administrator': false,
    'created_at': '2026-01-04T09:00:00Z',
  },
  {
    'user_id': 9,
    'name': 'Ahmed Samir',
    'department_id': 2,
    'organizational_role_id': 4,
    'job_title': 'مصور',
    'is_active': true,
    'created_at': '2026-02-11T09:00:00Z',
  },
];

const _clients = [
  {
    'client_id': 31,
    'name': 'بيت الحلويات',
    'classification_tier_id': 1,
    'onboarding_status': 'Active',
    'status': 'Active',
    'account_manager_user_id': 7,
    'created_at': '2026-03-02T09:00:00Z',
  },
  {
    'client_id': 32,
    'name': 'Nile Motors',
    'onboarding_status': 'Prospect',
    'status': 'Suspended',
    'created_at': '2026-04-19T09:00:00Z',
  },
];

const _serviceLines = [
  {'service_line_id': 5, 'name': 'تصوير', 'status': 'active'},
  {'service_line_id': 6, 'name': 'مونتاج', 'status': 'active'},
];

void main() {
  setUpAll(() {
    // A bare test process has no Flutter plugin to load SQLite, so the library
    // is named here, the same way the engine's own tests name it.
    open.overrideFor(
      OperatingSystem.linux,
      () => ffi.DynamicLibrary.open(Platform.environment['GEMPIRE_SQLITE'] ?? 'libsqlite3.so.0'),
    );
  });

  late Directory tmp;
  late LocalStore store;
  late String storePath;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('gempire-offline-draw');

    storePath = '${tmp.path}/client-1.db';
    store = LocalStore.open(path: storePath);
    final engine = SyncEngine(store: store, transport: _FakeErp());
    await engine.pull();
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  testWidgets('the clients page draws the client book from the file, with every request a dead socket', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // Close the file, open it again: nothing below this line has the sync in
    // memory, only what was written.
    store.close();
    final reopened = LocalStore.open(path: storePath);
    addTearDown(reopened.close);

    final api = PageApi.withTransport(
      transport: HttpApiTransport(baseUrl: 'http://127.0.0.1:9', client: _deadLine()),
      offline: OfflineBodies(() => reopened),
    );
    await tester.pumpWidget(_view(ClientsListPage(api: api)));
    await _settle(tester);

    expect(find.text('بيت الحلويات'), findsOneWidget);
    expect(find.text('Nile Motors'), findsOneWidget);
  });

  testWidgets('the staff page draws the directory from the file, with every request a dead socket', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    store.close();
    final reopened = LocalStore.open(path: storePath);
    addTearDown(reopened.close);

    final api = PageApi.withTransport(
      transport: HttpApiTransport(baseUrl: 'http://127.0.0.1:9', client: _deadLine()),
      offline: OfflineBodies(() => reopened),
    );
    await tester.pumpWidget(_view(EmployeesPage(api: api)));
    await _settle(tester);

    expect(find.text('منى عبد الرحمن'), findsOneWidget);
    expect(find.text('Ahmed Samir'), findsOneWidget);
  });

  testWidgets('one client\'s page draws that client from the file, with every request a dead socket', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    store.close();
    final reopened = LocalStore.open(path: storePath);
    addTearDown(reopened.close);

    final api = PageApi.withTransport(
      transport: HttpApiTransport(baseUrl: 'http://127.0.0.1:9', client: _deadLine()),
      offline: OfflineBodies(() => reopened),
    );
    await tester.pumpWidget(_view(ClientPage(api: api, clientId: 31)));
    await _settle(tester);

    expect(find.text('بيت الحلويات'), findsWidgets);
  });

  testWidgets('with the line up the page reads the server, not the file', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = PageApi.withTransport(
      transport: HttpApiTransport(baseUrl: 'http://127.0.0.1:9', client: _liveServer()),
      offline: OfflineBodies(() => store),
    );
    await tester.pumpWidget(_view(ClientsListPage(api: api)));
    await _settle(tester);

    // The server answers this path with an empty list: the page shows what the
    // server said, not yesterday's rows from the file.
    expect(find.text('بيت الحلويات'), findsNothing);
  });
}

Widget _view(Widget body) => MaterialApp(
  debugShowCheckedModeBanner: false,
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar'), Locale('en')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: DesktopTheme.dark(arabic: true),
  home: Scaffold(body: body),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}


/// A client whose every call fails the way a dead socket fails.
MockClient _deadLine() => MockClient((request) async {
      throw const SocketException('Connection refused');
    });

/// A client that answers, with nothing in the list: the server's word wins
/// over the file.
MockClient _liveServer() => MockClient((request) async => http.Response('{"items": []}', 200));

/// The fake ERP server: the same protocol answers the engine's own tests use,
/// holding the rows the pages draw.
class _FakeErp implements SyncTransport {
  @override
  Future<bool> ping() async => true;

  @override
  Future<Capabilities> capabilities() async => const Capabilities(
        protocolVersion: 2,
        pullTypes: ['employee', 'client', 'service'],
        mutations: [MutationType(entityType: 'task', action: 'update')],
      );

  @override
  Future<ChangePage> changes({required String entityType, String? cursor, int limit = 100}) async {
    final rows = switch (entityType) {
      'employee' => _employees,
      'client' => _clients,
      'service' => _serviceLines,
      _ => const <Map<String, Object?>>[],
    };
    if (cursor != null && cursor.isNotEmpty) return const ChangePage(items: [], nextCursor: null);
    return ChangePage(
      items: [
        for (final row in rows)
          ChangeItem(
            entityType: entityType,
            entityId: '${row.values.first}',
            version: 1,
            updatedAt: '2026-12-19T20:00:00Z',
            changeKind: 'updated',
            data: Map<String, dynamic>.from(row),
          ),
      ],
      nextCursor: null,
    );
  }

  @override
  Future<List<MutationOutcome>> mutate(List<OutboxOp> ops) async => const [];

  @override
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async =>
      throw SyncCallException('the fake ERP does not take direct calls');
}
