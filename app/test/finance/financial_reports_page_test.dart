// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/screens/finance/financial_reports_page.dart';
import 'package:gempire_desktop/src/screens/finance/report_data.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'extended_finance_pages_test.dart' show FixtureApi;
import 'finance_widget_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFinanceFixtureFont);

  test('report label comes only from the same server object as the amount', () {
    expect(
      ReportAmount.fromJson({'total': '1000.25'}, 'total').display(),
      '1,000.25',
    );
    expect(
      ReportAmount.fromJson({
        'total': '1000.25',
        'currency': 'USD',
      }, 'total').display(),
      '1,000.25 USD',
    );
    expect(
      ReportAmount.fromJson({
        'total': '1000.25',
        'currency': 'EGP\n',
      }, 'total').display(),
      '1,000.25',
    );
    expect(
      () => ReportAmount.fromJson({'other': '1000.25'}, 'total'),
      throwsFormatException,
    );
  });

  testWidgets(
    'renders each summary shape without adding a currency or deriving totals',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1030, 672));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final key = GlobalKey();
      final api = FixtureApi({
        '/financial-reports/revenue': const ApiResult.ok({
          'total_issued': '0.00',
          'total_collected': '0.00',
          'invoice_count': 0,
        }),
        '/financial-reports/receivables': const ApiResult.ok({
          'total_outstanding': '0.00',
          'items': [],
        }),
        '/financial-reports/aging': const ApiResult.ok({
          'buckets': [],
          'as_of': '2026-12-17',
        }),
      });
      await tester.pumpWidget(
        financeTestApp(FinancialReportsPage(api: api), key),
      );
      await tester.pumpAndSettle();
      expect(find.text('التقارير المالية'), findsOneWidget);
      expect(find.text('لا توجد ذمم مدينة مستحقة.'), findsOneWidget);
      expect(find.textContaining('ج.م'), findsNothing);
      await captureFinanceFixture(tester, key, 'FINANCIAL_REPORTS_PREVIEW');
      api.responses['/financial-reports/revenue'] = const ApiResult.ok({
        'total_issued': '3000.25',
        'total_collected': '100.37',
        'invoice_count': 9,
        'currency': 'USD',
      });
      api.responses['/financial-reports/receivables'] = const ApiResult.ok({
        'total_outstanding': '991.57',
        'items': [
          {
            'invoice_id': 7,
            'invoice_number': null,
            'due_date': null,
            'display_status': 'overdue',
            'outstanding_balance': '75.65',
          },
        ],
      });
      api.responses['/financial-reports/aging'] = const ApiResult.ok({
        'as_of': '2026-12-17',
        'buckets': [
          {
            'bucket': '1-30',
            'outstanding_balance': '12.34',
            'invoice_count': 10,
          },
        ],
      });
      await tester.tap(find.text('تحديث'));
      await tester.pumpAndSettle();
      expect(find.text('3,000.25 USD'), findsOneWidget);
      expect(find.textContaining('100.37 USD'), findsOneWidget);
      expect(find.text('991.57 مستحقة'), findsOneWidget);
      expect(find.text('#7'), findsOneWidget);
      expect(find.text('75.65'), findsOneWidget);
      expect(find.text('12.34'), findsOneWidget);
      expect(find.textContaining('EGP'), findsNothing);
      expect(api.gets.map((value) => value.$1).toSet(), {
        '/financial-reports/revenue',
        '/financial-reports/receivables',
        '/financial-reports/aging',
        '/financial-reports/expenses',
      });
    },
  );

  testWidgets('partial invalid report is unavailable, not zero or empty', (
    tester,
  ) async {
    final api = FixtureApi({
      '/financial-reports/revenue': const ApiResult.ok({
        'total_issued': 'bad',
        'total_collected': '4.00',
        'invoice_count': 1,
      }),
      '/financial-reports/receivables': const ApiResult.ok({
        'total_outstanding': '37.11',
        'items': [],
      }),
      '/financial-reports/aging': const ApiResult.ok({
        'items': [],
        'as_of': '2026-12-17',
      }),
    });
    await tester.pumpWidget(
      financeTestApp(FinancialReportsPage(api: api), GlobalKey()),
    );
    await tester.pumpAndSettle();
    // Revenue, aging and the expenses report have no usable answer here, so
    // each says so; the receivables figure is real and must still print.
    expect(find.text('تعذّر تحميل البيانات.'), findsNWidgets(3));
    expect(find.text('37.11 مستحقة'), findsOneWidget);
    expect(find.text('لم يرجع الخادم تفاصيل الذمم.'), findsOneWidget);
    expect(find.text('لا توجد ذمم مدينة مستحقة.'), findsNothing);
    expect(find.textContaining('0.00'), findsNothing);
  });
}
