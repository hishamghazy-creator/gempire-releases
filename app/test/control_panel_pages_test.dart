// لوحة التحكم, خطوط الخدمة and المسميات الوظيفية: the words the web's own
// pages carry, the figures they print, and the bodies their controls send.
//
// Words and bodies, not pixels: each test says what the page shows and what it
// writes when its control is used. The fixtures are the live API's answers,
// copied field for field.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/design/desktop_theme.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/control_panel/control_panel_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/roles_page.dart';
import 'package:gempire_desktop/src/screens/control_panel/service_lines_page.dart';
import 'package:gempire_sync/gempire_sync.dart';

class _RecordingApi extends PageApi {
  _RecordingApi(this.answers) : super.fake(const ApiResult.ok(null));

  final Map<String, ApiResult> answers;
  final List<({String method, String path, Object? body})> writes = [];

  @override
  Future<ApiResult> get(
    String path, {
    Map<String, String> query = const {},
  }) async => answers[path] ?? const ApiResult.ok([]);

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

const _serviceLines = [
  {'service_line_id': 2, 'name': 'BRANDING', 'status': 'active'},
  {'service_line_id': 3, 'name': 'Media production', 'status': 'active'},
];

const _audit = {
  'items': [
    {
      'audit_event_id': 2878,
      'occurred_at': '2026-12-19T21:43:51',
      'actor_type': 'internal_user',
      'actor_user_id': 1,
      'action': 'backup_restore_validated',
      'related_entity_type': 'backup_restore_run',
      'related_entity_id': 4,
    },
    {
      'audit_event_id': 2877,
      'occurred_at': '2026-12-19T21:00:13',
      'actor_type': 'system',
      'actor_user_id': null,
      'action': 'backup_run_completed',
      'related_entity_type': 'backup_run',
      'related_entity_id': 88,
    },
  ],
};

Map<String, ApiResult> _answers() => {
  '/internal/employees': const ApiResult.ok(_employees),
  '/departments': const ApiResult.ok(_departments),
  '/organizational-roles': const ApiResult.ok(_roles),
  '/service-lines': const ApiResult.ok(_serviceLines),
  '/assignment-exceptions': const ApiResult.ok([]),
  '/audit-events': const ApiResult.ok(_audit),
  '/service-lines/2/department-mappings': const ApiResult.ok([
    {'department_id': 2},
  ]),
};

void main() {
  testWidgets('لوحة التحكم prints the four figures and every card', (tester) async {
    tester.view.physicalSize = const Size(1440, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final api = _RecordingApi(_answers());
    await tester.pumpWidget(
      _host(
        ControlPanelPage(api: api, onOpen: (_) {}, hasScreen: (_) => true),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    // The header, in the web's own words.
    expect(find.text('إدارة النظام'), findsOneWidget);
    expect(find.text('لوحة التحكم'), findsWidgets);
    // The four figures: two employees, one technical administrator, two
    // departments, no open assignment exceptions.
    expect(find.text('الموظفون'), findsOneWidget);
    expect(find.text('2'), findsNWidgets(2));
    expect(find.text('2 نشط، 0 غير نشط'), findsOneWidget);
    expect(find.text('المسؤولون التقنيون'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('الأقسام'), findsOneWidget);
    expect(find.text('فتح استثناءات التكليف'), findsOneWidget);
    expect(find.text('بانتظار إعادة الإسناد يدويًا'), findsOneWidget);

    // The twelve cards, each with the web's own title.
    for (final title in [
      '⚇ الموظفون والحسابات',
      '⚿ الوصول',
      '▦ الأقسام والأدوار',
      '◉ خطوط الخدمة',
      '⚖ المسميات الوظيفية',
      '⚠ استثناءات الإسناد',
      r'$ الصلاحيات المالية',
      '◎ إعدادات التواصل',
      '⟲ النسخ الاحتياطي والاستعادة',
      '◈ النظام والبيانات',
      '▥ سجل التدقيق',
      '⚙ أماني',
    ]) {
      expect(find.text(title), findsOneWidget, reason: '$title is missing');
    }
    // The figures under the cards that carry one.
    expect(find.text('الإجمالي 2 · نشط 2 · مسؤول تقني 1'), findsOneWidget);
    expect(find.text('2 قسم · 2 نشط'), findsOneWidget);
    expect(find.text('لا يوجد مفتوح'), findsOneWidget);
    expect(find.text('2 أحداث حديثة'), findsOneWidget);

    // The audit table: the actor the web prints and the entity it names.
    expect(find.text('Internal user #1'), findsOneWidget);
    expect(find.text('backup_restore_validated'), findsOneWidget);
    expect(find.text('backup_restore_run #4'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);
  });

  testWidgets('لوحة التحكم opens the pages it carries and leaves the rest unpressed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final opened = <String>[];
    final api = _RecordingApi(_answers());
    await tester.pumpWidget(
      _host(
        ControlPanelPage(
          api: api,
          onOpen: opened.add,
          // Only the service-line page is built here, the way the shell's own
          // set decides it.
          hasScreen: (route) => route == '/control-panel/service-lines',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.text('◉ خطوط الخدمة'));
    await tester.pump();
    expect(opened, ['/control-panel/service-lines']);

    await tester.tap(find.text('⚿ الوصول'));
    await tester.pump();
    expect(opened, ['/control-panel/service-lines'], reason: 'a card with no screen must not open');
  });

  testWidgets('لوحة التحكم speaks English when the window does', (tester) async {
    tester.view.physicalSize = const Size(1440, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final api = _RecordingApi(_answers());
    await tester.pumpWidget(
      _host(
        ControlPanelPage(api: api, onOpen: (_) {}, hasScreen: (_) => true),
        arabic: false,
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Control Panel'), findsOneWidget);
    expect(find.text('Employees'), findsOneWidget);
    expect(find.text('⚇ Employees and accounts'), findsOneWidget);
  });

  testWidgets('خطوط الخدمة lists the lines and writes with the server’s bodies', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final api = _RecordingApi(_answers());
    await tester.pumpWidget(_host(ServiceLinesPage(api: api)));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('خطوط الخدمة'), findsOneWidget);
    expect(find.text('إضافة خط خدمة'), findsOneWidget);
    expect(find.text('BRANDING'), findsOneWidget);
    expect(find.text('Media production'), findsOneWidget);
    expect(find.text('نشط'), findsNWidgets(2));

    // Create.
    await tester.enterText(find.byType(TextField).first, 'PHOTOGRAPHY');
    await tester.tap(find.text('إنشاء خط خدمة'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.writes.last.method, 'POST');
    expect(api.writes.last.path, '/service-lines');
    expect(api.writes.last.body, {'name': 'PHOTOGRAPHY'});

    // Deactivate: the status route, not a delete.
    await tester.tap(find.text('تعطيل').first);
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.writes.last.method, 'PATCH');
    expect(api.writes.last.path, '/service-lines/2/status');
    expect(api.writes.last.body, {'status': 'inactive'});

    // The department mappings the web keeps behind إدارة التخصيصات.
    await tester.tap(find.text('إدارة التخصيصات').first);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('الأقسام'), findsOneWidget);
    expect(find.text('MANAGMENT TEAM'), findsOneWidget);
    await tester.tap(find.text('Save mappings'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.writes.last.method, 'PUT');
    expect(api.writes.last.path, '/service-lines/2/department-mappings');
    expect(api.writes.last.body, [
      {'department_id': 2},
    ]);
  });

  testWidgets('المسميات الوظيفية lists, creates and deletes roles', (tester) async {
    tester.view.physicalSize = const Size(1440, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final api = _RecordingApi(_answers());
    await tester.pumpWidget(_host(RolesPage(api: api)));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('المسميات الوظيفية'), findsOneWidget);
    expect(find.text('إضافة دور تنظيمي'), findsOneWidget);
    expect(find.text('ينشئ وظيفة يمكن وضع شخص فيها.'), findsOneWidget);
    expect(find.text('Owner / Co-Founder'), findsOneWidget);
    expect(find.text('Designer'), findsOneWidget);
    // The web prints "Unassigned" for a role with no department, in Arabic too.
    expect(find.text('Unassigned'), findsOneWidget);
    expect(find.text('MANAGMENT TEAM'), findsWidgets);

    await tester.enterText(find.byType(TextField).first, 'Team Leader');
    await tester.tap(find.text('إنشاء دور'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.writes.last.method, 'POST');
    expect(api.writes.last.path, '/organizational-roles');
    expect(api.writes.last.body, {
      'role_name': 'Team Leader',
      'department_id': null,
      'decision_authority_summary': '',
    });

    await tester.tap(find.text('حذف').first);
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.writes.last.method, 'DELETE');
    expect(api.writes.last.path, '/organizational-roles/1');
  });
}
