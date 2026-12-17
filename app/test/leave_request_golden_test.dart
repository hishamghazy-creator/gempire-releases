/// A real render of the leave request panel: one request waiting for a line,
/// one refused by the server (said in Arabic from its code), one sent.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/theme.dart';
import 'package:gempire_desktop/src/widgets/leave_request.dart';
import 'package:gempire_sync/gempire_sync.dart';

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

OutboxOp _leave({
  required String id,
  required String start,
  required String end,
  String? reason,
  required String state,
  String? error,
}) =>
    OutboxOp(
      operationId: id,
      entityType: 'hr_leave_request',
      entityId: 'tmp-$id',
      action: 'create',
      payload: {
        'body': {'start_date': start, 'end_date': end, 'reason': reason},
      },
      baseVersion: null,
      state: state,
      attempts: state == 'pending' ? 0 : 1,
      lastError: error,
      createdAt: '2026-12-17T08:30:00Z',
    );

void main() {
  setUpAll(() async {
    await _loadFont('Roboto', '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf');
    await _loadFont('NotoKufiArabic', '/usr/share/fonts/truetype/noto/NotoKufiArabic-Regular.ttf');
    await _loadFont('MaterialIcons',
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('leave requests, waiting, refused and sent', (tester) async {
    tester.view.physicalSize = const Size(1000, 420);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState();
    app.seed(
      userName: 'Nour',
      online: false,
      queued: 2,
      lastSync: DateTime(2026, 12, 17, 9, 42),
      leaves: [
        {
          'leave_id': 1,
          'start_date': '2026-12-21',
          'end_date': '2026-12-23',
          'reason': 'سفر للعيلة في أسوان',
          'status': 'declined',
          'decision_note': 'الأسبوع ده فيه تسليم، خلّيها بعد العيد',
          'client_operation_id': 'op-1',
          'requested_at': '2026-12-17T08:00:00',
        },
      ],
      leaveRequests: [
        _leave(
          id: 'op-1',
          start: '2026-12-21',
          end: '2026-12-23',
          reason: 'سفر للعيلة في أسوان',
          state: 'pending',
        ),
        _leave(
          id: 'op-2',
          start: '2026-12-28',
          end: '2026-12-28',
          reason: 'موعد في المستشفى',
          state: 'rejected',
          error: '{"code":"business_rule","values":{"entity_type":"hr_leave_request"},'
              '"message":"The employee has no remaining leave balance for this period."}',
        ),
        _leave(
          id: 'op-3',
          start: '2027-01-04',
          end: '2027-01-05',
          reason: 'إجازة رأس السنة',
          state: 'applied',
        ),
      ],
    );
    addTearDown(app.dispose);

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ErpTheme.build(fontFamily: 'Roboto', fontFamilyFallback: const ['NotoKufiArabic']),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: ErpTheme.bg,
          body: Padding(
            padding: const EdgeInsets.all(24),
            child: LeaveRequestPanel(app: app),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(LeaveRequestPanel),
      matchesGoldenFile('goldens/leave_request.png'),
    );
  });
}
