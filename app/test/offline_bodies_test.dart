/// What the local file can answer, and what it must refuse to answer.
///
/// A page's read that the network could not answer is filled from this PC's
/// copy, but only for the records the file actually keeps. A path whose
/// records were never synced stays unanswered, because a page that draws an
/// empty company is worse than a page that says it has nothing to show.
library;

import 'dart:ffi' as ffi;
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/offline_bodies.dart';
import 'package:gempire_sync/gempire_sync.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() => open.overrideFor(
        OperatingSystem.linux,
        () => ffi.DynamicLibrary.open(Platform.environment['GEMPIRE_SQLITE'] ?? 'libsqlite3.so.0'),
      ));

  late Directory tmp;
  late LocalStore store;
  late OfflineBodies bodies;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('gempire-offline-bodies');
    store = LocalStore.open(path: '${tmp.path}/client-1.db');
    bodies = OfflineBodies(() => store);
    await SyncEngine(store: store, transport: _Erp()).pull();
  });

  tearDown(() {
    store.close();
    tmp.deleteSync(recursive: true);
  });

  test('the staff page\'s own path is answered with the envelope it parses', () {
    final answered = bodies.answer(ApiRequest.get('/internal/employees'))!;
    final body = answered.map!;
    expect(answered.kind, ApiResultKind.ok);
    expect((body['items'] as List), hasLength(2));
    expect(body['total'], 2);
    expect(body['_local'], true);
  });

  test('the board\'s people list is a bare array, the shape it reads', () {
    final answered = bodies.answer(ApiRequest.get('/employees'))!;
    final list = answered.list!;
    expect(list, hasLength(2));
    expect(list.first['department_id'], 2);
  });

  test('the client list is answered, and the page\'s status filter still narrows it', () {
    expect((bodies.answer(ApiRequest.get('/internal/clients'))!.map!['items'] as List), hasLength(2));
    final suspended = bodies.answer(ApiRequest.get('/internal/clients', query: {'status': 'Suspended'}))!;
    expect((suspended.map!['items'] as List).single['client_id'], 32);
  });

  test('one client is answered by id, and an id this person cannot see is not', () {
    final answered = bodies.answer(ApiRequest.get('/internal/clients/31'))!;
    expect(answered.map!['name'], 'بيت الحلويات');
    expect(bodies.answer(ApiRequest.get('/internal/clients/999')), isNull);
    expect(bodies.answer(ApiRequest.get('/internal/clients/abc')), isNull);
  });

  test('the service lines are answered', () {
    final answered = bodies.answer(ApiRequest.get('/service-lines'))!;
    expect(answered.list!.map((row) => row['name']), containsAll(['تصوير', 'مونتاج']));
  });

  test('a path the file does not keep is left unanswered, not answered empty', () {
    for (final path in const [
      '/departments',
      '/organizational-roles',
      '/job-titles',
      '/internal/clients/classification-tiers',
      '/finance/invoices',
      '/kpi/employees',
      '/reports',
      '/sla',
      '/communications/rooms',
      '/internal/mail/folders',
      '/attendance/register',
      '/hr/leave',
    ]) {
      expect(bodies.answer(ApiRequest.get(path)), isNull, reason: '$path is not in the file');
    }
  });

  test('a write is never answered from the file', () {
    expect(bodies.answer(ApiRequest.post('/internal/clients', body: const {'name': 'x'})), isNull);
  });

  test('an account with nothing synced answers nothing, rather than an empty list', () {
    final empty = LocalStore.open(path: '${tmp.path}/client-2.db');
    final reader = OfflineBodies(() => empty);
    expect(reader.answer(ApiRequest.get('/internal/clients')), isNull);
    expect(reader.answer(ApiRequest.get('/internal/employees')), isNull);
    empty.close();
  });

  test('a closed file is not read', () {
    final closing = LocalStore.open(path: '${tmp.path}/client-3.db');
    final reader = OfflineBodies(() => closing);
    closing.close();
    expect(reader.answer(ApiRequest.get('/internal/clients')), isNull);
  });
}

/// The fake ERP server: the protocol's own answers, with the three carried
/// types populated.
class _Erp implements SyncTransport {
  @override
  Future<bool> ping() async => true;

  @override
  Future<Capabilities> capabilities() async => const Capabilities(
        protocolVersion: 2,
        pullTypes: ['employee', 'client', 'service'],
        mutations: [MutationType(entityType: 'task', action: 'update')],
      );

  static const _rows = <String, List<Map<String, Object?>>>{
    'employee': [
      {'user_id': 7, 'name': 'منى عبد الرحمن', 'department_id': 2},
      {'user_id': 9, 'name': 'Ahmed Samir', 'department_id': 2},
    ],
    'client': [
      {'client_id': 31, 'name': 'بيت الحلويات', 'status': 'Active'},
      {'client_id': 32, 'name': 'Nile Motors', 'status': 'Suspended'},
    ],
    'service': [
      {'service_line_id': 5, 'name': 'تصوير', 'status': 'active'},
      {'service_line_id': 6, 'name': 'مونتاج', 'status': 'active'},
    ],
  };

  @override
  Future<ChangePage> changes({required String entityType, String? cursor, int limit = 100}) async {
    if (cursor != null && cursor.isNotEmpty) return const ChangePage(items: [], nextCursor: null);
    return ChangePage(
      items: [
        for (final row in _rows[entityType] ?? const <Map<String, Object?>>[])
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
