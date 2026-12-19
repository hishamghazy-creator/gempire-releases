// Renders the twenty cards this round added, for a human to look at.
//
// Not golden comparisons: each file is a real frame of the real widgets at a
// 1440-wide window. Written straight to /downloads so they can be looked at
// and forwarded; the suite still passes when /downloads is not writable.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/finance/financial_reports_page.dart';
import 'package:gempire_desktop/src/screens/finance/periods_page.dart';
import 'package:gempire_desktop/src/screens/finance/transaction_pages.dart';
import 'package:gempire_desktop/src/screens/performance/team_kpis_page.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'finance_widget_test_support.dart';

final frameKey = GlobalKey();

class FramesApi extends PageApi {
  FramesApi(this.responses) : super.fake(const ApiResult.notFound());
  final Map<String, ApiResult> responses;

  @override
  Future<ApiResult> get(
    String path, {
    Map<String, String> query = const {},
  }) async => responses[path] ?? const ApiResult.notFound();

  @override
  Future<ApiResult> post(
    String path, {
    Object? body,
    Map<String, String> query = const {},
  }) async => const ApiResult.ok({});
}

Future<void> writeFrame(WidgetTester tester, String name) async {
  final boundary = frameKey.currentContext!.findRenderObject()!
      as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    try {
      await Directory('/downloads').create(recursive: true);
      await File('/downloads/$name.png').writeAsBytes(
        bytes.buffer.asUint8List(),
      );
    } on FileSystemException {
      // A machine without the folder still proves the page draws.
    }
    image.dispose();
  });
}

const _metricRows = <Map<String, Object?>>[
  {'metric_id': 1, 'code': 'assigned', 'label': 'المسند', 'kind': 'computed', 'unit': null, 'enabled': true, 'sort_order': 10},
  {'metric_id': 2, 'code': 'approved', 'label': 'معتمد', 'kind': 'computed', 'unit': null, 'enabled': true, 'sort_order': 20},
  {'metric_id': 3, 'code': 'on_time', 'label': 'في الوقت المحدد', 'kind': 'computed', 'unit': null, 'enabled': true, 'sort_order': 30},
  {'metric_id': 4, 'code': 'late_open', 'label': 'متأخر ومفتوح', 'kind': 'computed', 'unit': null, 'enabled': true, 'sort_order': 40},
  {'metric_id': 5, 'code': 'revisions', 'label': 'المراجعات', 'kind': 'computed', 'unit': null, 'enabled': true, 'sort_order': 50},
  {'metric_id': 6, 'code': 'avg_score', 'label': 'متوسط الجودة', 'kind': 'computed', 'unit': null, 'enabled': true, 'sort_order': 60},
  {'metric_id': 7, 'code': 'on_time_pct', 'label': 'معدل الالتزام بالوقت', 'kind': 'computed', 'unit': '%', 'enabled': true, 'sort_order': 70},
  {'metric_id': 8, 'code': 'avg_delay_days', 'label': 'متوسط التأخير', 'kind': 'computed', 'unit': 'يوم', 'enabled': true, 'sort_order': 80},
  {'metric_id': 9, 'code': 'active', 'label': 'المهام النشطة', 'kind': 'computed', 'unit': null, 'enabled': false, 'sort_order': 90},
];

const _teamRows = [
  {
    'user_id': 1, 'name': 'HISHAM GHAZY', 'department_name': 'MANAGMENT TEAM',
    'assigned': 2, 'approved': 1, 'on_time': 1, 'late_open': 0, 'revisions': 0,
    'avg_score': null, 'active': 1, 'on_time_pct': 100.0, 'avg_delay_days': null,
    'metrics': <Object?>[],
  },
  {
    'user_id': 2, 'name': 'تقى', 'department_name': 'ACCOUNT MANAGMENT',
    'assigned': 9, 'approved': 9, 'on_time': 9, 'late_open': 0, 'revisions': 0,
    'avg_score': 4.5, 'active': 0, 'on_time_pct': 100.0, 'avg_delay_days': null,
    'metrics': <Object?>[],
  },
  {
    'user_id': 3, 'name': 'احمد عجاج', 'department_name': 'PHOTOGRAPHY',
    'assigned': 4, 'approved': 2, 'on_time': 2, 'late_open': 0, 'revisions': 1,
    'avg_score': null, 'active': 2, 'on_time_pct': 100.0, 'avg_delay_days': null,
    'metrics': <Object?>[],
  },
];

void main() {
  setUpAll(loadFinanceFixtureFont);

  testWidgets('frame: Team KPIs and its setup block', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 2500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = FramesApi({
      '/kpi/employees': const ApiResult.ok(_teamRows),
      '/kpi/metrics': const ApiResult.ok(_metricRows),
    });
    await tester.pumpWidget(
      financeTestApp(TeamKpisPage(api: api), frameKey),
    );
    await tester.pumpAndSettle();
    await writeFrame(tester, 'desktop-kpi-setup-ar');
  });

  testWidgets('frame: the five finance report cards', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 2900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = FramesApi({
      '/financial-reports/revenue': const ApiResult.ok({
        'total_issued': '184500.00',
        'total_collected': '121000.00',
        'invoice_count': 14,
      }),
      '/financial-reports/receivables': const ApiResult.ok({
        'total_outstanding': '63500.00',
        'items': [
          {
            'invoice_id': 7,
            'invoice_number': 'INV-1042',
            'client_id': 3,
            'project_id': 4,
            'due_date': '2026-12-05',
            'total': '42000.00',
            'outstanding_balance': '42000.00',
            'display_status': 'overdue',
          },
          {
            'invoice_id': 8,
            'invoice_number': 'INV-1048',
            'client_id': 5,
            'project_id': 6,
            'due_date': '2027-01-02',
            'total': '21500.00',
            'outstanding_balance': '21500.00',
            'display_status': 'partially_paid',
          },
        ],
      }),
      '/financial-reports/aging': const ApiResult.ok({
        'as_of': '2026-12-19',
        'buckets': [
          {'bucket': 'Current', 'outstanding_balance': '21500.00', 'invoice_count': 1},
          {'bucket': '1-30 Days', 'outstanding_balance': '42000.00', 'invoice_count': 1},
          {'bucket': '31-60 Days', 'outstanding_balance': '0.00', 'invoice_count': 0},
          {'bucket': '61-90 Days', 'outstanding_balance': '0.00', 'invoice_count': 0},
          {'bucket': '90+ Days', 'outstanding_balance': '0.00', 'invoice_count': 0},
        ],
      }),
      '/financial-reports/expenses': const ApiResult.ok({
        'items': [
          {'category': 'equipment', 'total_approved': '9800.00', 'total_pending': '1200.00'},
          {'category': 'travel', 'total_approved': '3450.50', 'total_pending': '0.00'},
          {'category': 'software', 'total_approved': '1200.00', 'total_pending': '400.00'},
        ],
      }),
    });
    await tester.pumpWidget(
      financeTestApp(FinancialReportsPage(api: api), frameKey),
    );
    await tester.pumpAndSettle();
    await writeFrame(tester, 'desktop-finance-reports-ar');
  });

  testWidgets('frame: payroll with its four cards', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 3300));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = FramesApi({
      '/payroll-periods': const ApiResult.ok([
        {
          'payroll_period_id': 4,
          'period_label': 'ديسمبر 2026',
          'period_start': '2026-12-01',
          'period_end': '2026-12-31',
          'status': 'draft',
        },
      ]),
      '/internal/employees': const ApiResult.ok({
        'items': [
          {'user_id': 7, 'name': 'HISHAM GHAZY'},
          {'user_id': 9, 'name': 'تقى'},
        ],
      }),
      '/bonuses': const ApiResult.ok([
        {
          'bonus_id': 1,
          'employee_user_id': 9,
          'amount': '300.25',
          'currency': 'EGP',
          'reason': 'إطلاق حملة',
          'status': 'approved',
        },
        {
          'bonus_id': 2,
          'employee_user_id': 7,
          'amount': '150.00',
          'currency': 'EGP',
          'reason': 'شغل إضافي',
          'status': 'pending',
        },
      ]),
      '/deductions': const ApiResult.ok([
        {
          'deduction_id': 1,
          'employee_user_id': 7,
          'amount': '50.75',
          'currency': 'EGP',
          'reason': 'تأخير',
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
      ]),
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
      ]),
    });
    await tester.pumpWidget(
      financeTestApp(PayrollPage(api: api, today: DateTime(2026, 12, 19)), frameKey),
    );
    await tester.pumpAndSettle();
    await writeFrame(tester, 'desktop-payroll-cards-ar');
  });

  testWidgets('frame: the payment form, live', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = FramesApi({
      '/payments': const ApiResult.ok({
        'items': [],
        'page': 1,
        'page_size': 50,
        'total': 0,
      }),
    });
    await tester.pumpWidget(
      financeTestApp(
        PaymentsPage(api: api, today: DateTime(2026, 12, 19)),
        frameKey,
      ),
    );
    await tester.pumpAndSettle();
    await writeFrame(tester, 'desktop-payment-form-ar');
  });

  testWidgets('frame: the expense form, live', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 1900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = FramesApi({
      '/expenses': const ApiResult.ok({
        'items': [],
        'page': 1,
        'page_size': 50,
        'total': 0,
      }),
    });
    await tester.pumpWidget(
      financeTestApp(
        ExpensesPage(api: api, today: DateTime(2026, 12, 19)),
        frameKey,
      ),
    );
    await tester.pumpAndSettle();
    await writeFrame(tester, 'desktop-expense-form-ar');
  });
}
