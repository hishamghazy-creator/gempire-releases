/// The task card offline: a comment queued as the person's own text, and the
/// attach control saying it needs a connection before any file is picked.
library;

import 'dart:ffi' hide Size;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/screens/task_card.dart';
import 'package:gempire_desktop/src/theme.dart';
import 'package:gempire_sync/gempire_sync.dart';
import 'package:sqlite3/open.dart';

import 'app_wiring_test.dart' show FakeSecureStore, FakeServer;

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux,
        () => DynamicLibrary.open(Platform.environment['GEMPIRE_SQLITE'] ?? 'libsqlite3.so.0'));
    return Future.wait([
      _loadFont('Roboto', '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf'),
      _loadFont('NotoKufiArabic', '/usr/share/fonts/truetype/noto/NotoKufiArabic-Regular.ttf'),
      _loadFont('MaterialIcons',
          '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'),
    ]);
  });

  testWidgets('card offline: comment queued, attach blocked before picking', (tester) async {
    tester.view.physicalSize = const Size(900, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final tmp = Directory.systemTemp.createTempSync('gempire-card-test');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final server = FakeServer();
    final app = AppState(
      secure: FakeSecureStore(),
      storeOpener: (userId, key) async => LocalStore.openForAccount(directory: tmp.path, userId: userId, key: null),
      transportFactory: (baseUrl, token) => server,
    );
    addTearDown(app.dispose);
    await app.load();
    app.account = {'user_id': 7, 'name': 'Nour', 'email': 'n@example.local'};
    await app.choosePin('1234');
    await app.syncNow();

    server.online = false;
    await app.syncNow();
    await app.addComment(1, 'الكلام جاهز، محتاج مراجعة سريعة قبل النشر');
    await app.editTask(1, title: 'كتابة سكريبت ريلز الشتاء - نسخة تانية');

    // A fixed clock for the render: the card shows the last sync time, and a
    // golden that moves with the wall clock is a flaky test.
    app.seed(lastSync: DateTime(2026, 12, 17, 9, 42));

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ErpTheme.build(fontFamily: 'Roboto', fontFamilyFallback: const ['NotoKufiArabic']),
      home: TaskCardScreen(app: app, task: app.tasks.firstWhere((t) => t.taskId == 1)),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('إرفاق الملفات محتاج اتصال'), findsOneWidget);
    await expectLater(find.byType(TaskCardScreen), matchesGoldenFile('goldens/task_card.png'));
  });
}
