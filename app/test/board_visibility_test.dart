/// Two rules the board and the mirror must not confuse:
///
///  * a task the server stops returning is removed from the file, not left on
///    screen - that is what "deleted on the server" looks like from a PC;
///  * a cancelled or completed task stays in the file but is not a card, which
///    is the same rule the web's board list applies.
library;

import 'dart:ffi' hide Size;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/screens/board.dart';
import 'package:gempire_desktop/src/theme.dart';
import 'package:gempire_sync/gempire_sync.dart';
import 'package:sqlite3/open.dart';

import 'app_wiring_test.dart' show FakeSecureStore, FakeServer;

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

TaskRow _task(int id, String title, {String status = 'Task'}) => TaskRow(
      taskId: id,
      title: title,
      description: '',
      status: status,
      dueDate: null,
      stageId: null,
      syncState: 'synced',
      syncNote: null,
      hidden: false,
    );

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux,
        () => DynamicLibrary.open(Platform.environment['GEMPIRE_SQLITE'] ?? 'libsqlite3.so.0'));
  });

  group('what the board draws', () {
    testWidgets('a task never becomes a production post when there is no adapter', (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final app = AppState();
      addTearDown(app.dispose);
      app.seed(tasks: [
        _task(1, 'شغل ماشي'),
        _task(2, 'اتلغى خلاص', status: 'Cancelled'),
        _task(3, 'خلص خلاص', status: 'Completed'),
      ]);

      await tester.pumpWidget(_shell(BoardScreen(app: app)));
      await tester.pumpAndSettle();

      expect(find.text('شغل ماشي'), findsNothing);
      expect(find.text('لوحة الإنتاج مش متاحة'), findsOneWidget);
      expect(find.text('اتلغى خلاص'), findsNothing, reason: 'cancelled is not on the board');
      expect(find.text('خلص خلاص'), findsNothing, reason: 'completed is not either');
      // Still in the file: another screen may open them by id.
      expect(app.tasks.map((t) => t.taskId), containsAll([1, 2, 3]));
    });
  });

  group('what a pull does to the file', () {
    late Directory tmp;
    late FakeServer server;
    late FakeSecureStore secure;

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('gempire-board-visibility');
      server = FakeServer();
      secure = FakeSecureStore();
    });
    tearDown(() => tmp.deleteSync(recursive: true));

    AppState buildApp() {
      final app = AppState(
        secure: secure,
        storeOpener: (userId, key) async =>
            LocalStore.openForAccount(directory: tmp.path, userId: userId, key: null),
        accountPathFor: (userId) async => LocalStore.accountPath(tmp.path, userId),
        transportFactory: (baseUrl, token) => server,
      );
      addTearDown(app.dispose);
      return app;
    }

    testWidgets('a task the server stops returning is removed from this PC', (tester) async {
      final app = buildApp();
      await app.load();
      app.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
      secure.bindAccount(7);
      await app.choosePin('1234');
      await app.syncNow();
      expect(app.tasks.map((t) => t.taskId), containsAll([1, 2]));

      // What a purge on the server looks like from here: the row stops being
      // delivered. (The feed must stop delivering it - that is the server's
      // half, and the test that matters is the one against the live feed.)
      server.visible.remove('2');
      await app.syncNow();

      expect(app.tasks.map((t) => t.taskId), isNot(contains(2)),
          reason: 'it is gone from what the app shows');
      final store = LocalStore.openForAccount(directory: tmp.path, userId: 7, key: null);
      addTearDown(store.close);
      final row = store.task(2);
      expect(row, isNotNull, reason: 'the row is kept as a tombstone, not deleted');
      expect(row!.hidden, isTrue);
      expect(row.title, isNull, reason: 'its content is blanked in the file, not just hidden');
    });

    testWidgets('a task cancelled on the server stays in the file but leaves the board', (tester) async {
      final app = buildApp();
      await app.load();
      app.account = {'user_id': 7, 'name': 'Local Test Worker', 'email': 'w@example.local'};
      secure.bindAccount(7);
      await app.choosePin('1234');
      await app.syncNow();

      final title = app.tasks.firstWhere((t) => t.taskId == 1).title!;
      server.rows['task']!['1']!['status'] = 'Cancelled';
      server.versions['1'] = (server.versions['1'] ?? 1) + 1;
      await app.syncNow();

      expect(app.tasks.firstWhere((t) => t.taskId == 1).status, 'Cancelled',
          reason: 'the file knows it is cancelled');

      await tester.pumpWidget(_shell(BoardScreen(app: app)));
      await tester.pumpAndSettle();
      expect(find.text(title), findsNothing, reason: 'and the board does not draw it');
    });
  });
}
