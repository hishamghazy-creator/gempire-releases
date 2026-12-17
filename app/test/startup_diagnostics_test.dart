import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/startup_diagnostics.dart';

void main() {
  late Directory scratch;
  setUp(
    () async => scratch = await Directory.systemTemp.createTemp('erp-log-'),
  );
  tearDown(() async => scratch.delete(recursive: true));

  test('startup log only contains UTC time and a known support code', () async {
    final log = File('${scratch.path}/startup.log');
    final diagnostics = StartupDiagnostics(file: log);
    await Future.wait(
      List.generate(
        3,
        (_) => diagnostics.record(StartupIssue.storageReadFailed),
      ),
    );
    final rows = await log.readAsLines();
    expect(rows, hasLength(3));
    final shape = RegExp(r'^\S+Z GE-START-01$');
    for (final row in rows) {
      expect(row, matches(shape));
      expect(DateTime.parse(row.split(' ').first).isUtc, isTrue);
    }
  });

  test(
    'a full log is recycled and a failed log does not poison retries',
    () async {
      final dir = Directory('${scratch.path}/locked');
      final log = File('${dir.path}/startup.log');
      final diagnostics = StartupDiagnostics(file: log);
      final blocker = File(dir.path);
      await blocker.create();
      await diagnostics.record(StartupIssue.storageReadFailed);
      await blocker.delete();
      await dir.create();
      await log.writeAsString('x' * StartupDiagnostics.maxBytes);
      await diagnostics.record(StartupIssue.storageReadFailed);
      expect(await log.readAsLines(), hasLength(1));
      expect(await log.length(), lessThan(StartupDiagnostics.maxBytes));
    },
  );
}
