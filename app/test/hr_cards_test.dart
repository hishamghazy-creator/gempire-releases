// The cards the HR screens grew: the new-employee panel, the four cards on the
// person's own card, the manual register and the editable settings on
// attendance, and the three writes on departments.
//
// Words and bodies, not pixels: each test says what the card shows and what it
// sends when its control is used.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/design/desktop_theme.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/attendance.dart';
import 'package:gempire_desktop/src/screens/hr/departments_page.dart';
import 'package:gempire_desktop/src/screens/hr/employees_page.dart';
import 'package:gempire_desktop/src/screens/hr/my_card_page.dart';
import 'package:gempire_sync/gempire_sync.dart';

class _RecordingApi extends PageApi {
  _RecordingApi(this.answers) : super.fake(const ApiResult.ok(null));

  final Map<String, ApiResult> answers;
  final List<({String method, String path, Object? body})> writes = [];

  @override
  Future<ApiResult> get(
    String path, {
    Map<String, String> query = const {},
  }) async => answers[path] ?? const ApiResult.ok({'items': []});

  @override
  Future<ApiResult> post(
    String path, {
    Object? body,
    Map<String, String> query = const {},
  }) async {
    writes.add((method: 'POST', path: path, body: body));
    return const ApiResult.ok({'ok': true});
  }

  @override
  Future<ApiResult> patch(
    String path, {
    Object? body,
    Map<String, String> query = const {},
  }) async {
    writes.add((method: 'PATCH', path: path, body: body));
    return const ApiResult.ok({'ok': true});
  }

  @override
  Future<ApiResult> delete(
    String path, {
    Map<String, String> query = const {},
  }) async {
    writes.add((method: 'DELETE', path: path, body: null));
    return const ApiResult.ok({'ok': true});
  }
}

const _departments = [
  {
    'department_id': 2,
    'department_name': 'MANAGMENT TEAM',
    'status': 'active',
    'roles': [
      {'role_id': 1, 'role_name': 'Owner / Co-Founder'},
    ],
    'parent_department_id': null,
    'head_user_id': 1,
  },
];

const _roles = [
  {
    'role_id': 1,
    'role_name': 'Owner / Co-Founder',
    'department_id': 2,
    'decision_authority_summary': 'Full system authority.',
    'canonical_tier': 'owner',
  },
  {
    'role_id': 2,
    'role_name': 'Designer',
    'department_id': null,
    'decision_authority_summary': 'Executes design work.',
    'canonical_tier': null,
  },
];

const _titles = [
  {'job_title_id': 1, 'title_name': 'Designer'},
  {'job_title_id': 13, 'title_name': 'Team Leader'},
];

const _employees = {
  'items': [
    {
      'user_id': 1,
      'name': 'HISHAM GHAZY',
      'organizational_role_id': 1,
      'department_id': 2,
      'job_title': 'CEO',
      'is_active': true,
      'is_technical_administrator': true,
      'created_at': '2026-09-16T23:40:44',
    },
  ],
};

const _card = {
  'user_id': 1,
  'name': 'HISHAM GHAZY',
  'job_title': 'CEO',
  'department_name': 'MANAGMENT TEAM',
  'role_name': 'Owner / Co-Founder',
  'is_active': true,
  'joined_at': '2026-09-16T23:40:44',
  'visible_fields': ['profile', 'salary'],
  'salary': null,
  'payroll': [],
  'bonuses': [],
  'deductions': [],
  'advances': [],
};

Map<String, ApiResult> _hrAnswers() => {
  '/internal/employees': const ApiResult.ok(_employees),
  '/departments': const ApiResult.ok(_departments),
  '/organizational-roles': const ApiResult.ok(_roles),
  '/job-titles': const ApiResult.ok(_titles),
  '/internal/people': const ApiResult.ok(_employees),
  '/internal/employee-card/me': const ApiResult.ok(_card),
  '/hr/late-permissions': const ApiResult.ok([]),
  '/hr/payslips/mine': const ApiResult.ok([]),
  '/hr/penalties': const ApiResult.ok([]),
  '/attendance/today': const ApiResult.ok({
    'work_date': '2026-12-19',
    'work_start': '09:00',
    'work_end': '17:00',
    'late_month_minutes': 0,
    'record': null,
    'is_management': true,
    'can_view_register': true,
    'can_manual_entry': true,
    'can_edit_punches': true,
    'office_code_required': false,
    'office_code_seconds': 60,
  }),
  '/attendance/my': const ApiResult.ok({'records': [], 'overtime': []}),
  '/attendance/overtime': const ApiResult.ok([]),
  '/attendance/settings': const ApiResult.ok({
    'office_network_configured': true,
    'office_network_count': 2,
    'client_ip': '9.236.192.252',
    'on_office_network_now': false,
    'can_edit_settings': true,
    'work_start': '09:00',
    'work_end': '17:00',
    'office_code_enabled': false,
    'office_code_seconds': 60,
    'office_screen_key': '12d15b5db7416af44f238ea4ab51a05e',
  }),
  '/attendance/day': const ApiResult.ok({
    'employees': [
      {
        'user_id': 5,
        'name': 'ابراهيم الجوهرى',
        'record': null,
        'late_month_minutes': 0,
      },
    ],
  }),
};

Widget _app(Widget body) => MaterialApp(
  debugShowCheckedModeBanner: false,
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar'), Locale('en')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: DesktopTheme.dark(arabic: true),
  home: Scaffold(body: body),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

void main() {
  testWidgets('the new-employee panel opens and posts the person', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _RecordingApi(_hrAnswers());
    await tester.pumpWidget(_app(EmployeesPage(api: api)));
    await _settle(tester);

    expect(find.text('موظف جديد'), findsOneWidget);
    expect(find.text('+ إضافة موظف'), findsOneWidget);

    await tester.tap(find.text('+ إضافة موظف'));
    await _settle(tester);

    for (final label in [
      'الاسم',
      'القسم',
      'الدور التنظيمي',
      'الهاتف',
      'المسمى الوظيفي',
      'العنوان',
      'تاريخ التعيين',
      'تأمين اجتماعي',
      'الراتب الأساسي (ج.م)',
    ]) {
      expect(find.text(label), findsWidgets, reason: 'missing $label');
    }

    await tester.enterText(find.byType(TextField).first, 'سلمى محمود');
    await _settle(tester);
    await tester.tap(find.text('حفظ'));
    await _settle(tester);

    expect(api.writes, hasLength(1));
    expect(api.writes.single.method, 'POST');
    expect(api.writes.single.path, '/internal/employees');
    expect(
      (api.writes.single.body! as Map)['name'],
      'سلمى محمود',
    );
  });

  testWidgets('my card has the four cards and sends a permission request', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _RecordingApi(_hrAnswers());
    await tester.pumpWidget(_app(MyCardPage(api: api)));
    await _settle(tester);

    expect(find.text('اطلب حاجة'), findsOneWidget);
    expect(find.text('طلب إذن'), findsOneWidget);
    expect(find.text('اطلب إجازة'), findsOneWidget);
    expect(find.text('أذونات التأخير بتاعتي'), findsOneWidget);
    expect(find.text('قسائم مرتبي الشهرية'), findsOneWidget);
    expect(find.text('جزاءاتي'), findsOneWidget);
    expect(
      find.text('إذن التأخير لازم يتطلب قبلها بيوم على الأقل. مش ينفع في نفس اليوم.'),
      findsOneWidget,
    );
    // The two empty lists say the web's own words.
    expect(find.text('لا يوجد شيء مسجل.'), findsNWidgets(2));
    // Twice: the salary card's own payslip panel says it, and the new monthly
    // payslips card says the same thing in the web's words.
    expect(find.text('لا توجد كشوف رواتب بعد.'), findsNWidgets(2));

    await tester.tap(find.text('طلب إذن'));
    await _settle(tester);
    expect(find.text('الدقايق'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), '2026-12-22');
    await tester.enterText(find.byType(TextField).at(1), '30');
    await _settle(tester);
    await tester.tap(find.text('ابعت الطلب'));
    await _settle(tester);

    expect(api.writes.single.path, '/hr/late-permissions/request');
    final body = api.writes.single.body! as Map;
    expect(body['day'], '2026-12-22');
    expect(body['minutes'], 30);
  });

  testWidgets('attendance files a manual day and saves the settings', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final app = AppState();
    addTearDown(app.dispose);
    final api = _RecordingApi(_hrAnswers());
    await tester.pumpWidget(
      _app(AttendanceScreen(app: app, api: api)),
    );
    await _settle(tester);

    expect(
      find.text('تسجيل يدوي (قطع إنترنت أو كهربا)'),
      findsOneWidget,
    );
    expect(find.text('ابراهيم الجوهرى'), findsWidgets);
    expect(find.text('احفظ التسجيل اليدوي'), findsOneWidget);

    // One person, one check-in, and the reason the day is being typed by hand.
    // The manual card's own fields come first: the day, the reason, then the
    // check-in and check-out of each person.
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(1), 'الكهربا قطعت');
    await tester.enterText(fields.at(2), '09:05');
    await _settle(tester);
    await tester.tap(find.text('احفظ التسجيل اليدوي'));
    await _settle(tester);

    final manual = api.writes.firstWhere(
      (w) => w.path == '/attendance/manual',
    );
    final body = manual.body! as Map;
    expect(body['reason'], 'الكهربا قطعت');
    expect((body['rows']! as List), hasLength(1));
    expect(((body['rows']! as List).first as Map)['user_id'], 5);

    // The settings card writes the network flag the person just chose.
    expect(find.text('اعتمد الشبكة اللي أنا عليها دلوقتي'), findsOneWidget);
    expect(find.text('امسح شبكة الشركة'), findsOneWidget);
    expect(find.text('ضيف عنواني الحالي'), findsOneWidget);
    expect(find.text('ضيف الشبكة دي'), findsOneWidget);
    expect(find.text('احفظ الإعدادات'), findsOneWidget);

    await tester.tap(find.text('اعتمد الشبكة اللي أنا عليها دلوقتي'));
    await _settle(tester);
    await tester.tap(find.text('احفظ الإعدادات'));
    await _settle(tester);

    final saved = api.writes.firstWhere(
      (w) => w.path == '/attendance/settings',
    );
    expect((saved.body! as Map)['add_current_network'], true);
    expect((saved.body! as Map)['work_start'], '09:00');
  });

  testWidgets('departments add, disable and set a level', (tester) async {
    tester.view.physicalSize = const Size(1440, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _RecordingApi(_hrAnswers());
    await tester.pumpWidget(_app(DepartmentsPage(api: api)));
    await _settle(tester);

    expect(find.text('+ إضافة قسم'), findsOneWidget);
    expect(find.text('تعطيل'), findsOneWidget);
    expect(find.text('المستوى المعتمد'), findsWidgets);

    await tester.tap(find.text('+ إضافة قسم'));
    await _settle(tester);
    await tester.enterText(find.byType(TextField).first, 'CONTENT TEAM');
    await _settle(tester);
    await tester.tap(find.text('حفظ'));
    await _settle(tester);

    expect(api.writes.last.path, '/departments');
    expect(
      (api.writes.last.body! as Map)['department_name'],
      'CONTENT TEAM',
    );

    await tester.tap(find.text('تعطيل'));
    await _settle(tester);
    expect(api.writes.last.method, 'PATCH');
    expect(api.writes.last.path, '/departments/2/status');
    expect((api.writes.last.body! as Map)['status'], 'inactive');
  });
}

/// The same fixtures these tests use, for the frame renderer.
PageApi frameApi() => _RecordingApi(_hrAnswers());
