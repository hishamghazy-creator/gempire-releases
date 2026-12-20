// Real renders of the human-resources screens, on the same data the live
// system holds today.
//
// These are not mockups: each one pumps the page widget the shell mounts, with
// the workspace theme, the Arabic locale and the bundled Cairo face, at the
// same 1440x900 viewport the web screenshots were taken at. The fixtures are
// copied from the live API's own answers (same names, same dates, same
// numbers), so a picture here and a picture of the web are a comparison of the
// two programs and not of two different data sets.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/settings/display_prefs.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/design/desktop_theme.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/attendance.dart';
import 'package:gempire_desktop/src/screens/hr/departments_page.dart';
import 'package:gempire_desktop/src/screens/hr/employees_page.dart';
import 'package:gempire_desktop/src/screens/hr/hr_overview_page.dart';
import 'package:gempire_desktop/src/screens/hr/my_card_page.dart';
import 'package:gempire_desktop/src/screens/leave_page.dart';
import 'package:gempire_sync/gempire_sync.dart';

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Widget _shell(Widget home) => MaterialApp(
  debugShowCheckedModeBanner: false,
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar')],
  localizationsDelegates: const [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  theme: DesktopTheme.dark(arabic: true),
  home: home,
);

/// Answers each path with the body the live API returns for it.
class _LiveAnswers implements ApiTransport {
  _LiveAnswers(this.answers);
  final Map<String, Object?> answers;

  @override
  Future<ApiResult> send(ApiRequest request) async {
    final body = answers[request.path];
    if (body == null) return const ApiResult.notFound();
    if (body == _missing) return const ApiResult.notFound();
    return ApiResult.ok(body);
  }
}

const _missing = Object();

// ------------------------------------------------------------------ fixtures
// Copied from the live answers on 2026-12-19, trimmed only where a list was
// longer than the screen.

Map<String, Object?> _attendanceAnswers({Map<String, Object?>? record}) => {
  '/attendance/today': {
    'work_date': '2026-12-19',
    'work_start': '09:00',
    'work_end': '17:00',
    'late_month_minutes': 283,
    'record': record,
    'is_management': true,
    'can_view_register': true,
    'can_manual_entry': true,
    'can_edit_punches': true,
    'office_code_required': false,
    'office_code_seconds': 60,
  },
  '/attendance/my': {
    'records': [
      {
        'attendance_id': 16,
        'user_id': 1,
        'work_date': '2026-12-07',
        'check_in_local': '13:43',
        'check_out_local': '13:44',
        'late_minutes': 283,
        'overtime_minutes': 0,
        'source': 'electronic',
        'manual_reason': null,
      },
    ],
    'overtime': [],
  },
  '/attendance/overtime': [
    {
      'overtime_id': 2,
      'user_id': 1,
      'work_date': '2026-12-11',
      'minutes': 95,
      'status': 'approved',
    },
    {
      'overtime_id': 3,
      'user_id': 1,
      'work_date': '2026-12-14',
      'minutes': 45,
      'status': 'pending',
    },
  ],
  '/attendance/day': {
    'work_date': '2026-12-19',
    'employees': [
      for (final entry in const [
        (34, 'Instinct Review - not staff', 0),
        (33, 'Play Review - not a staff account', 0),
        (31, 'Play Reviewer — Demo', 0),
        (5, 'ابراهيم الجوهرى', 1462),
        (9, 'احمد عجاج', 0),
        (2, 'الاء ابو النجا', 1390),
        (20, 'بسنت', 269),
        (21, 'تقى', 357),
        (4, 'حسن ابو النور', 0),
        (6, 'حسن الغرباوي', 0),
        (7, 'سلمى محمود', 0),
        (8, 'شادى', 0),
        (10, 'عبد الرحمن قاسم', 0),
        (11, 'مهاب', 0),
        (12, 'نغم', 0),
      ])
        {
          'user_id': entry.$1,
          'name': entry.$2,
          'record': null,
          'late_month_minutes': entry.$3,
        },
    ],
  },
  '/attendance/settings': {
    'office_network_configured': true,
    'office_network_count': 5,
    'client_ip': '9.236.192.252',
    'can_edit_settings': true,
    'on_office_network_now': false,
    'work_start': '09:00',
    'work_end': '17:00',
    'office_code_enabled': false,
    'office_code_seconds': 60,
    'office_screen_key': '12d15b5db7416af44f238ea4ab51a05e',
  },
};

const _leaveRows = [
  {
    'leave_id': 9,
    'user_id': 4,
    'start_date': '2026-12-20',
    'end_date': '2026-12-20',
    'days': 1,
    'reason': null,
    'status': 'cancelled',
    'decided_by_user_id': null,
    'decision_note': null,
    'kind': 'regular',
    'is_paid': true,
    'requested_at': '2026-12-07T13:05:02.294938',
  },
  {
    'leave_id': 10,
    'user_id': 4,
    'start_date': '2026-12-08',
    'end_date': '2026-12-20',
    'days': 11,
    'reason': null,
    'status': 'cancelled',
    'decided_by_user_id': null,
    'decision_note': null,
    'kind': 'regular',
    'is_paid': true,
    'requested_at': '2026-12-07T13:06:11.211613',
  },
  {
    'leave_id': 8,
    'user_id': 4,
    'start_date': '2026-12-08',
    'end_date': '2026-12-08',
    'days': 1,
    'reason': null,
    'status': 'cancelled',
    'decided_by_user_id': null,
    'decision_note': null,
    'kind': 'regular',
    'is_paid': true,
    'requested_at': '2026-12-07T13:03:10.109410',
  },
  {
    'leave_id': 7,
    'user_id': 4,
    'start_date': '2026-12-07',
    'end_date': '2026-12-07',
    'days': 1,
    'reason': null,
    'status': 'cancelled',
    'decided_by_user_id': null,
    'decision_note': null,
    'kind': 'regular',
    'is_paid': true,
    'requested_at': '2026-12-06T10:58:22.393012',
  },
];

const _departments = [
  {
    'department_id': 2,
    'department_name': 'MANAGMENT TEAM',
    'status': 'active',
    'parent_department_id': null,
    'head_user_id': 1,
    'roles': [
      {'role_id': 1, 'role_name': 'Owner / Co-Founder'},
      {'role_id': 11, 'role_name': 'owner \\ co-founder'},
      {'role_id': 12, 'role_name': 'operation co-ordenator'},
    ],
  },
  {
    'department_id': 3,
    'department_name': 'ACCOUNT MANAGMENT',
    'status': 'active',
    'parent_department_id': 2,
    'head_user_id': null,
    'roles': [
      {'role_id': 9, 'role_name': 'contenr writer'},
      {'role_id': 13, 'role_name': 'Account manager'},
    ],
  },
  {
    'department_id': 4,
    'department_name': 'CONTENT TEAM',
    'status': 'active',
    'parent_department_id': 3,
    'head_user_id': null,
    'roles': <Map<String, Object?>>[],
  },
  {
    'department_id': 5,
    'department_name': 'DESIGN TEAM',
    'status': 'active',
    'parent_department_id': 3,
    'head_user_id': 5,
    'roles': [
      {'role_id': 8, 'role_name': 'designer'},
    ],
  },
  {
    'department_id': 6,
    'department_name': 'PHOTOGRAPHY',
    'status': 'active',
    'parent_department_id': 3,
    'head_user_id': 9,
    'roles': [
      {'role_id': 10, 'role_name': 'photographer'},
    ],
  },
  {
    'department_id': 7,
    'department_name': 'VIDEOGRAPHY',
    'status': 'active',
    'parent_department_id': 3,
    'head_user_id': null,
    'roles': <Map<String, Object?>>[],
  },
];

const _people = [
  (1, 'HISHAM GHAZY', 2, 'CEO', 1),
  (3, 'MOSTAPHA GHAZY', 2, null, 1),
  (2, 'الاء ابو النجا', 2, 'OPERATION CO-ORDENATOR', 12),
  (4, 'حسن ابو النور', 5, 'Photographer', 10),
  (9, 'احمد عجاج', 6, 'Photographer', 10),
  (5, 'ابراهيم الجوهرى', 5, 'Designer', 8),
  (20, 'بسنت', 4, 'Content Writer', 9),
  (21, 'تقى', 4, 'Content Writer', 9),
  (6, 'حسن الغرباوي', 7, 'Videographer', 14),
  (7, 'سلمى محمود', 3, 'Account manager', 13),
  (8, 'شادى', 7, null, 14),
  (10, 'عبد الرحمن قاسم', 4, null, 9),
  (11, 'مهاب', 6, null, 10),
  (12, 'نغم', 5, null, 8),
  (31, 'Play Reviewer — Demo', null, null, 18),
  (33, 'Play Review - not a staff account', null, 'Google Play reviewer (read only)', 18),
  (34, 'Instinct Review - not staff', null, null, 18),
];

const _roles = [
  {'role_id': 1, 'role_name': 'Owner / Co-Founder', 'department_id': 2},
  {'role_id': 12, 'role_name': 'operation co-ordenator', 'department_id': 2},
  {'role_id': 13, 'role_name': 'Account manager', 'department_id': 3},
  {'role_id': 9, 'role_name': 'contenr writer', 'department_id': 3},
  {'role_id': 8, 'role_name': 'designer', 'department_id': 5},
  {'role_id': 2, 'role_name': 'Designer', 'department_id': null},
  {'role_id': 10, 'role_name': 'photographer', 'department_id': 6},
  {'role_id': 14, 'role_name': 'videographer', 'department_id': 7},
  {'role_id': 18, 'role_name': 'reviewer', 'department_id': null},
];

Map<String, Object?> _peopleAnswers() => {
  '/departments': _departments,
  '/organizational-roles': _roles,
  '/internal/people': {
    'items': [
      for (final person in _people)
        {
          'user_id': person.$1,
          'name': person.$2,
          'department_id': person.$3,
          'job_title': person.$4,
          'organizational_role_id': person.$5,
          'is_active': true,
        },
    ],
  },
  '/internal/employees': {
    'items': [
      for (final person in _people)
        {
          'user_id': person.$1,
          'name': person.$2,
          'department_id': person.$3,
          'organizational_role_id': person.$5,
          'job_title': person.$4,
          'is_technical_administrator': person.$1 == 1 || person.$1 == 3,
          'is_active': true,
          'created_at': '2026-09-16T23:40:44.682532',
          'deactivated_at': null,
        },
    ],
  },
};

AppState _app() {
  final app = AppState();
  app.account = {'user_id': 1, 'name': 'HISHAM GHAZY', 'email': 'h@g-empire.net'};
  app.seed(userName: 'HISHAM GHAZY', online: true, locked: false);
  app.navRail = NavRail.fromJson([
    {
      'link_id': 'nav.hr.attendance',
      'group_code': 'hr',
      'group_order': 4,
      'order': 2,
      'route': '/attendance',
      'label_ar': 'بصمة الحضور',
      'label_en': 'Attendance',
      'icon': 'fingerprint',
      'group_icon': 'users',
    },
    {
      'link_id': 'nav.hr.leave',
      'group_code': 'hr',
      'group_order': 4,
      'order': 3,
      'route': '/leave',
      'label_ar': 'إجازة',
      'label_en': 'Leave',
      'icon': 'calendar',
      'group_icon': 'users',
    },
  ]);
  return app;
}

Future<void> _render(
  WidgetTester tester,
  Widget page,
  String golden, {
  Size size = const Size(1440, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _shell(Scaffold(backgroundColor: DesktopTokens.canvas, body: page)),
  );
  await tester.pumpAndSettle();
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$golden'),
  );
}

void main() {
  // These frames are the Arabic ones: the punch button the test taps is
  // 'تسجيل حضور'. English is the program's default now, so the test states the
  // language it draws instead of inheriting one.
  setUp(() {
    uiLanguage = () => true;
  });
  tearDown(() {
    uiLanguage = () => DisplayPrefs.instance.arabic;
  });

  setUpAll(() async {
    await _loadFont(
      'Roboto',
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
    );
    await _loadFont('Cairo', 'assets/fonts/cairo-variable.ttf');
    await _loadFont(
      'MaterialIcons',
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
  });

  testWidgets('attendance: the register, the month and the punch', (
    tester,
  ) async {
    final app = _app();
    addTearDown(app.dispose);
    final api = PageApi(
      app: app,
      transport: _LiveAnswers(_attendanceAnswers()),
    );
    await _render(tester, AttendanceScreen(app: app, api: api), 'hr_attendance.png');
  });

  testWidgets('attendance, whole page: every section the web has', (
    tester,
  ) async {
    final app = _app();
    addTearDown(app.dispose);
    final api = PageApi(
      app: app,
      transport: _LiveAnswers(_attendanceAnswers()),
    );
    await _render(
      tester,
      AttendanceScreen(app: app, api: api),
      'hr_attendance_full.png',
      size: const Size(1440, 2400),
    );
  });

  testWidgets('the punch asks first, and asks for the code when the office '
      'has one', (tester) async {
    final app = _app();
    addTearDown(app.dispose);
    final answers = _attendanceAnswers();
    (answers['/attendance/today']! as Map<String, Object?>)['office_code_required'] = true;
    final api = PageApi(app: app, transport: _LiveAnswers(answers));

    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _shell(Scaffold(
        backgroundColor: DesktopTokens.canvas,
        body: AttendanceScreen(app: app, api: api),
      )),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('تسجيل حضور'));
    await tester.pumpAndSettle();
    expect(find.text('تأكيد تسجيل حضورك دلوقتي؟'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('كود المكتب'),
      ),
      findsOneWidget,
    );
    expect(find.text('أيوه، أكد'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/hr_punch_confirm.png'),
    );
  });

  testWidgets('leave: no HR file yet, the state the owner is in', (
    tester,
  ) async {
    final app = _app();
    addTearDown(app.dispose);
    final api = PageApi(
      app: app,
      transport: _LiveAnswers({
        '/hr/leave': _leaveRows,
        '/hr/profiles/1': _missing,
        '/hr/comp-days/balance': {'earned': 0, 'used': 0, 'remaining': 0},
      }),
    );
    await _render(
      tester,
      LeavePage(app: app, api: api, now: () => DateTime(2026, 12, 19, 21, 5)),
      'hr_leave.png',
    );
  });

  testWidgets('leave: with a balance', (tester) async {
    final app = _app();
    addTearDown(app.dispose);
    final api = PageApi(
      app: app,
      transport: _LiveAnswers({
        '/hr/leave': _leaveRows,
        '/hr/profiles/1': {
          'user_id': 1,
          'leave_remaining': 12,
          'leave_allowance': 21,
          'leave_used': 9,
          'leave_year_start': '2026-01-01',
          'leave_year_end': '2026-12-31',
          'in_probation': false,
        },
        '/hr/comp-days/balance': {'earned': 3, 'used': 1, 'remaining': 3},
      }),
    );
    await _render(
      tester,
      LeavePage(app: app, api: api, now: () => DateTime(2026, 12, 19, 21, 5)),
      'hr_leave_balance.png',
    );
  });

  testWidgets('human resources: the five tiles', (tester) async {
    final api = PageApi(
      app: _app(),
      transport: _LiveAnswers(_peopleAnswers()),
    );
    await _render(
      tester,
      HrOverviewPage(api: api, onOpen: (_) {}),
      'hr_overview.png',
    );
  });

  testWidgets('people: the directory', (tester) async {
    final api = PageApi(
      app: _app(),
      transport: _LiveAnswers(_peopleAnswers()),
    );
    await _render(tester, EmployeesPage(api: api), 'hr_employees.png');
  });

  testWidgets('departments and roles', (tester) async {
    final api = PageApi(
      app: _app(),
      transport: _LiveAnswers(_peopleAnswers()),
    );
    await _render(tester, DepartmentsPage(api: api), 'hr_departments.png');
  });

  testWidgets('the employee card', (tester) async {
    final api = PageApi(
      app: _app(),
      transport: _LiveAnswers({
        '/internal/employee-card/me': {
          'user_id': 1,
          'name': 'HISHAM GHAZY',
          'job_title': 'CEO',
          'department_name': 'MANAGMENT TEAM',
          'role_name': 'Owner / Co-Founder',
          'is_active': true,
          'joined_at': '2026-09-16T23:40:44.682532',
          'visible_fields': [
            'profile',
            'salary',
            'payroll',
            'bonuses',
            'deductions',
            'advances',
          ],
          'salary': null,
          'payroll': <Object?>[],
          'bonuses': <Object?>[],
          'deductions': <Object?>[],
          'advances': <Object?>[],
        },
      }),
    );
    await _render(tester, MyCardPage(api: api), 'hr_my_card.png');
  });
}
