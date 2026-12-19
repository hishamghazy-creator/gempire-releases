// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/finance/financial_reports_page.dart';
import 'package:gempire_desktop/src/screens/finance/finance_widgets.dart';
import 'package:gempire_desktop/src/screens/finance/payroll_people.dart';
import 'package:gempire_desktop/src/screens/finance/report_cards.dart';
import 'package:gempire_desktop/src/screens/performance/kpi_setup.dart';
import 'package:gempire_desktop/src/screens/performance/team_kpis_page.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'finance_widget_test_support.dart';

class CardsApi extends PageApi {
  CardsApi(this.responses) : super.fake(const ApiResult.notFound());
  final Map<String, ApiResult> responses;
  final gets = <String>[];
  final posts = <(String, Object?)>[];
  final patches = <(String, Object?)>[];

  @override
  Future<ApiResult> get(
    String path, {
    Map<String, String> query = const {},
  }) async {
    gets.add(path);
    return responses[path] ?? const ApiResult.notFound();
  }

  @override
  Future<ApiResult> post(
    String path, {
    Object? body,
    Map<String, String> query = const {},
  }) async {
    posts.add((path, body));
    return const ApiResult.ok({});
  }

  @override
  Future<ApiResult> patch(
    String path, {
    Object? body,
    Map<String, String> query = const {},
  }) async {
    patches.add((path, body));
    return const ApiResult.ok({});
  }
}

const _nineMetrics = [
  {
    'metric_id': 1,
    'code': 'assigned',
    'label': 'المسند',
    'kind': 'computed',
    'computed_key': 'assigned',
    'unit': null,
    'higher_is_better': true,
    'enabled': true,
    'sort_order': 10,
  },
  {
    'metric_id': 2,
    'code': 'approved',
    'label': 'معتمد',
    'kind': 'computed',
    'computed_key': 'approved',
    'unit': null,
    'higher_is_better': true,
    'enabled': true,
    'sort_order': 20,
  },
  {
    'metric_id': 3,
    'code': 'on_time',
    'label': 'في الوقت المحدد',
    'kind': 'computed',
    'computed_key': 'on_time',
    'unit': null,
    'higher_is_better': true,
    'enabled': false,
    'sort_order': 30,
  },
];

const _team = [
  {
    'user_id': 1,
    'name': 'HISHAM GHAZY',
    'department_name': 'MANAGMENT TEAM',
    'assigned': 2,
    'approved': 1,
    'on_time': 1,
    'late_open': 0,
    'revisions': 0,
    'avg_score': null,
    'active': 1,
    'on_time_pct': 100.0,
    'avg_delay_days': null,
    'metrics': <Object?>[],
  },
];

void main() {
  testWidgets('the KPI setup block lists each KPI with its chip and state', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = CardsApi({
      '/kpi/employees': const ApiResult.ok(_team),
      '/kpi/metrics': const ApiResult.ok(_nineMetrics),
    });
    await tester.pumpWidget(
      financeTestApp(TeamKpisPage(api: api), GlobalKey()),
    );
    await tester.pumpAndSettle();

    expect(find.text('إعداد المؤشرات'), findsOneWidget);
    expect(
      find.text('ضيف مؤشر جديد في أي وقت. اخفي المؤشر بدل ما تمسحه.'),
      findsOneWidget,
    );
    for (final label in ['المسند', 'معتمد', 'في الوقت المحدد']) {
      expect(find.text(label), findsWidgets);
    }
    expect(find.text('بيتحسب تلقائي'), findsNWidgets(3));
    expect(find.text('ظاهر'), findsNWidgets(2));
    expect(find.text('مخفي'), findsOneWidget);
    expect(find.text('اخفي'), findsNWidgets(2));
    expect(find.text('اظهر'), findsOneWidget);
    expect(find.text('ضيف مؤشر'), findsOneWidget);
    expect(find.text('اسم المؤشر الجديد'), findsOneWidget);
    expect(find.text('الوحدة (اختياري)'), findsOneWidget);
  });

  testWidgets('hiding a KPI sends the PATCH the web sends', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = CardsApi({
      '/kpi/employees': const ApiResult.ok(_team),
      '/kpi/metrics': const ApiResult.ok(_nineMetrics),
    });
    await tester.pumpWidget(
      financeTestApp(TeamKpisPage(api: api), GlobalKey()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('اخفي').first);
    await tester.pumpAndSettle();
    expect(api.patches, hasLength(1));
    expect(api.patches.single.$1, '/kpi/metrics/1');
    expect(api.patches.single.$2, {'enabled': false});
    // The list is read again so the card shows the server's answer.
    expect(api.gets.where((path) => path == '/kpi/metrics').length, 2);
  });

  testWidgets('adding a KPI posts a manual metric with a legal code', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = CardsApi({
      '/kpi/employees': const ApiResult.ok(_team),
      '/kpi/metrics': const ApiResult.ok(_nineMetrics),
    });
    await tester.pumpWidget(
      financeTestApp(TeamKpisPage(api: api), GlobalKey()),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.ancestor(
          of: find.text('اسم المؤشر الجديد'),
          matching: find.byType(FinanceField),
        ),
        matching: find.byType(TextField),
      ),
      'On-time delivery',
    );
    await tester.tap(find.text('ضيف مؤشر'));
    await tester.pumpAndSettle();
    expect(api.posts, hasLength(1));
    expect(api.posts.single.$1, '/kpi/metrics');
    final body = api.posts.single.$2! as Map<String, Object?>;
    expect(body['label'], 'On-time delivery');
    expect(body['kind'], 'manual');
    expect(body['code'], 'on_time_delivery');
    expect(body['sort_order'], 31);
    expect(body.containsKey('unit'), isFalse);
  });

  testWidgets('an Arabic name gets a code the server accepts', (tester) async {
    expect(kpiCodeFor('مؤشر جديد', seed: 42), 'kpi_42');
    expect(kpiCodeFor('On-time delivery', seed: 42), 'on_time_delivery');
    expect(kpiCodeFor('x', seed: 42), 'kpi_42');
  });

  testWidgets('a refused team read draws no setup block', (tester) async {
    final api = CardsApi({
      '/kpi/employees': const ApiResult.failed(403),
      '/kpi/me': ApiResult.ok(_team[0]),
      '/kpi/metrics': const ApiResult.ok(_nineMetrics),
    });
    await tester.pumpWidget(
      financeTestApp(TeamKpisPage(api: api), GlobalKey()),
    );
    await tester.pumpAndSettle();
    expect(find.text('إعداد المؤشرات'), findsNothing);
    expect(find.text('ضيف مؤشر'), findsNothing);
  });

  testWidgets('the revenue card prints the three figures the web leads with', (
    tester,
  ) async {
    final api = CardsApi({
      '/financial-reports/revenue': const ApiResult.ok({
        'total_issued': '3000.25',
        'total_collected': '1000.00',
        'invoice_count': 7,
      }),
      '/financial-reports/receivables': const ApiResult.ok({
        'total_outstanding': '0.00',
        'items': [],
      }),
      '/financial-reports/aging': const ApiResult.ok({
        'buckets': [],
        'as_of': '2026-12-19',
      }),
      '/financial-reports/expenses': const ApiResult.ok({
        'items': [
          {'category': 'travel', 'total_approved': '120.50', 'total_pending': '80.00'},
        ],
      }),
    });
    await tester.binding.setSurfaceSize(const Size(1280, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      financeTestApp(FinancialReportsPage(api: api), GlobalKey()),
    );
    await tester.pumpAndSettle();

    // The card heading is the figure itself, as on the web.
    expect(find.text('3,000.25 ج.م'), findsWidgets);
    expect(find.text('تم الإصدار'), findsOneWidget);
    expect(find.text('3,000.25 ج.م'), findsNWidgets(2));
    expect(find.text('المُحصَّل'), findsOneWidget);
    expect(find.text('1,000.00 ج.م'), findsOneWidget);
    // «الفواتير» is also the aging table's column header, so the tile is
    // proved by its own figure.
    expect(find.text('الفواتير'), findsWidgets);
    expect(find.text('7'), findsOneWidget);
    // The expenses report is its own card, by category, approved and pending.
    expect(find.text('تقرير المصروفات'), findsOneWidget);
    expect(find.text('travel'), findsOneWidget);
    expect(find.text('120.50 ج.م'), findsOneWidget);
    expect(find.text('80.00 ج.م'), findsOneWidget);
    // And the project financials card asks for an id.
    expect(find.text('الشؤون المالية للمشروع'), findsOneWidget);
    expect(find.text('معرّف المشروع'), findsOneWidget);
  });

  testWidgets('project financials loads by id and prints the result', (
    tester,
  ) async {
    final api = CardsApi({
      '/financial-reports/project-financials/12': const ApiResult.ok({
        'project_id': 12,
        'revenue': '1000.00',
        'applicable_expenses': '250.50',
        'applicable_adjustments': '9.50',
        'project_financial_result': '740.00',
      }),
    });
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      financeTestApp(ProjectFinancialsCard(api: api), GlobalKey()),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '12');
    await tester.tap(find.text('تحميل'));
    await tester.pumpAndSettle();
    expect(
      api.gets,
      contains('/financial-reports/project-financials/12'),
    );
    expect(find.text('1,000.00 ج.م'), findsOneWidget);
    expect(find.text('250.50 ج.م'), findsOneWidget);
    expect(find.text('9.50 ج.م'), findsOneWidget);
    expect(find.text('740.00 ج.م'), findsOneWidget);
  });

  testWidgets('the pay lookup totals approved bonuses and advances', (
    tester,
  ) async {
    final api = CardsApi({
      '/payroll/employees/7/salary-structures': const ApiResult.ok([
        {
          'salary_structure_id': 2,
          'employee_user_id': 7,
          'base_salary': '10000.00',
          'allowances': '500.00',
          'recurring_additions': '0.00',
          'recurring_deductions': '0.00',
          'currency': 'EGP',
          'effective_date': '2026-11-01',
          'created_by_user_id': 1,
          'created_at': '2026-11-01T10:00:00',
        },
        {
          'salary_structure_id': 1,
          'employee_user_id': 7,
          'base_salary': '9000.00',
          'allowances': '0.00',
          'recurring_additions': '0.00',
          'recurring_deductions': '0.00',
          'currency': 'EGP',
          'effective_date': '2026-01-01',
          'created_by_user_id': 1,
          'created_at': '2026-01-01T10:00:00',
        },
      ]),
      '/bonuses': const ApiResult.ok([
        {
          'bonus_id': 1,
          'employee_user_id': 7,
          'amount': '300.25',
          'currency': 'EGP',
          'reason': 'Launch',
          'status': 'approved',
        },
        {
          'bonus_id': 2,
          'employee_user_id': 7,
          'amount': '999.00',
          'currency': 'EGP',
          'reason': 'Asked, not decided',
          'status': 'pending',
        },
      ]),
      '/deductions': const ApiResult.ok([
        {
          'deduction_id': 1,
          'employee_user_id': 7,
          'amount': '50.75',
          'currency': 'EGP',
          'reason': 'Late',
          'status': 'approved',
        },
      ]),
      '/employees/7/advances': const ApiResult.ok([
        {
          'advance_id': 1,
          'employee_user_id': 7,
          'amount': '500.00',
          'currency': 'EGP',
          'status': 'approved',
          'remaining_balance': '200.00',
        },
        {
          'advance_id': 2,
          'employee_user_id': 7,
          'amount': '400.00',
          'currency': 'EGP',
          'status': 'pending',
          'remaining_balance': '400.00',
        },
      ]),
    });
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      financeTestApp(EmployeePayCard(api: api), GlobalKey()),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '7');
    await tester.tap(find.text('تحميل'));
    await tester.pumpAndSettle();

    // The newest salary structure wins, and only approved money is counted.
    expect(find.text('10,000.00 EGP'), findsOneWidget);
    expect(find.text('300.25 EGP'), findsOneWidget);
    expect(find.text('50.75 EGP'), findsOneWidget);
    expect(find.text('200.00 EGP'), findsOneWidget);
    expect(find.text('999.00 EGP'), findsNothing);
    expect(find.text('9,000.00 EGP'), findsNothing);
  });

  testWidgets('bonuses list filters by status and prints the amount', (
    tester,
  ) async {
    final api = CardsApi({
      '/bonuses': const ApiResult.ok([
        {
          'bonus_id': 1,
          'employee_user_id': 7,
          'amount': '300.25',
          'currency': 'EGP',
          'reason': 'Launch',
          'status': 'approved',
        },
      ]),
    });
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      financeTestApp(PayAdjustmentCard(api: api, bonuses: true), GlobalKey()),
    );
    await tester.pumpAndSettle();
    expect(find.text('المكافآت'), findsOneWidget);
    expect(
      find.text('كل مكافأة اتطلبت، لمين، وهل اتعمدت.'),
      findsOneWidget,
    );
    expect(find.text('300.25 EGP'), findsOneWidget);
    expect(find.text('معتمد'), findsWidgets);
  });

  testWidgets('advances asks for the employee first', (tester) async {
    final api = CardsApi({
      '/internal/employees': const ApiResult.ok({
        'items': [
          {'user_id': 7, 'name': 'HISHAM GHAZY'},
        ],
      }),
      '/employees/7/advances': const ApiResult.ok([
        {
          'advance_id': 1,
          'employee_user_id': 7,
          'amount': '500.00',
          'currency': 'EGP',
          'status': 'approved',
          'remaining_balance': '200.00',
        },
      ]),
    });
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      financeTestApp(AdvancesCard(api: api), GlobalKey()),
    );
    await tester.pumpAndSettle();
    expect(find.text('اختار موظف'), findsOneWidget);
    await tester.tap(find.byType(OutlinedButton).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('HISHAM GHAZY'));
    await tester.pumpAndSettle();
    expect(api.gets, contains('/employees/7/advances'));
    expect(find.text('500.00 EGP'), findsOneWidget);
    expect(find.text('200.00 EGP'), findsOneWidget);
  });
}
