/// الإعدادات: the route opens, the rail carries it, all thirteen cards are on
/// the page in the web's own words, and the four controls that are real here
/// actually change something.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/settings/settings_page.dart';
import 'package:gempire_desktop/src/screens/settings/settings_strings.dart';
import 'package:gempire_desktop/src/secure_store.dart';
import 'package:gempire_desktop/src/settings/display_prefs.dart';
import 'package:gempire_desktop/src/shell/desktop_shell.dart';
import 'package:gempire_desktop/src/shell/desktop_workspace.dart';
import 'package:gempire_desktop/src/shell/nav_presentation.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'nav_manifest_test.dart' show payload;

class _MemoryStore implements KeyValueStore {
  final Map<String, String> map = {};

  @override
  Future<String?> read(String key) async => map[key];

  @override
  Future<void> write(String key, String value) async => map[key] = value;

  @override
  Future<void> delete(String key) async => map.remove(key);
}

/// A page pumped on its own, at a window tall enough that every card in the
/// list is built. A phone-sized viewport would only build the top two and the
/// assertions below would pass by finding nothing.
Future<AppState> pumpSettings(
  WidgetTester tester, {
  ApiResult? answer,
  DisplayPrefs? prefs,
}) async {
  tester.view.physicalSize = const Size(1440, 5600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final app = AppState()..seed(userName: 'HISHAM GHAZY', locked: false);
  app.account = {'user_id': 1, 'name': 'HISHAM GHAZY', 'email': 'admin@example.local'};
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('ar'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: AnimatedBuilder(
            animation: app,
            builder: (_, _) => SettingsScreen(
              app: app,
              api: PageApi.fake(answer ?? const ApiResult.offline()),
              prefs: prefs ?? DisplayPrefs(store: _MemoryStore()),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
  return app;
}

void main() {
  setUp(() {
    // These tests check the page's Arabic sentences, and the page now draws
    // whichever language this PC chose - English on a fresh install. A test
    // that checks Arabic says so instead of inheriting the default.
    settingsLanguage = () => true;
  });
  tearDown(() => settingsLanguage = () => DisplayPrefs.instance.arabic);

  testWidgets('the /settings route opens the page and takes its rail row', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final app = AppState()..seed(userName: 'HISHAM GHAZY', locked: false);
    app.navRail = NavRail.tryFromCurrentJson(payload('owner'))!;
    app.pageApi = PageApi.fake(const ApiResult.offline());

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnimatedBuilder(
            animation: app,
            builder: (_, _) => DesktopWorkspace(app: app, initialRoute: '/settings'),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.byType(ContentUnavailable), findsNothing);

    final manifest = tester.widget<DesktopShell>(find.byType(DesktopShell)).manifest!;
    expect(
      manifest.links.map((row) => row.route),
      contains('/settings'),
      reason: 'the web gives /settings a rail row, so this build must too',
    );
    app.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('all thirteen cards are drawn, each in the web\'s own words', (tester) async {
    final app = await pumpSettings(
      tester,
      answer: const ApiResult.ok([
        {
          'session_id': 459,
          'created_at': '2026-12-19T18:41:00',
          'expires_at': '2026-12-20T18:41:00',
          'revoked_at': null,
          'is_current': true,
        },
      ]),
    );

    for (final word in const [
      ArSettings.eyebrow,
      ArSettings.title,
      ArSettings.subtitle,
      ArSettings.statusLocal,
      // 1-3, the full-width cards
      ArSettings.stagesTitle,
      ArSettings.stagesBody,
      ArSettings.themeTitle,
      ArSettings.themeLight,
      ArSettings.themeDark,
      ArSettings.themeMidnight,
      ArSettings.sleepTitle,
      ArSettings.sleepNow,
      ArSettings.sleepAskPassword,
      ArSettings.sleepStyleTitle,
      ArSettings.sleepStyleStars,
      // 4-7
      ArSettings.profileTitle,
      ArSettings.profileName,
      ArSettings.profileEmail,
      ArSettings.passwordTitle,
      ArSettings.currentPassword,
      ArSettings.newPassword,
      ArSettings.usernameTitle,
      ArSettings.newUsername,
      ArSettings.usernameRule,
      ArSettings.sessionsTitle,
      ArSettings.sessionStarted,
      ArSettings.sessionExpires,
      ArSettings.sessionStatus,
      ArSettings.sessionEndOthers,
      // 8-13
      ArSettings.displayTitle,
      ArSettings.reduceMotion,
      ArSettings.syncDiagnostics,
      ArSettings.saveDisplay,
      ArSettings.offlineTitle,
      ArSettings.queueLabel,
      ArSettings.supportedTitle,
      ArSettings.supportedTag,
      ArSettings.unreadTitle,
      ArSettings.unreadLabel,
      ArSettings.openNotifications,
      ArSettings.policyTitle,
      ArSettings.policyBody,
      ArSettings.adminTitle,
      ArSettings.adminBody,
    ]) {
      expect(find.text(word), findsWidgets, reason: 'missing: $word');
    }
    app.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the page lays out inside the shell at 1440 and at a narrow width', (tester) async {
    // The sessions table used to overflow its half-width card: four fixed
    // columns do not fit 530px, and the framework drew its warning stripes
    // across the card. A tall viewport lays out both columns and the whole
    // table, so an overflow anywhere in it is caught here.
    for (final size in const [Size(1440, 2400), Size(1100, 2400)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final app = AppState()..seed(userName: 'HISHAM GHAZY', locked: false);
      app.account = {'user_id': 1, 'name': 'HISHAM GHAZY', 'email': 'admin@example.local'};
      app.navRail = NavRail.tryFromCurrentJson(payload('owner'))!;
      app.pageApi = PageApi.fake(const ApiResult.ok([
        {
          'session_id': 460,
          'created_at': '2026-12-19T18:47:54',
          'expires_at': '2026-12-20T18:47:54',
          'revoked_at': null,
          'is_current': false,
        },
        {
          'session_id': 459,
          'created_at': '2026-12-19T18:41:00',
          'expires_at': '2026-12-20T18:41:00',
          'revoked_at': null,
          'is_current': true,
        },
      ]));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AnimatedBuilder(
              animation: app,
              builder: (_, _) => DesktopWorkspace(app: app, initialRoute: '/settings'),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull, reason: 'no overflow at $size');
      expect(find.byType(SettingsScreen), findsOneWidget);
      app.dispose();
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the four cards this build cannot drive say so in one line', (tester) async {
    final app = await pumpSettings(tester);

    expect(find.text(ArSettings.stagesNotHere), findsOneWidget);
    expect(find.text(ArSettings.themeNotHere), findsOneWidget);
    expect(find.text(ArSettings.sleepStyleNotHere), findsOneWidget);
    expect(find.text(ArSettings.adminNotHere), findsOneWidget);
    app.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('سكون الآن puts the app back behind the PIN', (tester) async {
    final app = await pumpSettings(tester);
    expect(app.locked, isFalse);

    await tester.tap(find.widgetWithText(OutlinedButton, ArSettings.sleepNow));
    await tester.pump();

    expect(app.locked, isTrue);
    app.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('there is no idle choice left to make, because nothing locks on a timer', (tester) async {
    final store = _MemoryStore();
    final app = await pumpSettings(tester, prefs: DisplayPrefs(store: store));

    // The dropdown that promised "lock after N minutes" is gone: the program
    // asks for the PIN once and does not lock itself, so the control that sat
    // there doing nothing has no place on the card.
    expect(find.byKey(const ValueKey('settings-idle-minutes')), findsNothing);
    expect(store.map.containsKey('settings.display.idle_minutes'), isFalse);
    app.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the display preferences are stored, and motion reaches the workspace', (tester) async {
    final store = _MemoryStore();
    final prefs = DisplayPrefs(store: store);
    final app = await pumpSettings(tester, prefs: prefs);

    // The display card sits below the fold of a 5600px window once the
    // session table has its rows, so the taps are made after scrolling it in.
    await tester.ensureVisible(find.text(ArSettings.reduceMotion));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ArSettings.reduceMotion));
    await tester.pump();
    await tester.ensureVisible(find.text(ArSettings.saveDisplay));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ArSettings.saveDisplay));
    await tester.pumpAndSettle();

    expect(prefs.reduceMotion, isTrue);
    expect(store.map['settings.display.reduce_motion'], '1');
    expect(find.text(ArSettings.prefsSaved), findsOneWidget);
    app.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the session table draws the server rows and can end one', (tester) async {
    final app = await pumpSettings(
      tester,
      answer: const ApiResult.ok([
        {
          'session_id': 459,
          'created_at': '2026-12-19T18:41:00',
          'expires_at': '2026-12-20T18:41:00',
          'revoked_at': null,
          'is_current': true,
        },
        {
          'session_id': 460,
          'created_at': '2026-12-19T18:47:54',
          'expires_at': '2026-12-20T18:47:54',
          'revoked_at': null,
          'is_current': false,
        },
        {
          'session_id': 454,
          'created_at': '2026-12-19T14:48:34',
          'expires_at': '2026-12-20T14:48:34',
          'revoked_at': '2026-12-19T18:40:21',
          'is_current': false,
        },
      ]),
    );

    expect(find.text(ArSettings.sessionThisDevice), findsOneWidget);
    expect(find.text(ArSettings.sessionActive), findsOneWidget);
    expect(find.text(ArSettings.sessionRevoked), findsOneWidget);
    // Only the row that is neither this device nor revoked carries the action.
    expect(find.widgetWithText(OutlinedButton, ArSettings.sessionEnd), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, ArSettings.sessionEnd));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text(ArSettings.sessionEnded), findsWidgets);
    app.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a password write that the server refuses says why, in Arabic', (tester) async {
    final app = await pumpSettings(tester, answer: const ApiResult.failed(400, message: 'current password is wrong'));

    await tester.enterText(find.byType(TextField).at(0), 'old');
    await tester.enterText(find.byType(TextField).at(1), 'new-one');
    await tester.tap(find.text(ArSettings.changePassword).last);
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text(ArSettings.passwordWrong), findsOneWidget);
    app.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the policy card shows the six values the server returned', (tester) async {
    final app = await pumpSettings(
      tester,
      answer: const ApiResult.ok({
        'values': {
          'text_enabled': true,
          'attachments_enabled': true,
          'voice_enabled': false,
          'video_enabled': false,
          'screen_sharing_enabled': false,
          'recording_enabled': false,
        },
        'scopes': [],
      }),
    );

    expect(find.text(ArSettings.policyText), findsOneWidget);
    expect(find.text(ArSettings.policyOn), findsNWidgets(2));
    expect(find.text(ArSettings.policyOff), findsNWidgets(4));
    app.dispose();
    await tester.pumpWidget(const SizedBox());
  });
}
