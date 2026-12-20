// الحسابات والأمان, أذونات الوصول and الصلاحيات المالية: the three pages that
// decide who can sign in and what they may do.
//
// Each test says what the page shows and what it writes when its control is
// used, with the bodies the server's own schema accepts.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/design/desktop_theme.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/control_panel/access_accounts_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/access_permissions_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/financial_permissions_page.dart';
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
  Future<ApiResult> put(
    String path, {
    Object? body,
    Map<String, String> query = const {},
  }) async {
    writes.add((method: 'PUT', path: path, body: body));
    return const ApiResult.ok({'ok': true});
  }
}

Widget _host(Widget child, {bool arabic = true}) => MaterialApp(
  locale: Locale(arabic ? 'ar' : 'en'),
  supportedLocales: const [Locale('ar'), Locale('en')],
  localizationsDelegates: const [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  theme: DesktopTheme.dark(arabic: arabic),
  home: Scaffold(body: child),
);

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
    {
      'user_id': 4,
      'name': 'حسن ابو النور',
      'organizational_role_id': 8,
      'department_id': 5,
      'job_title': 'Designer',
      'is_active': true,
      'is_technical_administrator': false,
      'created_at': '2026-09-25T16:40:58',
    },
  ],
};

const _departments = [
  {
    'department_id': 2,
    'department_name': 'MANAGMENT TEAM',
    'status': 'active',
    'roles': [],
    'parent_department_id': null,
    'head_user_id': 1,
  },
  {
    'department_id': 5,
    'department_name': 'DESIGN TEAM',
    'status': 'active',
    'roles': [],
    'parent_department_id': 2,
    'head_user_id': null,
  },
];

const _activity = [
  {
    'user_id': 1,
    'name': 'HISHAM GHAZY',
    'email': 'admin@example.local',
    'is_active': true,
    'last_login_at': '2026-12-20T00:35:14',
    'logins_total': 179,
    'logins_last_7_days': 36,
    'has_open_session': true,
  },
  {
    'user_id': 4,
    'name': 'حسن ابو النور',
    'email': 'hasan.abo.nor@g-empire.net',
    'is_active': true,
    'last_login_at': null,
    'logins_total': 0,
    'logins_last_7_days': 0,
    'has_open_session': false,
  },
];

const _account = {
  'user_id': 1,
  'has_credential': true,
  'email': 'admin@example.local',
  'credential_is_active': true,
  'credential_created_at': '2026-09-17T00:00:53',
  'username': null,
};

const _sessions = [
  {
    'session_id': 468,
    'user_id': 1,
    'created_at': '2026-12-20T00:35:14',
    'expires_at': '2026-12-21T00:35:14',
    'revoked_at': null,
    'is_current': true,
  },
  {
    'session_id': 467,
    'user_id': 1,
    'created_at': '2026-12-20T00:35:14',
    'expires_at': '2026-12-21T00:35:14',
    'revoked_at': null,
    'is_current': false,
  },
];

const _sectionAccess = {
  'user_id': 1,
  'explicit': [
    {'section_code': 'work.tasks', 'level': 'all'},
  ],
  'resolved': [
    {
      'section_code': 'work.overview',
      'module_code': 'work',
      'level': 'hidden',
      'source': 'explicit',
      'actions': [],
      'action_details': [],
      'denied_actions': [],
      'label_ar': 'نظرة عامة',
      'label_en': 'Overview',
      'module_label_ar': 'ورك ستيشن',
      'module_label_en': 'Work Station',
      'module_order': 1,
      'nav_order': 1,
      'icon': 'dashboard',
    },
    {
      'section_code': 'work.tasks',
      'module_code': 'work',
      'level': 'all',
      'source': 'explicit',
      'actions': ['create'],
      'action_details': [
        {
          'code': 'create',
          'kind': 'add',
          'label_en': 'Create tasks',
          'label_ar': 'إنشاء مهام',
          'description_en': 'Add a new task to a project.',
          'description_ar': 'إضافة مهمة جديدة داخل مشروع.',
        },
      ],
      'denied_actions': [],
      'label_ar': 'المهام',
      'label_en': 'Tasks',
      'module_label_ar': 'ورك ستيشن',
      'module_label_en': 'Work Station',
      'module_order': 1,
      'nav_order': 2,
      'icon': 'tasks',
    },
    {
      'section_code': 'finance.invoices',
      'module_code': 'finance',
      'level': 'hidden',
      'source': 'explicit',
      'actions': [],
      'action_details': [],
      'denied_actions': ['create'],
      'label_ar': 'الفواتير',
      'label_en': 'Invoices',
      'module_label_ar': 'المالية',
      'module_label_en': 'Finance',
      'module_order': 6,
      'nav_order': 1,
      'icon': 'invoices',
    },
  ],
  'denied_actions': [
    {'section_code': 'finance.invoices', 'action': 'create'},
  ],
};

const _grants = {
  'user_id': 1,
  'grants': [
    {
      'department_id': 5,
      'permission_codes': ['view', 'add'],
    },
  ],
};

const _cardFields = {
  'user_id': 1,
  'fields': [
    {'field_code': 'profile', 'is_visible': true},
    {'field_code': 'salary', 'is_visible': false},
  ],
};

const _financial = {
  'user_id': 1,
  'permission_codes': ['view_finance'],
};

Map<String, ApiResult> _answers() => {
  '/internal/employees': const ApiResult.ok(_employees),
  '/departments': const ApiResult.ok(_departments),
  '/internal-auth/login-activity': const ApiResult.ok(_activity),
  '/internal/employees/1/account': const ApiResult.ok(_account),
  '/internal/employees/1/sessions': const ApiResult.ok(_sessions),
  '/internal/people': const ApiResult.ok(_employees),
  '/internal/clients': const ApiResult.ok({
    'items': [
      {'client_id': 19, 'name': 'احمد متولى - محمد عز'},
    ],
  }),
  '/internal/projects': const ApiResult.ok([]),
  '/internal/users/1/section-access': const ApiResult.ok(_sectionAccess),
  '/internal/users/1/department-permissions': const ApiResult.ok(_grants),
  '/internal/users/1/card-fields': const ApiResult.ok(_cardFields),
  '/internal/users/1/financial-permissions': const ApiResult.ok(_financial),
};

void main() {
  testWidgets('الحسابات والأمان shows every sign-in line and the account panel', (
    tester,
  ) async {
    // The sign-in column carries the email and the whole sign-in line, so the
    // table is wider than the page: the window here is wide enough that the
    // row's own button is inside it, the way a maximised window is.
    tester.view.physicalSize = const Size(2600, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final api = _RecordingApi(_answers());
    await tester.pumpWidget(_host(AccessAccountsPage(api: api)));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('الحسابات والأمان'), findsOneWidget);
    expect(
      find.text(
        'حسابات الدخول وجلسات الدخول النشطة لكل موظف. الصلاحيات تُدار من صلاحيات الوصول.',
      ),
      findsOneWidget,
    );
    expect(find.text('الدخول والجلسات'), findsOneWidget);
    expect(find.text('الإجمالي 2'), findsOneWidget);
    expect(find.text('admin@example.local'), findsOneWidget);
    expect(
      find.textContaining('179 مرة دخول (آخر 7 أيام: 36)'),
      findsOneWidget,
    );
    expect(find.text('لم يدخل أبدًا'), findsOneWidget);
    expect(find.text('نعم'), findsOneWidget);

    // The panel behind the row.
    await tester.tap(find.text('الحساب والأمان').first);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('حساب الدخول'), findsOneWidget);
    expect(find.text('الجلسات النشطة'), findsOneWidget);
    expect(find.text('الجهاز ده'), findsOneWidget);
    expect(find.text('إنهاء الجلسة'), findsOneWidget);

    // A password reset posts the server's own field name.
    await tester.enterText(find.byType(TextField).last, 'a-new-password');
    await tester.pump();
    await tester.tap(find.text('إعادة تعيين كلمة المرور'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.writes.last.method, 'POST');
    expect(api.writes.last.path, '/internal/employees/1/account/reset-password');
    expect(api.writes.last.body, {'new_password': 'a-new-password'});

    // Ending a session is the row's own revoke.
    await tester.tap(find.text('إنهاء الجلسة'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.writes.last.method, 'POST');
    expect(api.writes.last.path, '/internal/employees/1/sessions/467/revoke');
  });

  testWidgets('أذونات الوصول picks an employee and saves the four answers', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final api = _RecordingApi(_answers());
    await tester.pumpWidget(_host(AccessPermissionsPage(api: api)));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('أذونات الوصول'), findsOneWidget);
    expect(find.text('صلاحيات الموظف'), findsOneWidget);
    expect(find.text('أذونات العميل'), findsOneWidget);
    expect(find.text('اختار موظف'), findsOneWidget);

    // The directory opens a department and picks the person inside it.
    await tester.tap(find.text('MANAGMENT TEAM'));
    await tester.pump();
    await tester.tap(find.text('HISHAM GHAZY'));
    await tester.pump(const Duration(milliseconds: 50));

    // The summary the web prints above the editor.
    expect(find.textContaining('ورك ستيشن: المهام'), findsOneWidget);
    expect(find.text('الصفحات ونطاق البيانات'), findsOneWidget);
    expect(find.text('ورك ستيشن'), findsWidgets);
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.text('0 / 1'), findsOneWidget);
    expect(find.text('ما يراه الموظف في كارته الخاص'), findsOneWidget);
    expect(find.text('بيانات الوظيفة (المسمى والدور)'), findsOneWidget);

    await tester.tap(find.text('حفظ'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.writes.length, 4);
    expect(
      api.writes.map((write) => write.path).toSet(),
      {
        '/internal/users/1/section-access',
        '/internal/users/1/department-permissions',
        '/internal/users/1/card-fields',
        '/internal/users/1/financial-permissions',
      },
    );
    final access = api.writes.firstWhere(
      (write) => write.path == '/internal/users/1/section-access',
    );
    final sections = (access.body as Map)['sections'] as List;
    expect(sections.length, 3);
    expect(sections.first, {
      'section_code': 'work.overview',
      'level': 'hidden',
      'actions': <String>[],
    });
    final cardFields = api.writes.firstWhere(
      (write) => write.path == '/internal/users/1/card-fields',
    );
    expect((cardFields.body as Map)['fields'], [
      {'field_code': 'profile', 'is_visible': true},
      {'field_code': 'salary', 'is_visible': false},
    ]);
    final money = api.writes.firstWhere(
      (write) => write.path == '/internal/users/1/financial-permissions',
    );
    expect((money.body as Map)['permission_codes'], ['view_finance']);
  });

  testWidgets('أذونات العميل lists clients and says when one has no projects', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final api = _RecordingApi(_answers());
    await tester.pumpWidget(_host(AccessPermissionsPage(api: api)));
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.text('أذونات العميل'));
    await tester.pump();
    expect(find.text('اختر عميلًا أعلاه'), findsOneWidget);
    await tester.tap(find.text('احمد متولى - محمد عز'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('لا توجد مشاريع'), findsWidgets);
    expect(find.text('لا يملك هذا العميل مشاريع بعد'), findsOneWidget);
  });

  testWidgets('الصلاحيات المالية loads one user and saves the granted codes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final api = _RecordingApi(_answers());
    await tester.pumpWidget(_host(FinancialPermissionsPage(api: api)));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('الصلاحيات المالية'), findsOneWidget);
    expect(find.text('الدفعة 12'), findsOneWidget);
    expect(find.text('عرض أو تعديل صلاحيات مستخدم'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '1');
    await tester.tap(find.text('تحميل الصلاحيات'));
    await tester.pump(const Duration(milliseconds: 50));

    // The fourteen codes, as the web prints them.
    for (final code in ['view_finance', 'create_invoice', 'export_financial_reports']) {
      expect(find.text(code), findsOneWidget);
    }

    // Grant one more and save.
    await tester.tap(find.text('create_invoice'));
    await tester.pump();
    await tester.tap(find.text('حفظ الصلاحيات الممنوحة'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.writes.last.method, 'PUT');
    expect(api.writes.last.path, '/internal/users/1/financial-permissions');
    expect((api.writes.last.body as Map)['permission_codes'], [
      'create_invoice',
      'view_finance',
    ]);
  });
}
