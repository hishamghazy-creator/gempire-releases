/// No-adapter regression render. Task mirror rows are not production posts.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/screens/board.dart';
import 'package:gempire_desktop/src/theme.dart';
import 'package:gempire_sync/gempire_sync.dart';

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  setUpAll(() async {
    await _loadFont(
      'Roboto',
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
    );
    await _loadFont(
      'NotoKufiArabic',
      '/usr/share/fonts/truetype/noto/NotoKufiArabic-Regular.ttf',
    );
    await _loadFont(
      'MaterialIcons',
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
  });

  testWidgets('board at 1440: no adapter shows unavailable, not task rows', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    TaskRow card(int id, String title, int stage) => TaskRow(
      taskId: id,
      title: title,
      description: '',
      status: 'In Progress',
      dueDate: '2026-12-17',
      stageId: stage,
      syncState: 'synced',
      syncNote: null,
      hidden: false,
    );

    final app = AppState();
    app.seed(
      userName: 'HISHAM GHAZY',
      online: true,
      queued: 0,
      lastSync: DateTime(2026, 12, 17, 17, 40),
      stages: [
        StageRow(
          stageId: 1,
          workflowId: 1,
          number: 1,
          name: 'جونتت',
          status: 'In Progress',
        ),
        StageRow(
          stageId: 2,
          workflowId: 1,
          number: 2,
          name: 'ميديا برودكشن',
          status: 'In Progress',
        ),
        StageRow(
          stageId: 3,
          workflowId: 1,
          number: 3,
          name: 'تصميم',
          status: 'In Progress',
        ),
        StageRow(
          stageId: 4,
          workflowId: 1,
          number: 4,
          name: 'مراجعة',
          status: 'In Progress',
        ),
        StageRow(
          stageId: 5,
          workflowId: 1,
          number: 5,
          name: 'جاهز للنشر',
          status: 'In Progress',
        ),
        StageRow(
          stageId: 6,
          workflowId: 1,
          number: 6,
          name: 'تم النشر',
          status: 'Completed',
        ),
      ],
      tasks: [
        card(1, 'تاسك', 1),
        card(2, 'متنطلعوب', 2),
        card(3, 'لى', 3),
        card(4, 'لى', 3),
        card(5, 'test', 3),
        card(6, 'اختبار', 3),
        card(7, 'kkk', 3),
        card(8, 'مراجعة', 4),
      ],
    );
    addTearDown(app.dispose);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ErpTheme.build(
          fontFamily: 'Roboto',
          fontFamilyFallback: const ['NotoKufiArabic'],
        ),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: BoardScreen(app: app),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(BoardScreen),
      matchesGoldenFile('goldens/board_1440.png'),
    );
  });
}
