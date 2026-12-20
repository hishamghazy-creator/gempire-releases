/// A real render of the attendance screen: the punch that needs the office
/// network said plainly, the correction form that queues offline, and the
/// person's own requests with their states.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/main.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/strings.dart';
import 'package:gempire_desktop/src/screens/attendance.dart';
import 'package:gempire_desktop/src/screens/board.dart';
import 'package:gempire_desktop/src/shell/desktop_workspace.dart';
import 'package:gempire_desktop/src/screens/home/company_today_page.dart';
import 'package:gempire_desktop/src/theme.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'nav_manifest_test.dart' show payload;
import 'app_wiring_test.dart' show FakeSecureStore;

/// A key store that already has this person signed in, so the whole app can be
/// started the way it starts on a PC that has been used before.
class _SignedInSecure extends FakeSecureStore {
  @override
  Future<Map<String, dynamic>?> get account async => {'user_id': 1, 'name': 'نور', 'email': 'n@example.local'};
}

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
      // The shell mounts every page inside its own Scaffold; a page pumped on
      // its own needs the same ancestor its fields ask for.
      home: Scaffold(backgroundColor: ErpTheme.bg, body: home),
    );

void main() {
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

    // No rail on this PC yet: the screen keeps the word it always had rather
    // than drawing a blank header.
    await tester.pumpWidget(_shell(AttendanceScreen(app: app)));
    await tester.pumpAndSettle();
    expect(find.text(Ar.attendance), findsOneWidget);

    // The rail arrives with its own label for this route. The screen follows it,
    // so the menu item and the page it opens cannot drift apart again.
    app.navRail = NavRail.fromJson([
      {
        'link_id': 'nav.hr.attendance',
        'group_code': 'hr',
        'group_order': 4,
        'order': 1,
        'route': '/attendance',
        'label_ar': 'بصمة الحضور من السيرفر',
        'label_en': 'Attendance',
        'icon': 'fingerprint',
        'group_icon': 'users',
        'group_label_ar': 'الموارد البشرية',
        'group_label_en': 'HR',
        'section_codes': <String>[],
        'section_code': null,
        'permission_scoped': false,
      },
    ]);
    await tester.pumpWidget(_shell(AttendanceScreen(app: app)));
    await tester.pumpAndSettle();
    expect(find.text('بصمة الحضور من السيرفر'), findsOneWidget);
    expect(find.text(Ar.attendance), findsNothing);
  });

  testWidgets('attendance: the punch needs the office, the claim queues', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState();
    app.seed(
      userName: 'Nour',
      online: false,
      queued: 1,
      lastSync: DateTime(2026, 12, 17, 9, 42),
      queuedCorrections: [
        OutboxOp(
          operationId: 'op-corr-1',
          entityType: 'attendance_correction',
          entityId: 'tmp-1',
          action: 'create',
          payload: const {
            'client_operation_id': 'op-corr-1',
            'body': {
              'work_date': '2026-12-16',
              'check_in_at': '2026-12-16T09:10:00',
              'reason': 'النت كان قاطع الصبح ومقدرتش أبصم',
            },
          },
          baseVersion: null,
          state: 'pending',
          attempts: 0,
          createdAt: '2026-12-16T18:30:00Z',
        ),
      ],
      corrections: [
        {
          'correction_id': 3,
          'work_date': '2026-12-09',
          'reason': 'نسيت البصمة بعد ما خلصت',
          'status': 'rejected',
          'decide_note': 'مش مسجل إنك كنت هنا',
          'requested_at': '2026-12-09T19:00:00',
        },
        {
          'correction_id': 1,
          'work_date': '2026-12-10',
          'reason': 'النت قطع وقت الحضور',
          'status': 'approved',
          'decide_note': 'متأكد، النت كان قاطع',
          'requested_at': '2026-12-10T19:00:00',
        },
      ],
    );
    addTearDown(app.dispose);

    await tester.pumpWidget(_shell(AttendanceScreen(app: app)));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(AttendanceScreen),
      matchesGoldenFile('goldens/attendance.png'),
    );
  });

  testWidgets('attendance is not a trap: the rail is the way out', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState(secure: _SignedInSecure());
    addTearDown(app.dispose);
    app.seed(userName: 'نور', online: false);
    app.navRail = NavRail.tryFromCurrentJson(payload('manager'))!;

    await tester.pumpWidget(GempireDesktopApp(app: app));
    await tester.pumpAndSettle();

    // This test used to assert the shell's old landing page. The launch route
    // changed (main.dart now opens on '/'), so what it states instead is the
    // thing it actually needs: the shell drew, with the rail this walk uses.
    expect(find.byType(DesktopWorkspace), findsOneWidget);
    expect(find.byKey(const ValueKey('rail-group-human_resources')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('rail-group-human_resources')));
    await tester.pumpAndSettle();
    final attendance = app.navRail.groups
        .expand((g) => g.rows)
        .singleWhere((r) => r.route == '/attendance');
    await tester.tap(find.byKey(ValueKey(attendance.linkId)));
    await tester.pumpAndSettle();
    expect(find.byType(AttendanceScreen), findsOneWidget);

    // The page keeps no header of its own: the shell's rail is on screen the
    // whole time, which is how the web works too, so the way out is a row and
    // not a button the page has to remember to clear.
    expect(find.byType(AppBar), findsNothing);
    await tester.tap(find.byKey(const ValueKey('rail-group-workstation')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav.workstation.pipeline')));
    await tester.pumpAndSettle();
    expect(find.byType(AttendanceScreen), findsNothing);
    expect(find.byType(BoardScreen), findsOneWidget);
  });
}
