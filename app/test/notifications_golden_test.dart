/// A real render of the notifications screen: what the server told this person
/// about their own work, in Arabic, with the unread count and mark-read.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/strings.dart';
import 'package:gempire_desktop/src/screens/notifications.dart';
import 'package:gempire_desktop/src/shell/desktop_shell.dart';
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
  setUp(() => uiLanguage = () => true);
  tearDown(() => uiLanguage = () => DisplayPrefs.instance.arabic);

  setUpAll(() async {
    await _loadFont('Roboto', '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf');
    await _loadFont('NotoKufiArabic', '/usr/share/fonts/truetype/noto/NotoKufiArabic-Regular.ttf');
    await _loadFont('MaterialIcons',
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('the title comes from the rail, and falls back to its own word', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState();
    app.seed(userName: 'Nour', online: true, lastSync: DateTime(2026, 12, 17, 9, 42));
    addTearDown(app.dispose);

    await tester.pumpWidget(_shell(NotificationsScreen(app: app)));
    await tester.pumpAndSettle();
    expect(find.text(Ar.notifications), findsOneWidget);

    // The rail's own row for this page, at its own route. A screen that reads
    // it cannot disagree with the menu item that opened it.
    app.navRail = NavRail.fromJson([
      {
        'link_id': 'nav.comm.notifications',
        'group_code': 'communication',
        'group_order': 8,
        'order': 2,
        'route': '/communications/notifications',
        'label_ar': 'إشعارات التواصل من السيرفر',
        'label_en': 'Communication notifications',
        'icon': 'bell',
        'group_icon': 'message',
        'group_label_ar': 'التواصل',
        'group_label_en': 'Communication',
        'section_codes': <String>[],
        'section_code': null,
        'permission_scoped': false,
      },
    ]);
    await tester.pumpWidget(_shell(NotificationsScreen(app: app)));
    await tester.pumpAndSettle();
    expect(find.text('إشعارات التواصل من السيرفر'), findsOneWidget);
    expect(find.text(Ar.notifications), findsNothing);
  });

  testWidgets('notifications, unread and read', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState();
    app.seed(
      userName: 'Nour',
      online: true,
      queued: 0,
      lastSync: DateTime(2026, 12, 17, 9, 42),
      tasks: [
        TaskRow(
          taskId: 3,
          title: 'مراجعة بوست العيد الوطني',
          description: 'بوست جاهز لاعتماد النشر',
          status: 'Pending Approval',
          dueDate: '2026-12-17',
          stageId: 5,
          syncState: 'synced',
          syncNote: null,
          hidden: false,
        ),
      ],
      notifications: [
        NotificationRow(
          notificationId: 41,
          triggerType: 'task_approval_modification_required',
          relatedTaskId: 3,
          createdAt: '2026-12-17T07:10:00Z',
        ),
        NotificationRow(
          notificationId: 40,
          triggerType: 'leave_decided',
          relatedEscalationId: 12,
          createdAt: '2026-12-17T06:02:00Z',
        ),
        NotificationRow(
          notificationId: 39,
          triggerType: 'late_permission_granted',
          createdAt: '2026-12-16T15:40:00Z',
        ),
        NotificationRow(
          notificationId: 38,
          triggerType: 'payslip_ready',
          createdAt: '2026-12-15T09:00:00Z',
          readAt: '2026-12-15T09:30:00Z',
        ),
      ],
    );
    addTearDown(app.dispose);

    await tester.pumpWidget(
      _shell(
        ShellNavigator(open: (_) {}, child: NotificationsScreen(app: app)),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(NotificationsScreen),
      matchesGoldenFile('goldens/notifications.png'),
    );
  });
}
