/// A real render of the Work Station screen with the engine's states in it,
/// captured as an image so the layout can be inspected without a GPU.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/screens/work_station.dart';
import 'package:gempire_desktop/src/settings/display_prefs.dart';
import 'package:gempire_desktop/src/theme.dart';
import 'package:gempire_sync/gempire_sync.dart';

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)));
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
      theme: ErpTheme.build(fontFamily: 'Roboto', fontFamilyFallback: const ['NotoKufiArabic']),
      home: home,
    );

void main() {
  setUp(() {
    // These frames were cut in Arabic; the program's default is English now, so
    // a golden test states the language it draws.
    uiLanguage = () => true;
  });
  tearDown(() => uiLanguage = () => DisplayPrefs.instance.arabic);

  setUpAll(() async {
    await _loadFont('Roboto', '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf');
    await _loadFont('NotoKufiArabic', '/usr/share/fonts/truetype/noto/NotoKufiArabic-Regular.ttf');
    await _loadFont('MaterialIcons',
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('work station, offline with a conflict and a refused write', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState();
    app.seed(
      userName: 'Nour',
      online: false,
      queued: 2,
      lastSync: DateTime(2026, 12, 17, 9, 42),
      tasks: [
        TaskRow(
          taskId: 1,
          title: 'كتابة سكريبت ريلز الشتاء',
          description: 'سكريبت 30 ثانية لحملة الشتاء',
          status: 'In Progress',
          dueDate: '2026-12-17',
          stageId: 5,
          syncState: 'synced',
          syncNote: null,
          hidden: false,
        ),
        TaskRow(
          taskId: 3,
          title: 'مراجعة بوست العيد الوطني - نسخة المكتب بدون نت',
          description: 'بوست جاهز لاعتماد النشر',
          status: 'Pending Approval',
          dueDate: '2026-12-17',
          stageId: 5,
          syncState: 'conflict',
          syncNote: '{"kind":"conflict","fields":{"title":"مراجعة بوست العيد الوطني - معتمد من المالك"}}',
          hidden: false,
        ),
        TaskRow(
          taskId: 5,
          title: 'مراجعة تقرير حملة نوفمبر',
          description: 'التقرير النهائي قبل تسليمه للعميل',
          status: 'In Progress',
          dueDate: '2026-12-15',
          stageId: 5,
          syncState: 'synced',
          syncNote: null,
          hidden: false,
        ),
        TaskRow(
          taskId: 4,
          title: 'مراجعة فيديو التعريف',
          description: 'تمت إضافة ملاحظة المالك على الوصف',
          status: 'Task Under Review',
          dueDate: '2026-12-18',
          stageId: 6,
          syncState: 'pending',
          syncNote: null,
          hidden: false,
        ),
      ],
      refused: [
        RefusedRow(
          entityId: 2,
          ownChanges: const {'title': 'تجميع صور الكاروسيل - مسودة نور'},
          serverSays: 'Task not found.',
          serverCode: 'not_found',
          serverValues: const {'entity_type': 'task'},
          state: 'rejected',
        ),
      ],
    );
    addTearDown(app.dispose);

    // The day the seeded cards were written for. Without this the screen groups
    // them by the day the test runs and the picture changes by itself.
    await tester.pumpWidget(_shell(
      WorkStationScreen(app: app, today: DateTime(2026, 12, 17, 9, 42)),
    ));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(WorkStationScreen),
      matchesGoldenFile('goldens/work_station.png'),
    );
  });
}
