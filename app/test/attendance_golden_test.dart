/// A real render of the attendance screen: the punch that needs the office
/// network said plainly, the correction form that queues offline, and the
/// person's own requests with their states.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/screens/attendance.dart';
import 'package:gempire_desktop/src/theme.dart';
import 'package:gempire_sync/gempire_sync.dart';

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  setUpAll(() async {
    await _loadFont('Roboto', '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf');
    await _loadFont('NotoKufiArabic', '/usr/share/fonts/truetype/noto/NotoKufiArabic-Regular.ttf');
    await _loadFont('MaterialIcons',
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('attendance: the punch needs the office, the claim queues', (tester) async {
    tester.view.physicalSize = const Size(1240, 560);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState();
    app.seed(
      userName: 'Nour',
      online: false,
      queued: 1,
      lastSync: DateTime(2026, 12, 17, 9, 42),
      queuedCorrections: [
        OutboxOp(
          operationId: 'op-corr-1',
          entityType: 'attendance_correction',
          entityId: 'tmp-1',
          action: 'create',
          payload: const {
            'client_operation_id': 'op-corr-1',
            'body': {
              'work_date': '2026-12-16',
              'check_in_at': '2026-12-16T09:10:00',
              'reason': 'النت كان قاطع الصبح ومقدرتش أبصم',
            },
          },
          baseVersion: null,
          state: 'pending',
          attempts: 0,
          createdAt: '2026-12-16T18:30:00Z',
        ),
      ],
      corrections: [
        {
          'correction_id': 3,
          'work_date': '2026-12-09',
          'reason': 'نسيت البصمة بعد ما خلصت',
          'status': 'rejected',
          'decide_note': 'مش مسجل إنك كنت هنا',
          'requested_at': '2026-12-09T19:00:00',
        },
        {
          'correction_id': 1,
          'work_date': '2026-12-10',
          'reason': 'النت قطع وقت الحضور',
          'status': 'approved',
          'decide_note': 'متأكد، النت كان قاطع',
          'requested_at': '2026-12-10T19:00:00',
        },
      ],
    );
    addTearDown(app.dispose);

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ErpTheme.build(fontFamily: 'Roboto', fontFamilyFallback: const ['NotoKufiArabic']),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AttendanceScreen(app: app),
      ),
    ));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(AttendanceScreen),
      matchesGoldenFile('goldens/attendance.png'),
    );
  });
}
