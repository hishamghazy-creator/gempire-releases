/// The PIN gate: the screen that opens the encrypted local copy on this PC.
/// Two things are proven here, both in Arabic: what the card looks like, and
/// that a PIN the app turns down is turned down in Arabic, not English.
library;

import 'dart:ffi' show DynamicLibrary;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/secure_store.dart';
import 'package:gempire_desktop/src/screens/pin_gate.dart';
import 'package:gempire_desktop/src/strings.dart';
import 'package:gempire_desktop/src/settings/display_prefs.dart';
import 'package:gempire_desktop/src/theme.dart';
import 'package:gempire_sync/gempire_sync.dart';
import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;

import 'app_wiring_test.dart' show FakeServer;

import 'app_wiring_test.dart' show FakeSecureStore;

/// The third cause, as the security slice will throw it: the PIN was accepted
/// and this file is not the one it opens. Extended from the same parent the
/// panel branches on, so the render proves the branch and not a guess.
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
    // This frame was cut in Arabic; the program's default is English now, so a
    // golden test states the language it draws.
    uiLanguage = () => true;
  });
  tearDown(() => uiLanguage = () => DisplayPrefs.instance.arabic);

  setUpAll(() async {
    await _loadFont('Roboto', '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf');
    await _loadFont('NotoKufiArabic', '/usr/share/fonts/truetype/noto/NotoKufiArabic-Regular.ttf');
    await _loadFont('MaterialIcons',
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('first run on this PC: choose the PIN, in Arabic', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState(secure: FakeSecureStore());
    addTearDown(app.dispose);
    app.seed(userName: 'نور', locked: true);

    await tester.pumpWidget(_shell(PinGateScreen(app: app)));
    await tester.pumpAndSettle();

    expect(find.text('تعيين الرقم السري وفتح'), findsOneWidget);

    await expectLater(find.byType(PinGateScreen), matchesGoldenFile('goldens/pin_gate.png'));
  });

  testWidgets('a PIN the app turns down is refused in Arabic', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState(secure: FakeSecureStore());
    addTearDown(app.dispose);
    app.seed(userName: 'نور', locked: true);

    await tester.pumpWidget(_shell(PinGateScreen(app: app)));
    await tester.pumpAndSettle();

    // Too short.
    await tester.enterText(find.byType(TextField).first, '12');
    await tester.tap(find.text('تعيين الرقم السري وفتح'));
    await tester.pumpAndSettle();
    expect(find.text(Ar.pinTooShort), findsOneWidget);
    expect(find.textContaining('digits'), findsNothing);

    // Let the first message go away, so the next one is the one on screen.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Long enough, but the two entries disagree.
    await tester.enterText(find.byType(TextField).first, '123456');
    await tester.enterText(find.byType(TextField).last, '123457');
    await tester.tap(find.text('تعيين الرقم السري وفتح'));
    await tester.pumpAndSettle();
    expect(find.text(Ar.pinMismatch), findsOneWidget);
    expect(find.textContaining('match'), findsNothing);
  });

  testWidgets('a file from a newer version is a panel, not a snackbar', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState(secure: FakeSecureStore());
    addTearDown(app.dispose);
    app.seed(userName: 'نور', locked: true);
    app.fileBlocked = SchemaTooNewException(fileVersion: 5, buildVersion: 4);

    await tester.pumpWidget(_shell(PinGateScreen(app: app)));
    await tester.pumpAndSettle();

    expect(find.text('النسخة دي مش قادرة تفتح بياناتك'), findsOneWidget);
    expect(find.text('بياناتك زي ما هي، ما اتغيّرش فيها حاجة.'), findsOneWidget);
    expect(find.text('5'), findsOneWidget, reason: 'the file version is on screen');
    expect(find.text('4'), findsOneWidget, reason: 'and the version this build understands');
    expect(find.text('حدّث البرنامج'), findsOneWidget);
    expect(find.text('كلّم المسؤول'), findsOneWidget);
    // The PIN form is not behind it: the gate is blocked, not waiting.
    expect(find.text('تعيين الرقم السري وفتح'), findsNothing);
    expect(find.textContaining('newer version of the program'), findsNothing);

    await expectLater(find.byType(PinGateScreen), matchesGoldenFile('goldens/pin_gate_newer_file.png'));
  });

  testWidgets('a file whose tables changed is the same panel, in human words', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState(secure: FakeSecureStore());
    addTearDown(app.dispose);
    app.seed(userName: 'نور', locked: true);
    app.fileBlocked = SchemaMismatchException(table: 'task', missing: const ['stage_id', 'due_date']);

    await tester.pumpWidget(_shell(PinGateScreen(app: app)));
    await tester.pumpAndSettle();

    expect(find.text('النسخة دي مش قادرة تفتح بياناتك'), findsOneWidget);
    expect(find.text('بياناتك زي ما هي، ما اتغيّرش فيها حاجة.'), findsOneWidget);
    expect(find.text('task'), findsOneWidget);
    expect(find.textContaining('stage_id'), findsOneWidget);
    expect(find.textContaining('missing columns'), findsNothing);

    await expectLater(find.byType(PinGateScreen), matchesGoldenFile('goldens/pin_gate_changed_file.png'));
  });

  testWidgets('a lock loses nothing: the queue and the unsaved words survive it', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    open.overrideFor(OperatingSystem.linux,
        () => DynamicLibrary.open(Platform.environment['GEMPIRE_SQLITE'] ?? 'libsqlite3.so.0'));

    final tmp = Directory.systemTemp.createTempSync('gempire-lock-test');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final server = FakeServer();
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
    await app.choosePin('123456');
    await app.syncNow();

    // One write waiting for a line, and one this PC cannot keep at all.
    server.online = false;
    await app.syncNow();
    await app.editTask(2, title: 'تجميع صور الكاروسيل - مسودتي');
    await tester.runAsync(() async {
      for (var i = 0; i < 300 && app.busy; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    expect(app.queuedWritesFor(2), hasLength(1), reason: 'saved here, waiting');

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
    await app.editTask(1, title: 'كتابة سكريبت ريلز الشتاء - مسودة النت قاطع');
    expect(app.unsavedWrites, hasLength(1), reason: 'this PC could not keep it');

    // The lock, then the PIN again: a new engine on the same file.
    app.locked = true;
    await app.unlock('123456');

    expect(app.locked, isFalse);
    expect(app.queuedWritesFor(2), hasLength(1), reason: 'the queue is in the file, not in memory');
    expect(app.unsavedWrites, hasLength(1), reason: 'and the words the file could not hold are still there');
    expect(app.unsavedWrites.single.changes['title'], 'كتابة سكريبت ريلز الشتاء - مسودة النت قاطع');
  });

  testWidgets('right PIN, file will not open: its own sentence, no numbers', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState(secure: FakeSecureStore());
    addTearDown(app.dispose);
    app.seed(userName: 'نور', locked: true);
    // The real type, not a lookalike: the gate now switches on it explicitly.
    app.fileBlocked = StoreKeyException('the file will not open with this key');

    await tester.pumpWidget(_shell(PinGateScreen(app: app)));
    await tester.pumpAndSettle();

    expect(find.text('النسخة دي مش قادرة تفتح بياناتك'), findsOneWidget);
    expect(find.textContaining('الرقم السري اتقبل'), findsOneWidget);
    expect(find.text('بياناتك زي ما هي، ما اتغيّرش فيها حاجة.'), findsOneWidget);
    // No version numbers, and nothing claiming which of the two it is.
    expect(find.text('شكل الملف على الجهاز'), findsNothing);
    expect(find.textContaining('غلط'), findsNothing);
    expect(find.textContaining('بايت'), findsNothing);
    expect(find.text('كلّم المسؤول'), findsOneWidget);
    expect(find.text('ابدأ من جديد على الجهاز ده'), findsOneWidget);

    await expectLater(find.byType(PinGateScreen), matchesGoldenFile('goldens/pin_gate_key_mismatch.png'));
  });

  testWidgets('a file that belongs to another account on this PC: sign in as them, or start fresh',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState(secure: FakeSecureStore());
    addTearDown(app.dispose);
    app.seed(userName: 'نور', locked: true);
    app.fileBlocked = WrongAccountFileException(fileAccount: 'هشام', signedInAccount: 7);

    await tester.pumpWidget(_shell(PinGateScreen(app: app)));
    await tester.pumpAndSettle();

    // The panel, not the generic error path: the file is intact and the login
    // is simply not the one that owns it, so the person gets the way out.
    expect(find.text(Ar.fileBlockedTitle), findsOneWidget);
    expect(find.text(Ar.fileNothingChanged), findsOneWidget);
    expect(find.text(Ar.fileKeyAdvice), findsOneWidget);
    expect(find.textContaining('سجّل دخول بالحساب ده'), findsOneWidget);
    // Updating the program is not a way out of this one, so it is not offered.
    expect(find.text(Ar.updateProgram), findsNothing);
    expect(find.text(Ar.tellAdmin), findsOneWidget);

    await expectLater(find.byType(PinGateScreen), matchesGoldenFile('goldens/pin_gate_wrong_account.png'));
  });

  testWidgets('start fresh that could not delete the file: the panel says why', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState(secure: FakeSecureStore());
    addTearDown(app.dispose);
    app.seed(userName: 'نور', locked: true);
    app.fileBlocked = SchemaTooNewException(fileVersion: 5, buildVersion: 4);
    app.error = Ar.startFreshFileBusy;

    await tester.pumpWidget(_shell(PinGateScreen(app: app)));
    await tester.pumpAndSettle();

    expect(find.text(Ar.startFreshFileBusy), findsOneWidget);
    // The panel still explains itself: nothing was forgotten behind the failure.
    expect(find.text(Ar.fileNothingChanged), findsOneWidget);

    await expectLater(find.byType(PinGateScreen), matchesGoldenFile('goldens/pin_gate_start_fresh_busy.png'));
  });

  testWidgets('a PC with the earlier build\'s record: its own sentence, and the way out', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState(secure: FakeSecureStore());
    addTearDown(app.dispose);
    app.seed(userName: 'نور', locked: true);
    app.fileBlocked = LegacyPinRecordException();

    await tester.pumpWidget(_shell(PinGateScreen(app: app)));
    await tester.pumpAndSettle();

    expect(find.text(Ar.fileLegacyBody), findsOneWidget);
    expect(find.text(Ar.fileLegacyAdvice), findsOneWidget);
    expect(find.text(Ar.fileNothingChanged), findsOneWidget);
    expect(find.text(Ar.tellAdmin), findsOneWidget);
    expect(find.text(Ar.startFresh), findsOneWidget);
    // The PIN was never tried in this case, so nothing may say it was wrong.
    expect(find.textContaining('الرقم السري اتقبل'), findsNothing);
    expect(find.text(Ar.updateProgram), findsNothing, reason: 'updating is not the way out of this');

    await expectLater(find.byType(PinGateScreen), matchesGoldenFile('goldens/pin_gate_legacy.png'));
  });
}
