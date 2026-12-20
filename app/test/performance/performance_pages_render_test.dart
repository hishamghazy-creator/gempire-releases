// Renders the performance area of the desktop program for a human to look at.
//
// These are not golden comparisons: each capture is a real frame of the real
// widgets, at the 1440x900 window the office PC uses, with the owner rail and
// the shell around them. Set the environment variable named in each test to a
// file path to have the frame written there; with no variable the test only
// proves the page builds and draws.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/performance/kpi_performance_page.dart';
import 'package:gempire_desktop/src/screens/performance/performance_overview_page.dart';
import 'package:gempire_desktop/src/screens/performance/reports_page.dart';
import 'package:gempire_desktop/src/screens/performance/sla_page.dart';
import 'package:gempire_desktop/src/screens/performance/team_kpis_page.dart';
import 'package:gempire_desktop/src/secure_store.dart';
import 'package:gempire_desktop/src/settings/display_prefs.dart';
import 'package:gempire_desktop/src/shell/desktop_workspace.dart';
import 'package:gempire_desktop/src/shell/workspace_chrome.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../finance/finance_widget_test_support.dart';
import '../nav_manifest_test.dart' show payload;

const frameKey = ValueKey('performance-frame');

class _PathApi extends PageApi {
  _PathApi(this.byPath) : super.fake(const ApiResult.notFound());
  final Map<String, ApiResult> byPath;
  final seen = <String>[];

  @override
  Future<ApiResult> get(
    String path, {
    Map<String, String> query = const {},
  }) async {
    seen.add(path);
    return byPath[path] ?? const ApiResult.notFound();
  }
}

/// The program as the person sees it: owner rail, header, and the page body.
Widget shellApp(AppState app, String route) => RepaintBoundary(
  key: frameKey,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: workspaceTheme(true),
    home: Scaffold(
      body: AnimatedBuilder(
        animation: app,
        builder: (_, _) => DesktopWorkspace(app: app, initialRoute: route, prefs: _arabicPrefs),
      ),
    ),
  ),
);

/// A single page body, for the left-to-right (English) proof.
Widget bodyApp(Widget body, {required bool arabic}) => RepaintBoundary(
  key: frameKey,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: Locale(arabic ? 'ar' : 'en'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: workspaceTheme(arabic),
    home: Scaffold(body: body),
  ),
);

Future<void> capture(WidgetTester tester, String env) async {
  final path = Platform.environment[env];
  if (path == null) return;
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(frameKey),
    );
    final image = await boundary.toImage();
    final encoded = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    image.dispose();
    File(path).writeAsBytesSync(encoded.buffer.asUint8List());
  });
}

AppState ownerApp(PageApi api) => AppState()
  ..seed(
    userName: 'Hisham',
    online: true,
    lastSync: DateTime(2026, 12, 19, 20, 55),
  )
  ..navRail = NavRail.tryFromCurrentJson(payload('owner'))!
  ..pageApi = api;

ApiResult _page(List<Map<String, Object?>> items) => ApiResult.ok({
  'items': items,
  'page': 1,
  'page_size': 100,
  'total': items.length,
});

final _kpis = _page([
  {
    'kpi_id': 1,
    'kpi_name': 'On-time delivery',
    'category': 'Delivery',
    'applicable_role_id': null,
    'definition_text': 'Approved on or before the due date.',
  },
  {
    'kpi_id': 2,
    'kpi_name': 'Quality score',
    'category': 'Quality',
    'applicable_role_id': 3,
    'definition_text':
        'Average score of the reviews on approved work (1 to 5).',
  },
  {
    'kpi_id': 3,
    'kpi_name': 'Revision count',
    'category': 'Quality',
    'applicable_role_id': null,
    'definition_text': 'How many times the work came back for changes.',
  },
  {
    'kpi_id': 4,
    'kpi_name': 'Client response time',
    'category': 'Clients',
    'applicable_role_id': 2,
    'definition_text':
        'Days the client takes to answer a request for approval.',
  },
  {
    'kpi_id': 5,
    'kpi_name': 'Blocked work',
    'category': 'Delivery',
    'applicable_role_id': null,
    'definition_text': 'Open tasks whose due date has passed.',
  },
  {
    'kpi_id': 6,
    'kpi_name': 'Attendance discipline',
    'category': 'People',
    'applicable_role_id': 4,
    'definition_text': 'Late arrivals recorded against the office hours.',
  },
]);

final _reports = _page([
  {
    'report_id': 41,
    'report_type': 'monthly_operations',
    'period_start': '2026-11-01',
    'period_end': '2026-11-30',
    'recipient_user_id': null,
    'recipient_client_id': null,
    'generated_at': '2026-12-01T06:12:00',
  },
  {
    'report_id': 42,
    'report_type': 'client_performance',
    'period_start': '2026-11-01',
    'period_end': '2026-11-30',
    'recipient_user_id': null,
    'recipient_client_id': 7,
    'generated_at': '2026-12-01T06:14:00',
  },
  {
    'report_id': 43,
    'report_type': 'payroll_summary',
    'period_start': '2026-11-01',
    'period_end': '2026-11-30',
    'recipient_user_id': 12,
    'recipient_client_id': null,
    'generated_at': '2026-12-02T09:31:00',
  },
  {
    'report_id': 44,
    'report_type': 'sla_compliance',
    'period_start': '2026-12-01',
    'period_end': '2026-12-15',
    'recipient_user_id': null,
    'recipient_client_id': null,
    'generated_at': '2026-12-16T07:05:00',
  },
  {
    'report_id': 45,
    'report_type': 'revenue',
    'period_start': '2026-12-01',
    'period_end': '2026-12-18',
    'recipient_user_id': null,
    'recipient_client_id': 3,
    'generated_at': '2026-12-19T08:40:00',
  },
]);

final _sla = _page([
  {
    'sla_definition_id': 1,
    'dimension_name': 'First response',
    'target_value': 4,
    'target_unit': 'hours',
    'is_configured': true,
    'client_tier_id': null,
    'service_type': null,
    'version': 3,
  },
  {
    'sla_definition_id': 2,
    'dimension_name': 'Content draft',
    'target_value': 48,
    'target_unit': 'hours',
    'is_configured': true,
    'client_tier_id': 2,
    'service_type': 'social_media',
    'version': 5,
  },
  {
    'sla_definition_id': 3,
    'dimension_name': 'Design round',
    'target_value': 24,
    'target_unit': 'hours',
    'is_configured': true,
    'client_tier_id': 2,
    'service_type': 'design',
    'version': 2,
  },
  {
    'sla_definition_id': 4,
    'dimension_name': 'Management review',
    'target_value': 8,
    'target_unit': 'hours',
    'is_configured': true,
    'client_tier_id': null,
    'service_type': null,
    'version': 1,
  },
  {
    'sla_definition_id': 5,
    'dimension_name': 'Publishing',
    'target_value': null,
    'target_unit': null,
    'is_configured': false,
    'client_tier_id': 3,
    'service_type': 'video',
    'version': 1,
  },
  {
    'sla_definition_id': 6,
    'dimension_name': 'Client approval',
    'target_value': null,
    'target_unit': null,
    'is_configured': false,
    'client_tier_id': null,
    'service_type': null,
    'version': 1,
  },
]);

Map<String, Object?> _kpiRow(
  int id,
  String name,
  String? department, {
  int assigned = 0,
  int approved = 0,
  int onTime = 0,
  int lateOpen = 0,
  int revisions = 0,
  double? score,
  int active = 0,
  double? onTimePct,
  double? delay,
}) => {
  'user_id': id,
  'name': name,
  'department_name': department,
  'assigned': assigned,
  'approved': approved,
  'on_time': onTime,
  'late_open': lateOpen,
  'revisions': revisions,
  'avg_score': score,
  'active': active,
  'on_time_pct': onTimePct,
  'avg_delay_days': delay,
  'metrics': const <Object?>[],
};

final _team = ApiResult.ok([
  _kpiRow(
    3,
    'Toqa Adel',
    'الحسابات',
    assigned: 24,
    approved: 21,
    onTime: 19,
    lateOpen: 2,
    revisions: 5,
    score: 4.4,
    active: 6,
    onTimePct: 90.5,
    delay: 1.4,
  ),
  _kpiRow(
    4,
    'Salma Ibrahim',
    'الحسابات',
    assigned: 19,
    approved: 15,
    onTime: 11,
    lateOpen: 4,
    revisions: 9,
    score: 3.8,
    active: 8,
    onTimePct: 73.3,
    delay: 3.2,
  ),
  _kpiRow(
    5,
    'Ahmed Agag',
    'الإنتاج الإعلامي',
    assigned: 31,
    approved: 29,
    onTime: 27,
    lateOpen: 1,
    revisions: 3,
    score: 4.7,
    active: 4,
    onTimePct: 93.1,
    delay: 0.8,
  ),
  _kpiRow(
    6,
    'Basant Hassan',
    'التصميم',
    assigned: 22,
    approved: 18,
    onTime: 15,
    lateOpen: 3,
    revisions: 7,
    score: 4.1,
    active: 5,
    onTimePct: 83.3,
    delay: 2.0,
  ),
  _kpiRow(
    7,
    'Ahmed Wael',
    'الإنتاج الإعلامي',
    assigned: 14,
    approved: 12,
    onTime: 12,
    lateOpen: 0,
    revisions: 1,
    score: 4.9,
    active: 2,
    onTimePct: 100,
    delay: null,
  ),
  _kpiRow(
    8,
    'Mostapha Ghazy',
    'MANAGMENT TEAM',
    assigned: 9,
    approved: 8,
    onTime: 6,
    lateOpen: 1,
    revisions: 2,
    score: 4.2,
    active: 3,
    onTimePct: 75,
    delay: 2.5,
  ),
  _kpiRow(
    9,
    'Alaa Mahmoud',
    'MANAGMENT TEAM',
    assigned: 12,
    approved: 11,
    onTime: 10,
    lateOpen: 0,
    revisions: 0,
    score: 4.6,
    active: 1,
    onTimePct: 90.9,
    delay: 1.0,
  ),
  _kpiRow(
    10,
    'Hisham Ghazy',
    'MANAGMENT TEAM',
    assigned: 6,
    approved: 6,
    onTime: 6,
    lateOpen: 0,
    revisions: 0,
    score: null,
    active: 0,
    onTimePct: 100,
    delay: null,
  ),
]);

final _mine = ApiResult.ok(
  _kpiRow(
    4,
    'Salma Ibrahim',
    'الحسابات',
    assigned: 19,
    approved: 15,
    onTime: 11,
    lateOpen: 4,
    revisions: 9,
    score: 3.8,
    active: 8,
    onTimePct: 73.3,
    delay: 3.2,
  ),
);

late final DisplayPrefs _arabicPrefs;

void main() {
  setUpAll(() async {
    final store = _GoldenStore()..map['settings.display.arabic'] = '1';
    _arabicPrefs = DisplayPrefs(store: store);
    await _arabicPrefs.load();
  });
  setUpAll(() async {
    await loadFinanceFixtureFont();
    final sdk = Platform.environment['FLUTTER_ROOT'];
    if (sdk == null) return;
    final latin = File(
      '$sdk/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
    );
    if (latin.existsSync()) {
      await (FontLoader('Segoe UI')..addFont(
            Future.value(ByteData.sublistView(latin.readAsBytesSync())),
          ))
          .load();
    }
    final material = File(
      '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (material.existsSync()) {
      await (FontLoader('MaterialIcons')..addFont(
            Future.value(ByteData.sublistView(material.readAsBytesSync())),
          ))
          .load();
    }
  });

  Future<void> pumpShell(WidgetTester tester, String route, PageApi api) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final app = ownerApp(api);
    addTearDown(app.dispose);
    await tester.pumpWidget(shellApp(app, route));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    // Open the Performance group so the frame shows every item in it.
    final group = find.text('الأداء');
    if (group.evaluate().isNotEmpty) {
      await tester.tap(group.first);
      await tester.pumpAndSettle();
    }
  }

  testWidgets('the Performance hub, Arabic shell', (tester) async {
    final api = _PathApi({
      '/kpis': ApiResult.ok({
        'items': const <Object?>[],
        'page': 1,
        'page_size': 1,
        'total': 6,
      }),
      '/reports': ApiResult.ok({
        'items': const <Object?>[],
        'page': 1,
        'page_size': 1,
        'total': 5,
      }),
      '/sla-definitions': ApiResult.ok({
        'items': const <Object?>[],
        'page': 1,
        'page_size': 1,
        'total': 6,
      }),
    });
    await pumpShell(tester, '/performance/overview', api);
    expect(find.byType(PerformanceOverviewPage), findsOneWidget);
    // The web prints these footers in English on its Arabic page.
    expect(find.text('6 KPIs defined'), findsOneWidget);
    await capture(tester, 'PERF_0_HUB_AR');
  });

  testWidgets('KPI & Performance, Arabic shell, nothing measurable yet', (
    tester,
  ) async {
    // The live web page is in this state today: no completed work, so it says
    // so instead of drawing a table of zeros.
    final api = _PathApi({
      '/kpi/employees': ApiResult.ok([
        _kpiRow(3, 'Toqa Adel', 'الحسابات', assigned: 3, active: 3),
        _kpiRow(5, 'Ahmed Agag', 'الإنتاج الإعلامي', assigned: 2, active: 2),
      ]),
    });
    await pumpShell(tester, '/performance', api);
    expect(find.byType(KpiPerformancePage), findsOneWidget);
    expect(find.text('لا يوجد شيء قابل للقياس بعد'), findsOneWidget);
    expect(find.text('لا يوجد عمل مكتمل بعد'), findsOneWidget);
    await capture(tester, 'PERF_1_KPI_EMPTY_AR');
  });

  testWidgets('KPI & Performance, Arabic shell, with completed work', (
    tester,
  ) async {
    final api = _PathApi({'/kpi/employees': _team});
    await pumpShell(tester, '/performance', api);
    expect(find.byType(KpiPerformancePage), findsOneWidget);
    expect(find.text('مكتملة، قابلة للقياس'), findsOneWidget);
    expect(find.text('حسب الموظف'), findsOneWidget);
    expect(find.text('Toqa Adel'), findsOneWidget);
    await capture(tester, 'PERF_1_KPI_AR');
  });

  testWidgets('KPI & Performance, English body', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final api = _PathApi({'/kpi/employees': _team});
    await tester.pumpWidget(
      bodyApp(KpiPerformancePage(api: api), arabic: false),
    );
    await tester.pumpAndSettle();
    expect(find.text('KPI & Performance'), findsWidgets);
    expect(find.text('By employee'), findsOneWidget);
    await capture(tester, 'PERF_1_KPI_EN');
  });

  testWidgets('Reports, Arabic shell, both sections', (tester) async {
    final api = _PathApi({'/reports': _reports, '/kpis': _kpis});
    await pumpShell(tester, '/reports', api);
    expect(find.byType(ReportsPage), findsOneWidget);
    expect(find.text('العمليات الشهرية'), findsOneWidget);
    expect(find.text('تعريفات مؤشرات الأداء'), findsOneWidget);
    expect(find.text('On-time delivery'), findsOneWidget);
    await capture(tester, 'PERF_2_REPORTS_AR');
  });

  testWidgets('Reports filter reads the label the user sees', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final api = _PathApi({'/reports': _reports, '/kpis': _kpis});
    await tester.pumpWidget(bodyApp(ReportsPage(api: api), arabic: true));
    await tester.pumpAndSettle();
    expect(find.text('ملخص الرواتب'), findsOneWidget);
    expect(find.text('الإيرادات'), findsOneWidget);

    // What the user types is the label, not the identifier behind it.
    await tester.enterText(find.byType(TextField).first, 'ملخص');
    await tester.pumpAndSettle();
    expect(find.text('ملخص الرواتب'), findsOneWidget);
    expect(find.text('العمليات الشهرية'), findsNothing);
    expect(find.text('الإيرادات'), findsNothing);

    // The identifier still works, and an unknown type can never filter itself
    // out of its own table.
    await tester.enterText(find.byType(TextField).first, 'client_perf');
    await tester.pumpAndSettle();
    expect(find.text('أداء العميل'), findsOneWidget);
    expect(find.text('ملخص الرواتب'), findsNothing);
  });

  testWidgets('Reports, empty state, both sections', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final api = _PathApi({
      '/reports': _page(const []),
      '/kpis': _page(const []),
    });
    await tester.pumpWidget(bodyApp(ReportsPage(api: api), arabic: true));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'لم يتم إنشاء أي تقارير بعد، أو لا يوجد منها ما هو مرئي لدورك.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('لم تُهيَّأ تعريفات مؤشرات أداء رئيسية بعد'),
      findsOneWidget,
    );
    await capture(tester, 'PERF_2_REPORTS_EMPTY_AR');
  });

  testWidgets('SLA definitions, Arabic shell', (tester) async {
    final api = _PathApi({'/sla-definitions': _sla});
    await pumpShell(tester, '/sla', api);
    expect(find.byType(SlaPage), findsOneWidget);
    expect(find.text('Content draft'), findsOneWidget);
    // The web's chip counts the configured dimensions: "4 أبعاد".
    expect(find.text('4 أبعاد'), findsOneWidget);
    await capture(tester, 'PERF_3_SLA_AR');
  });

  testWidgets('SLA definitions, empty state, Arabic shell', (tester) async {
    // The live web page today: no dimensions configured. Its three lines come
    // from the web's own Arabic table, which is colloquial there.
    final api = _PathApi({'/sla-definitions': _page(const [])});
    await tester.pumpWidget(bodyApp(SlaPage(api: api), arabic: true));
    await tester.pumpAndSettle();
    // The web's empty box has no eyebrow above the title.
    expect(find.text('لسه مفيش'), findsNothing);
    expect(
      find.text('مفيش أهداف متعرّفة لاتفاقية مستوى الخدمة (SLA)'),
      findsOneWidget,
    );
    expect(
      find.text('لا يتم عرض أو افتراض أي هدف رقمي لاتفاقية مستوى الخدمة SLA.'),
      findsOneWidget,
    );
    await capture(tester, 'PERF_3_SLA_EMPTY_AR');
  });

  testWidgets('Team KPIs, Arabic shell, managers see everyone', (tester) async {
    final api = _PathApi({'/kpi/employees': _team});
    await pumpShell(tester, '/kpi', api);
    expect(find.byType(TeamKpisPage), findsOneWidget);
    expect(find.text('Toqa Adel'), findsOneWidget);
    expect(find.text('90.5 %'), findsOneWidget);
    expect(find.text('متأخر ومفتوح'), findsOneWidget);
    await capture(tester, 'PERF_4_TEAMKPI_AR');
  });

  testWidgets('Team KPIs falls back to the person\'s own row', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final api = _PathApi({
      '/kpi/employees': const ApiResult.failed(403),
      '/kpi/me': _mine,
    });
    await tester.pumpWidget(bodyApp(TeamKpisPage(api: api), arabic: true));
    await tester.pumpAndSettle();
    expect(api.seen, contains('/kpi/me'));
    expect(find.text('Salma Ibrahim'), findsOneWidget);
    expect(find.text('Toqa Adel'), findsNothing);
    await capture(tester, 'PERF_4_TEAMKPI_MINE_AR');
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
