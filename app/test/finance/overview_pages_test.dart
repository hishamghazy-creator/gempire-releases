// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/finance/finance_overview_page.dart';
import 'package:gempire_desktop/src/screens/performance/performance_overview_page.dart';
import 'package:gempire_desktop/src/screens/performance/team_kpi_body.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'finance_widget_test_support.dart';

class _OverviewApi extends PageApi {
  _OverviewApi(this.byPath) : super.fake(const ApiResult.notFound());
  final Map<String, ApiResult> byPath;
  final seen = <String, Map<String, String>>{};

  @override
  Future<ApiResult> get(
    String path, {
    Map<String, String> query = const {},
  }) async {
    seen[path] = query;
    return byPath[path] ?? const ApiResult.notFound();
  }
}

const _zero = ApiResult.ok({
  'items': [],
  'page': 1,
  'page_size': 1,
  'total': 0,
});
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFinanceFixtureFont);

  testWidgets(
    'finance lists show envelope totals, period counts need a summary',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1040, 672));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final key = GlobalKey();
      final opened = <String>[];
      final api = _OverviewApi({
        '/invoices': _zero,
        '/payments': _zero,
        '/expenses': _zero,
      });
      await tester.pumpWidget(
        financeTestApp(FinanceOverviewPage(api: api, onOpen: opened.add), key),
      );
      await tester.pumpAndSettle();
      expect(find.text('0 فواتير'), findsOneWidget);
      expect(find.text('العدد غير متاح'), findsNWidgets(2));
      expect(find.text('0 فترات'), findsNothing);
      expect(
        api.seen.keys,
        containsAll([
          '/invoices',
          '/payments',
          '/expenses',
          '/financial-reports/hub-summary',
        ]),
      );
      expect(api.seen.keys, isNot(contains('/payroll-periods')));
      expect(api.seen['/invoices'], {'page_size': '1'});
      await captureFinanceFixture(tester, key, 'FINANCE_OVERVIEW_PREVIEW');
      await tester.tap(find.text('الفواتير'));
      expect(opened, ['/finance/invoices']);
    },
  );

  testWidgets(
    'owner period counts use the restored-copy response, not a fallback',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1040, 672));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final key = GlobalKey();
      final api = _OverviewApi({
        '/invoices': _zero,
        '/payments': _zero,
        '/expenses': _zero,
        '/financial-reports/hub-summary': const ApiResult.ok({
          'payroll_period_count': 0,
          'financial_period_count': 0,
        }),
      });
      await tester.pumpWidget(
        financeTestApp(
          Stack(
            children: [
              Positioned.fill(
                child: FinanceOverviewPage(api: api, onOpen: (_) {}),
              ),
              const Positioned(
                left: 38,
                right: 38,
                bottom: 16,
                child: Text(
                  'Desktop replay · 17 Dec 2026 restored database · Both period tables were empty at this snapshot',
                  textDirection: TextDirection.ltr,
                ),
              ),
            ],
          ),
          key,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('0 فترات'), findsNWidgets(2));
      expect(find.text('العدد غير متاح'), findsNothing);
      await captureFinanceFixture(
        tester,
        key,
        'FINANCE_OVERVIEW_RESTORED_PREVIEW',
      );
    },
  );

  testWidgets(
    'null payroll scope is unavailable; summary 403 suppresses the finance body',
    (tester) async {
      final key = GlobalKey();
      _OverviewApi response(ApiResult summary) => _OverviewApi({
        '/invoices': _zero,
        '/payments': _zero,
        '/expenses': _zero,
        '/financial-reports/hub-summary': summary,
      });
      await tester.pumpWidget(
        financeTestApp(
          FinanceOverviewPage(
            api: response(
              const ApiResult.ok({
                'payroll_period_count': null,
                'financial_period_count': 31,
              }),
            ),
            onOpen: (_) {},
          ),
          key,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('31 فترات'), findsOneWidget);
      expect(find.text('العدد غير متاح'), findsOneWidget);
      expect(find.text('0 فترات'), findsNothing);
      await tester.pumpWidget(
        financeTestApp(
          FinanceOverviewPage(
            api: response(const ApiResult.failed(403)),
            onOpen: (_) {},
          ),
          key,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('المالية'), findsNothing);
      expect(find.text('31 فترات'), findsNothing);
      expect(find.byType(FinanceOverviewPage), findsOneWidget);
    },
  );

  testWidgets(
    'performance hub uses supplied counts and the three verified hrefs',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1040, 672));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final key = GlobalKey();
      final opened = <String>[];
      final api = _OverviewApi({
        '/kpis': _zero,
        '/reports': _zero,
        '/sla-definitions': _zero,
      });
      await tester.pumpWidget(
        financeTestApp(
          PerformanceOverviewPage(api: api, onOpen: opened.add),
          key,
        ),
      );
      await tester.pumpAndSettle();
      // The web prints these three footers in English on its Arabic page, so
      // the desktop does too (my-day 6dc1774). This file was missed when the
      // copy changed because it lives under test/finance/, not test/performance/.
      expect(find.text('0 KPIs defined'), findsOneWidget);
      expect(find.text('0 reports'), findsOneWidget);
      expect(find.text('0 definitions'), findsOneWidget);
      expect(find.text('SLA'), findsOneWidget);
      expect(find.text('SLAs'), findsNothing);
      await captureFinanceFixture(tester, key, 'PERFORMANCE_OVERVIEW_PREVIEW');
      await tester.tap(find.text('مؤشرات الأداء'));
      await tester.tap(find.text('التقارير'));
      await tester.tap(find.text('SLA'));
      expect(opened, ['/performance', '/reports', '/sla']);
    },
  );

  testWidgets(
    'Team KPI table draws the columns it is given and keeps every value',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1030, 672));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final key = GlobalKey();
      const departments = ['العمليات', 'التصميم', 'الدعم'];
      const percent = [91, 68, 100, 84, 42, 73, 97, 56, 88];
      const overdue = [2, 8, 0, 3, 7, 1, 4, 5, 6];
      final columns = [
        'الاسم',
        'القسم',
        'المسند',
        'معتمد',
        'في الوقت المحدد',
        'متأخر ومفتوح',
        'المراجعات',
        'متوسط الجودة',
        'معدل الالتزام بالوقت',
        'متوسط التأخير',
        'المهام النشطة',
      ];
      final rows = [
        for (var i = 0; i < 9; i++)
          [
            'تجريبي ${i + 1}',
            departments[i % departments.length],
            '${18 - i} مهام',
            '${i + 2} مهام',
            '${i + 1} مهام',
            '${overdue[i]} مهام',
            '${(i + 2) % 5} مرات',
            i % 3 == 0 ? null : '${84 + i} %',
            '${percent[i]} %',
            i % 4 == 0 ? null : '${i + 10} س',
            '${i + 3} مهام',
          ],
      ];
      await tester.pumpWidget(
        financeTestApp(
          TeamKpiBody(columns: columns, rows: rows, onRefresh: () {}),
          key,
        ),
      );
      await tester.pumpAndSettle();
      final table = tester.widget<Table>(find.byType(Table));
      expect(table.children.first.children, hasLength(11));
      expect(find.text('متأخر ومفتوح'), findsOneWidget);
      String? cell(int row, int col) => tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(ValueKey('team-kpi-cell-$row-$col')),
              matching: find.byType(Text),
            ),
          )
          .data;
      expect(
        [for (var i = 0; i < 9; i++) cell(i, 5)],
        [for (final n in overdue) '$n مهام'],
      );
      expect(
        [for (var i = 0; i < 9; i++) cell(i, 8)],
        [for (final n in percent) '$n %'],
      );
      expect(cell(0, 7), '-');
      expect(cell(1, 7), '85 %');
      expect(
        tester.getRect(find.byKey(const ValueKey('team-kpi-header-0'))).left,
        greaterThan(
          tester.getRect(find.byKey(const ValueKey('team-kpi-header-10'))).left,
        ),
      );
      expect(tester.takeException(), isNull);
      await captureFinanceFixture(tester, key, 'TEAM_KPI_PREVIEW');
    },
  );
}
