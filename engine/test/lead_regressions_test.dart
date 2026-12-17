/// Two cases the independent verifier found in the base build, kept here so a
/// regression is caught by the suite rather than by a person in the office:
///
///  * the same field edited twice offline must publish the LAST text, and must
///    not come back as a conflict with the person's own first draft;
///  * while those writes are still queued the card must say they are waiting
///    and must show the last text, not the first.
library;

import 'dart:io';

import 'package:test/test.dart';

import 'engine_test.dart' as harness;
import 'support/sqlite_libs.dart';

late Directory tmp;

void main() {
  setUpAll(() => useSqliteLibrary(plainSqliteLibrary));

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('lead-regressions');
    harness.tmp = tmp;
    harness.opCounter = 0;
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  test('the same field edited twice offline publishes the last text, not the first', () async {
    final server = harness.FakeServer();
    final engine = harness.newEngine(server);
    await engine.pull();
    engine.store.queueTaskEdit(1, title: 'first draft', operationId: harness.nextOpId());
    engine.store.queueTaskEdit(1, title: 'second draft, what I meant', operationId: harness.nextOpId());

    final queued = engine.store.task(1)!;
    expect(queued.title, 'second draft, what I meant', reason: 'the card must show the last text');
    expect(queued.syncState, isNot('synced'), reason: 'two writes are still waiting');

    final report = await engine.push();
    expect(report.conflicts, 0, reason: 'our own second edit is not a conflict with our first');
    expect(report.applied, 2);
    expect(server.rows['task']!['1']!['title'], 'second draft, what I meant');

    final after = engine.store.task(1)!;
    expect(after.title, 'second draft, what I meant');
    expect(after.syncState, 'synced');
    expect(after.syncNote, isNull);
  });

  test('a field someone else changed meanwhile survives our two edits', () async {
    final server = harness.FakeServer();
    final engine = harness.newEngine(server);
    await engine.pull();
    server.serverSideEdit('1', {'description': 'their words'});
    await engine.pull();
    engine.store.queueTaskEdit(1, title: 'mine 1', operationId: harness.nextOpId());
    engine.store.queueTaskEdit(1, title: 'mine 2', operationId: harness.nextOpId());
    final report = await engine.push();
    final row = server.rows['task']!['1']!;
    expect(report.conflicts, 0);
    expect(row['title'], 'mine 2');
    expect(row['description'], 'their words');
  });
}
