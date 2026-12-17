/// No-adapter regression render. Task mirror rows are not production posts.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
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

/// The shell the app itself uses: Arabic locale, so the picture is laid out
/// right-to-left exactly as the desktop build lays it out. A golden taken in
/// an English shell is a picture of a screen nobody will ever see.
Widget _shell(Widget home) => MaterialApp(
  debugShowCheckedModeBanner: false,
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar')],
  localizationsDelegates: const [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  theme: ErpTheme.build(
    fontFamily: 'Roboto',
    fontFamilyFallback: const ['NotoKufiArabic'],
  ),
  home: home,
);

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

  testWidgets('board at 1280: no adapter shows unavailable, not task rows', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    TaskRow task(
      int id,
      String title,
      String desc,
      String status,
      int stage,
      String sync,
    ) => TaskRow(
      taskId: id,
      title: title,
      description: desc,
      status: status,
      dueDate: '2026-12-17',
      stageId: stage,
      syncState: sync,
      syncNote: sync == 'conflict'
          ? 'server has title = مراجعة بوست العيد الوطني - معتمد من المالك'
          : null,
      hidden: false,
    );

    final app = AppState();
    app.seed(
      userName: 'Nour',
      online: false,
      queued: 2,
      stages: [
        StageRow(
          stageId: 5,
          workflowId: 3,
          number: 1,
          name: 'كونتنت',
          status: 'Assigned',
        ),
        StageRow(
          stageId: 6,
          workflowId: 3,
          number: 2,
          name: 'تصميم',
          status: 'In Progress',
        ),
        StageRow(
          stageId: 7,
          workflowId: 3,
          number: 3,
          name: 'مراجعة',
          status: 'Pending Review',
        ),
        StageRow(
          stageId: 8,
          workflowId: 3,
          number: 4,
          name: 'نشر',
          status: 'Not Started',
        ),
      ],
      tasks: [
        task(
          1,
          'كتابة سكريبت ريلز الشتاء',
          'سكريبت 30 ثانية لحملة الشتاء',
          'In Progress',
          5,
          'synced',
        ),
        task(
          2,
          'تجميع صور الكاروسيل',
          'خمس صور للمنتجات الجديدة',
          'In Progress',
          5,
          'pending',
        ),
        task(
          3,
          'مراجعة بوست العيد الوطني',
          'بوست جاهز لاعتماد النشر',
          'Pending Approval',
          7,
          'conflict',
        ),
        task(
          4,
          'مراجعة فيديو التعريف',
          'فيديو التعريف للمراجعة',
          'Task Under Review',
          6,
          'synced',
        ),
      ],
    );
    addTearDown(app.dispose);

    await tester.pumpWidget(_shell(BoardScreen(app: app)));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(BoardScreen),
      matchesGoldenFile('goldens/board.png'),
    );
  });
}
