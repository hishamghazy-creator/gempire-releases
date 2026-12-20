/// The attendance register sheet, rendered by the program's own widgets inside
/// the real shell at 1440x900, on two days the live API really returned.
///
/// The fixtures are the server's own bodies, copied from
/// `/attendance/day` and `/attendance/day-records` on gempire-web's API:
/// 2026-12-07 (three punches, one of them with no check-out, four people with
/// a record of the day) and 2026-12-19 (nobody punched, 23 refused attempts).
/// Both days are in the past, so no picture depends on the hour it is taken;
/// the 18:00 rule is proved separately, with a pinned clock.
library;

import 'dart:io';

// The same Material import every page in this app uses.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/attendance/attendance_register_data.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/screens/attendance.dart';
import 'package:gempire_desktop/src/screens/attendance/attendance_register_page.dart';
import 'package:gempire_desktop/src/secure_store.dart';
import 'package:gempire_desktop/src/settings/display_prefs.dart';
import 'package:gempire_desktop/src/shell/desktop_workspace.dart';
import 'package:gempire_desktop/src/shell/desktop_shell.dart';
import 'package:gempire_desktop/src/shell/workspace_chrome.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'nav_manifest_test.dart' show payload;

/// Answers each page read from a canned body, keyed by path and day.
class RegisterApi extends PageApi {
  RegisterApi(this.responses) : super.fake(const ApiResult.notFound());

  final Map<String, ApiResult> responses;
  final gets = <String>[];

  @override
  Future<ApiResult> get(
    String path, {
    Map<String, String> query = const {},
  }) async {
    final key = '$path?${query['work_date'] ?? ''}';
    gets.add(key);
    return responses[key] ?? const ApiResult.notFound();
  }
}

Map<String, dynamic> employee(
  int id,
  String name,
  int lateMonth, {
  Map<String, dynamic>? record,
}) => {
  'user_id': id,
  'name': name,
  'record': record,
  'late_month_minutes': lateMonth,
};

Map<String, dynamic> punch(
  int attendanceId,
  String checkIn,
  String? checkOut, {
  int late = 0,
  String source = 'electronic',
  String? manualReason,
}) => {
  'attendance_id': attendanceId,
  'check_in_local': checkIn,
  'check_out_local': checkOut,
  'check_in_ip_matched': true,
  'check_out_ip_matched': checkOut == null ? null : true,
  'source': source,
  'manual_reason': manualReason,
  'late_minutes': late,
  'overtime_minutes': 0,
};

/// 2026-12-07: what the API returned for that day.
final day07 = {
  'work_date': '2026-12-07',
  'employees': [
    employee(34, 'Instinct Review - not staff', 0),
    employee(33, 'Play Review - not a staff account', 0),
    employee(31, 'Play Reviewer — Demo', 0),
    employee(
      5,
      'ابراهيم الجوهرى',
      526,
      record: punch(14, '13:30', '13:34', late: 270),
    ),
    employee(9, 'احمد عجاج', 0),
    employee(
      2,
      'الاء ابو النجا',
      540,
      record: punch(15, '13:43', '13:43', late: 283),
    ),
    employee(20, 'بسنت', 269),
    employee(21, 'تقى', 0),
    employee(
      4,
      'حسن ابو النور',
      526,
      record: punch(13, '13:30', '16:34', late: 270),
    ),
    employee(19, 'حسن الغرباوي', 0),
    employee(7, 'سلمى محمود', 0),
    employee(6, 'شادى', 0),
    employee(10, 'عبد الرحمن قاسم', 0),
    employee(8, 'مهاب', 0),
    employee(22, 'نغم', 0),
  ],
  'can_edit_punches': true,
  'can_export_register': true,
};

/// 2026-12-17: four punches, one of them never checked out.
final day17 = {
  'work_date': '2026-12-17',
  'employees': [
    employee(
      5,
      'ابراهيم الجوهرى',
      760,
      record: punch(31, '12:54', null, late: 234),
    ),
    employee(
      2,
      'الاء ابو النجا',
      995,
      record: punch(32, '16:35', '16:39', late: 455),
    ),
    employee(
      4,
      'حسن ابو النور',
      530,
      record: punch(33, '09:04', null, late: 4),
    ),
    employee(
      8,
      'مهاب',
      958,
      record: punch(34, '16:59', '16:59', late: 479),
    ),
    employee(9, 'احمد عجاج', 0),
    employee(20, 'بسنت', 269),
    employee(21, 'تقى', 0),
    employee(19, 'حسن الغرباوي', 0),
    employee(7, 'سلمى محمود', 0),
    employee(6, 'شادى', 0),
    employee(10, 'عبد الرحمن قاسم', 0),
    employee(22, 'نغم', 0),
  ],
  'can_edit_punches': true,
  'can_export_register': true,
};

final records07 = {
  'work_date': '2026-12-07',
  'employees': [
    {
      'user_id': 9,
      'records': [
        {'kind': 'late_permission', 'ref_id': 2, 'minutes': 30, 'text': ''},
      ],
    },
    {
      'user_id': 2,
      'records': [
        {'kind': 'late_permission', 'ref_id': 1, 'minutes': 60, 'text': ''},
        {'kind': 'late', 'minutes': 283},
      ],
    },
    {
      'user_id': 1,
      'records': [
        {'kind': 'late', 'minutes': 283},
      ],
    },
    {
      'user_id': 4,
      'records': [
        {'kind': 'late', 'minutes': 270},
      ],
    },
    {
      'user_id': 5,
      'records': [
        {'kind': 'late', 'minutes': 270},
      ],
    },
  ],
  'attempts': <Object>[],
};

final records17 = {
  'work_date': '2026-12-17',
  'employees': [
    {
      'user_id': 5,
      'records': [
        {'kind': 'late', 'minutes': 234},
      ],
    },
    {
      'user_id': 2,
      'records': [
        {'kind': 'late', 'minutes': 455},
      ],
    },
    {
      'user_id': 4,
      'records': [
        {'kind': 'late', 'minutes': 4},
      ],
    },
    {
      'user_id': 8,
      'records': [
        {'kind': 'late', 'minutes': 479},
      ],
    },
  ],
  'attempts': <Object>[],
};

/// 2026-12-19: 23 refused punches, in the order and with the addresses the
/// server returned. Nobody punched that day.
final day19 = {
  'work_date': '2026-12-19',
  'employees': [
    employee(34, 'Instinct Review - not staff', 0),
    employee(33, 'Play Review - not a staff account', 0),
    employee(31, 'Play Reviewer — Demo', 0),
    employee(5, 'ابراهيم الجوهرى', 1462),
    employee(9, 'احمد عجاج', 0),
    employee(2, 'الاء ابو النجا', 1390),
    employee(20, 'بسنت', 269),
    employee(21, 'تقى', 357),
    employee(4, 'حسن ابو النور', 889),
    employee(19, 'حسن الغرباوي', 0),
    employee(7, 'سلمى محمود', 0),
    employee(6, 'شادى', 0),
    employee(10, 'عبد الرحمن قاسم', 0),
    employee(8, 'مهاب', 479),
    employee(22, 'نغم', 0),
  ],
  'can_edit_punches': true,
  'can_export_register': true,
};

List<Map<String, dynamic>> attempts19() {
  Map<String, dynamic> attempt(
    int user,
    String at,
    String ip,
    bool allowed,
    bool own,
  ) => {
    'user_id': user,
    'kind': 'attempt',
    'at': at,
    'recorded_at': '2026-12-19T$at+02:00',
    'punch_kind': 'check_in',
    'ip': ip,
    'allowed': allowed,
    'own_entry': own,
    'text': 'خارج شبكة الشركة',
  };
  return [
    attempt(33, '04:59', '108.177.24.178', false, false),
    for (var i = 0; i < 5; i++)
      attempt(2, '11:37', '197.43.204.187', true, true),
    for (var i = 0; i < 9; i++)
      attempt(2, '16:54', '197.43.204.187', true, true),
    attempt(5, '16:54', '197.43.204.187', true, true),
    attempt(4, '16:54', '197.43.204.187', true, true),
    for (var i = 0; i < 3; i++)
      attempt(2, '17:02', '197.43.204.187', true, true),
    for (var i = 0; i < 3; i++)
      attempt(9, '18:11', '41.32.148.9', false, false),
  ];
}

final records19 = {
  'work_date': '2026-12-19',
  'employees': <Object>[],
  'attempts': attempts19(),
};

Future<void> loadFonts() async {
  await (FontLoader(
    'Cairo',
  )..addFont(rootBundle.load('assets/fonts/cairo-variable.ttf'))).load();
  final sdk = Platform.environment['FLUTTER_ROOT'];
  if (sdk == null) return;
  final latin = File('$sdk/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf');
  if (latin.existsSync()) {
    await (FontLoader('Segoe UI')
          ..addFont(Future.value(ByteData.sublistView(latin.readAsBytesSync()))))
        .load();
  }
  final material = File(
    '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (material.existsSync()) {
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(material.readAsBytesSync()))))
        .load();
  }
}

/// The program's own shell, with the register page as its body and the day
/// pinned, so a picture never depends on when it was taken.
Widget shellWith(Widget body) {
  final owner = NavRail.tryFromCurrentJson(payload('owner'))!;
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: workspaceTheme(true),
    home: Scaffold(
      body: DesktopShell(
        manifest: owner,
        chromeTheme: workspaceTheme,
        colors: workspaceColors,
        icons: workspaceIcon,
        brandMark: workspaceBrand(),
        accountName: 'HISHAM GHAZY',
        online: true,
        syncLabel: 'تمت مزامنة كل التغييرات',
        unread: 88,
        notifications: const [],
        body: (context, destination, arabic, _) => body,
        initialRoute: '/attendance',
        version: '1.3.148',
        onSignOut: () {},
        onSleep: () {},
        loadProjects: () async => const [],
      ),
    ),
  );
}

late final DisplayPrefs _arabicPrefs;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final store = _GoldenStore()..map['settings.display.arabic'] = '1';
    _arabicPrefs = DisplayPrefs(store: store);
    await _arabicPrefs.load();
  });
  setUpAll(loadFonts);

  testWidgets('the register at 1440x900: a day with punches', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final api = RegisterApi({
      '/attendance/day?2026-12-07': ApiResult.ok(day07),
      '/attendance/day-records?2026-12-07': ApiResult.ok(records07),
    });

    await tester.pumpWidget(
      shellWith(
        AttendanceRegisterScreen(api: api, initialDay: DateTime(2026, 12, 7)),
      ),
    );
    await tester.pumpAndSettle();

    // The counters are the day's own numbers.
    expect(find.text('متأخر'), findsOneWidget);
    expect(find.text('الاء ابو النجا'), findsOneWidget);
    // A punch that never checked out says so rather than leaving a blank.
    expect(find.text('البصمة متسجلتش'), findsWidgets);
    // Four people carry a record of the day, so four rows offer the note.
    expect(find.textContaining('ملاحظة'), findsNWidgets(4));

    await expectLater(
      find.byType(DesktopShell),
      matchesGoldenFile('goldens/attendance_register_day_ar.png'),
    );
  });

  testWidgets('the register at 1440x900: the refused attempts', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final api = RegisterApi({
      '/attendance/day?2026-12-19': ApiResult.ok(day19),
      '/attendance/day-records?2026-12-19': ApiResult.ok(records19),
    });

    await tester.pumpWidget(
      shellWith(
        AttendanceRegisterScreen(api: api, initialDay: DateTime(2026, 12, 19)),
      ),
    );
    await tester.pumpAndSettle();

    // One day picker over both halves: the tab carries the count.
    expect(find.text('محاولات فاشلة 23'), findsOneWidget);
    await tester.tap(find.text('محاولات فاشلة 23'));
    await tester.pumpAndSettle();

    expect(find.text('197.43.204.187'), findsWidgets);
    await expectLater(
      find.byType(DesktopShell),
      matchesGoldenFile('goldens/attendance_register_attempts_ar.png'),
    );
  });

  testWidgets('the register at 1440x900: before the day is over', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final api = RegisterApi({
      '/attendance/day?2026-12-19': ApiResult.ok(day19),
      '/attendance/day-records?2026-12-19': ApiResult.ok(records19),
    });

    // The clock is pinned at 11:30 on the same day: nobody has punched yet and
    // nobody is absent, which is the rule the web applies until 18:00.
    await tester.pumpWidget(
      shellWith(
        AttendanceRegisterScreen(
          api: api,
          initialDay: DateTime(2026, 12, 19),
          now: () => DateTime(2026, 12, 19, 11, 30),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('لسه مسجلش'), findsWidgets);
    expect(find.text('غايب'), findsOneWidget); // the counter label, at zero
    await expectLater(
      find.byType(DesktopShell),
      matchesGoldenFile('goldens/attendance_register_pending_ar.png'),
    );
  });

  testWidgets('a failed read is said, not drawn as an empty day', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final api = RegisterApi(const {});
    await tester.pumpWidget(
      shellWith(
        AttendanceRegisterScreen(api: api, initialDay: DateTime(2026, 12, 7)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('مش قادر أقرأ سجل اليوم من السيرفر.'), findsOneWidget);
    expect(find.text('مفيش حد في اليوم ده.'), findsNothing);
  });

  testWidgets('the door on the attendance page opens the sheet', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final app = AppState()..seed(userName: 'Fixture');
    app.navRail = NavRail.tryFromCurrentJson(payload('owner'))!;
    app.pageApi = PageApi.fake(const ApiResult.offline());

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnimatedBuilder(
            animation: app,
            builder: (_, _) =>
                DesktopWorkspace(app: app, initialRoute: '/attendance', prefs: _arabicPrefs),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(AttendanceScreen), findsOneWidget);

    // HR's own gold button, carrying the web's label for this door.
    await tester.tap(find.text('سجل الحضور').first);
    await tester.pumpAndSettle();

    expect(find.byType(AttendanceRegisterScreen), findsOneWidget);
    expect(find.byType(AttendanceScreen), findsNothing);
    app.dispose();
  });

  group('the rules the counters and the rows share', () {
    final person = AttendanceEmployee(userId: 1, name: 'نور');
    const leave = AttendanceDayRecord(kind: 'leave');

    test('before 18:00 today a person with no punch is not yet, not absent', () {
      final morning = DateTime(2026, 12, 19, 11, 30);
      expect(
        AttendanceRegisterRules.state(
          person,
          const [],
          isToday: true,
          now: morning,
        ),
        AttendanceRowState.notYet,
      );
      expect(
        AttendanceRegisterRules.state(
          person,
          const [],
          isToday: false,
          now: morning,
        ),
        AttendanceRowState.absent,
      );
    });

    test('after 18:00 today the same person is absent', () {
      expect(
        AttendanceRegisterRules.state(
          person,
          const [],
          isToday: true,
          now: DateTime(2026, 12, 19, 18, 1),
        ),
        AttendanceRowState.absent,
      );
    });

    test('approved leave is leave, never absent', () {
      expect(
        AttendanceRegisterRules.state(
          person,
          const [leave],
          isToday: false,
          now: DateTime(2026, 12, 19, 20),
        ),
        AttendanceRowState.leave,
      );
    });

    test('the month late figure keeps the web format', () {
      expect(AttendanceRegisterRules.late(0, arabic: true), '—');
      expect(AttendanceRegisterRules.late(45, arabic: true), '45د');
      expect(AttendanceRegisterRules.late(60, arabic: true), '1س');
      expect(AttendanceRegisterRules.late(1462, arabic: true), '24س 22د');
    });

    test('the worked span is the two stamps, and nothing else', () {
      final p = AttendancePunch(
        attendanceId: 1,
        checkInLocal: '13:30',
        checkOutLocal: '16:34',
      );
      expect(AttendanceRegisterRules.worked(p), '3:04');
      expect(
        AttendanceRegisterRules.worked(
          const AttendancePunch(attendanceId: 2, checkInLocal: '09:04'),
        ),
        '',
      );
    });
  });
}

/// The frames and sentences in these tests are Arabic, and the program's
/// default is English now: the test states the language it is checking.
class _GoldenStore implements KeyValueStore {
  final Map<String, String> map = {};
  @override
  Future<String?> read(String key) async => map[key];
  @override
  Future<void> write(String key, String value) async => map[key] = value;
  @override
  Future<void> delete(String key) async => map.remove(key);
}
