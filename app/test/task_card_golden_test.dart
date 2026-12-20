/// The task card offline: a comment queued as the person's own text, and the
/// attach control saying it needs a connection before any file is picked.
library;

import 'dart:ffi' hide Size;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/screens/task_card.dart';
import 'package:gempire_desktop/src/settings/display_prefs.dart';
import 'package:gempire_desktop/src/theme.dart';
import 'package:gempire_sync/gempire_sync.dart';
import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;

import 'app_wiring_test.dart' show FakeSecureStore, FakeServer;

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


/// The smallest server that can take a comment: it accepts everything, so the
/// card can be rendered in the state after a write has actually landed.
class _CommentServer implements SyncTransport {
  @override
  Future<bool> ping() async => true;

  @override
  Future<Capabilities> capabilities() async => const Capabilities(
        protocolVersion: 2,
        pullTypes: [],
        mutations: [MutationType(entityType: 'task_comment', action: 'create')],
      );

  @override
  Future<ChangePage> changes({required String entityType, String? cursor, int limit = 100}) async =>
      const ChangePage(items: [], nextCursor: null);

  @override
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async => {'ok': true};

  @override
  Future<List<MutationOutcome>> mutate(List<OutboxOp> ops) async => [
        for (final op in ops)
          MutationOutcome(operationId: op.operationId, status: 'applied', data: const {'comment_id': 9}),
      ];
}


/// A server that keeps the task and turns the edit down, so the card can be
/// rendered in the state where the person's words were refused and are still
/// theirs to keep or drop.
class _RefusingServer implements SyncTransport {
  @override
  Future<bool> ping() async => true;

  @override
  Future<Capabilities> capabilities() async => const Capabilities(
        protocolVersion: 2,
        pullTypes: ['task'],
        mutations: [
          MutationType(entityType: 'task', action: 'update'),
          MutationType(entityType: 'task', action: 'transition'),
        ],
      );

  @override
  Future<ChangePage> changes({required String entityType, String? cursor, int limit = 100}) async {
    if (entityType != 'task') return const ChangePage(items: [], nextCursor: null);
    return ChangePage(items: [
      ChangeItem(
        entityType: 'task',
        entityId: '1',
        version: 1,
        updatedAt: '2026-12-17T09:00:00Z',
        changeKind: 'updated',
        data: {
          'task_id': 1,
          'title': 'كتابة سكريبت ريلز الشتاء',
          'description': 'سكريبت 30 ثانية لحملة الشتاء',
          'status': 'In Progress',
          'due_date': '2026-12-17',
        },
      ),
    ], nextCursor: null);
  }

  @override
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async => {'ok': true};

  @override
  Future<List<MutationOutcome>> mutate(List<OutboxOp> ops) async => [
        for (final op in ops)
          MutationOutcome(
            operationId: op.operationId,
            status: 'rejected',
            error: {'code': 'forbidden', 'message': 'You may not edit this task.'},
          ),
      ];
}

/// The app fires its own sync after every write. Waiting for it here is what
/// makes the render show the state the write actually reached instead of the
/// one it was in mid-flight.
Future<void> _settle(WidgetTester tester, AppState app) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 400 && app.busy; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  });
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    // These frames were cut in Arabic; the program's default is English now, so
    // a golden test states the language it draws.
    uiLanguage = () => true;
  });
  tearDown(() => uiLanguage = () => DisplayPrefs.instance.arabic);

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
    tester.view.physicalSize = const Size(1280, 720);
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

    await tester.pumpWidget(_shell(TaskCardScreen(app: app, task: app.tasks.firstWhere((t) => t.taskId == 1))));
    await tester.pumpAndSettle();

    expect(find.textContaining('إرفاق الملفات محتاج اتصال'), findsOneWidget);
    await expectLater(find.byType(TaskCardScreen), matchesGoldenFile('goldens/task_card.png'));
  });

  testWidgets('card online: a comment that landed says so, and stops saying it is waiting', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final tmp = Directory.systemTemp.createTempSync('gempire-card-sent-test');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final app = AppState(
      secure: FakeSecureStore(),
      storeOpener: (userId, key) async => LocalStore.openForAccount(directory: tmp.path, userId: userId, key: null),
      transportFactory: (baseUrl, token) => _CommentServer(),
    );
    addTearDown(app.dispose);
    await app.load();
    app.account = {'user_id': 7, 'name': 'Nour', 'email': 'n@example.local'};
    await app.choosePin('1234');

    await app.addComment(1, 'الكلام جاهز، محتاج مراجعة سريعة قبل النشر');
    await _settle(tester, app);
    app.seed(lastSync: DateTime(2026, 12, 17, 9, 42));

    final task = TaskRow(
      taskId: 1,
      title: 'كتابة سكريبت ريلز الشتاء',
      description: 'سكريبت 30 ثانية لحملة الشتاء',
      status: 'In Progress',
      dueDate: '2026-12-17',
      stageId: 5,
      syncState: 'synced',
      syncNote: null,
      hidden: false,
    );

    await tester.pumpWidget(_shell(TaskCardScreen(app: app, task: task)));
    await tester.pumpAndSettle();

    expect(find.text('أُرسل'), findsOneWidget);
    expect(find.text('محفوظ هنا · في الانتظار'), findsNothing);

    await expectLater(find.byType(TaskCardScreen), matchesGoldenFile('goldens/task_card_sent.png'));
  });

  testWidgets('card: words the server refused stay on it, with the two ways out', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final tmp = Directory.systemTemp.createTempSync('gempire-card-refused-test');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final app = AppState(
      secure: FakeSecureStore(),
      storeOpener: (userId, key) async => LocalStore.openForAccount(directory: tmp.path, userId: userId, key: null),
      transportFactory: (baseUrl, token) => _RefusingServer(),
    );
    addTearDown(app.dispose);
    await app.load();
    app.account = {'user_id': 7, 'name': 'Nour', 'email': 'n@example.local'};
    await app.choosePin('1234');
    await app.syncNow();

    await app.editTask(1, title: 'كتابة سكريبت ريلز الشتاء - مسودتي');
    await _settle(tester, app);
    app.seed(lastSync: DateTime(2026, 12, 17, 9, 42));

    expect(app.refusedWritesFor(1), hasLength(1), reason: 'the refusal is standing over the task');

    await tester.pumpWidget(_shell(TaskCardScreen(app: app, task: app.tasks.first)));
    await tester.pumpAndSettle();

    // Their own words, the server's reason in Arabic, and both actions.
    expect(find.textContaining('مسودتي'), findsWidgets);
    expect(find.text('مالكش صلاحية تعمل التغيير ده'), findsOneWidget);
    expect(find.textContaining('You may not'), findsNothing);
    expect(find.text('جرّب تاني'), findsOneWidget);
    expect(find.text('خُد اللي عند السيرفر'), findsOneWidget);
    expect(find.text('محفوظ هنا · في الانتظار'), findsNothing, reason: 'a refusal is not waiting for a line');

    await expectLater(find.byType(TaskCardScreen), matchesGoldenFile('goldens/task_card_refused.png'));
  });

  testWidgets('card: words this PC could not save are shown, and said to be unsaved', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final tmp = Directory.systemTemp.createTempSync('gempire-card-unsaved-test');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final server = FakeServer();
    // The store the app itself will use, held here so the disk can be filled on
    // the very connection whose next write has to fail.
    late LocalStore store;
    final app = AppState(
      secure: FakeSecureStore(),
      storeOpener: (userId, key) async {
        store = LocalStore.openForAccount(directory: tmp.path, userId: userId, key: null);
        return store;
      },
      transportFactory: (baseUrl, token) => server,
    );
    addTearDown(app.dispose);
    await app.load();
    app.account = {'user_id': 7, 'name': 'Nour', 'email': 'n@example.local'};
    await app.choosePin('1234');
    await app.syncNow();

    // No room left in the file, the way a full disk behaves: SQLite's own
    // "database or disk is full" on the next write. Short rows last, so the
    // space a long row would leave behind is sealed too. The filler rows belong
    // to another task and never touch this one.
    store.debugMaxPageCount(store.debugPageCount() + 2);
    var failures = 0;
    for (var i = 0; i < 40000 && failures < 3; i++) {
      try {
        store.queueComment(999, 'f$i', operationId: 'op-filler-$i');
        failures = 0;
      } on SqliteException {
        failures++;
      }
    }
    expect(failures, 3, reason: 'the file should have no room left for one more row');

    // The write a person makes when the disk is full.
    await app.editTask(1, title: 'كتابة سكريبت ريلز الشتاء - مسودة النت قاطع');
    await _settle(tester, app);
    app.seed(lastSync: DateTime(2026, 12, 17, 9, 42));

    expect(app.unsavedWrites, hasLength(1), reason: 'the words are kept in memory, not on disk');
    expect(app.unsavedWrites.single.changes['title'], 'كتابة سكريبت ريلز الشتاء - مسودة النت قاطع');
    expect(app.unsavedWrites.single.code, 'disk_full');

    await tester.pumpWidget(_shell(TaskCardScreen(app: app, task: app.tasks.first)));
    await tester.pumpAndSettle();

    // Both facts in the same breath, in Arabic, and never "saved" or "waiting".
    expect(find.text('الجهاز ده ما قدرش يحفظ كتابتك'), findsOneWidget);
    expect(find.textContaining('وهتضيع لو قفلت البرنامج'), findsOneWidget);
    expect(find.textContaining('مساحة فاضية'), findsOneWidget);
    expect(find.textContaining('could not save'), findsNothing);
    expect(find.text('محفوظ هنا · في الانتظار'), findsNothing);
    expect(find.text('جرّب تاني'), findsOneWidget);
    expect(find.text('انسخ الكتابة'), findsOneWidget);
    // And the row it belongs to does not claim to be synced.
    expect(find.text('مش محفوظ على الجهاز'), findsWidgets);
    expect(find.text('متزامن'), findsNothing);

    await expectLater(find.byType(TaskCardScreen), matchesGoldenFile('goldens/task_card_unsaved.png'));
  });
}
