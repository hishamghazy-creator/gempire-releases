// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/finance/expense_categories_page.dart';
import 'package:gempire_desktop/src/screens/finance/finance_dropdown.dart';
import 'package:gempire_desktop/src/screens/finance/payroll_record_data.dart';
import 'package:gempire_desktop/src/screens/finance/payroll_records_page.dart';
import 'package:gempire_desktop/src/screens/finance/periods_page.dart';
import 'package:gempire_desktop/src/screens/finance/transaction_pages.dart';
import 'package:gempire_sync/gempire_sync.dart';

import 'finance_widget_test_support.dart';

class FixtureApi extends PageApi {
  FixtureApi(this.responses) : super.fake(const ApiResult.notFound());
  final Map<String, ApiResult> responses;
  final gets = <(String, Map<String, String>)>[];
  final posts = <(String, Object?)>[];
  @override
  Future<ApiResult> get(
    String path, {
    Map<String, String> query = const {},
  }) async {
    gets.add((path, query));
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
}

const zero = ApiResult.ok({
  'items': [],
  'total': 0,
  'page': 1,
  'page_size': 50,
});
const empty = ApiResult.ok([]);
final today = DateTime(2026, 12, 17);
const record = {
  'employee_user_id': 7,
  'base_salary_snapshot': '10000.00',
  'allowances_snapshot': '150.50',
  'additions_snapshot': '11.12',
  'deductions_snapshot': '7.31',
  'bonuses_total': '33.46',
  'deductions_total': '27.75',
  'advances_deducted': '90.10',
  'net_amount': '10005.50',
  'currency': 'EGP',
  'status': 'approved',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFinanceFixtureFont);

  for (final payroll in [false, true]) {
    testWidgets(
      '${payroll ? 'payroll' : 'financial'} periods use the date-range create model',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1030, 672));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final key = GlobalKey();
        final route = payroll ? '/payroll-periods' : '/financial-periods';
        final api = FixtureApi({route: empty});
        await tester.pumpWidget(
          financeTestApp(
            payroll
                ? PayrollPage(api: api, today: today)
                : FinancialPeriodsPage(api: api, today: today),
            key,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('12/17/2026'), findsNWidgets(2));
        expect(find.textContaining('الإجمالي'), findsNothing);
        await captureFinanceFixture(
          tester,
          key,
          payroll ? 'PAYROLL_PREVIEW' : 'FINANCIAL_PERIODS_PREVIEW',
        );
        await tester.tap(find.text('إنشاء فترة'));
        expect(api.posts, isEmpty);
        await tester.enterText(find.byType(TextField), 'Dec fixture');
        await tester.tap(find.text('إنشاء فترة'));
        await tester.pumpAndSettle();
        expect(api.posts, hasLength(1));
        expect(api.posts.single.$1, route);
        expect(api.posts.single.$2, {
          'period_label': 'Dec fixture',
          'period_start': '2026-12-17',
          'period_end': '2026-12-17',
        });
        expect(api.gets.length, 2);
      },
    );
  }

  testWidgets('categories accepts a bare array and links back to expenses', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1040, 672));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final key = GlobalKey();
    final api = FixtureApi({'/expense-categories': empty});
    final opened = <String>[];
    await tester.pumpWidget(
      financeTestApp(ExpenseCategoriesPage(api: api, onOpen: opened.add), key),
    );
    await tester.pumpAndSettle();
    expect(find.text('مفيش فئات مصروفات'), findsOneWidget);
    await captureFinanceFixture(tester, key, 'EXPENSE_CATEGORIES_PREVIEW');
    await tester.tap(find.text('المصروفات'));
    expect(opened, ['/finance/expenses']);
    api.responses['/expense-categories'] = zero;
    await tester.tap(find.text('تحديث'));
    await tester.pumpAndSettle();
    expect(find.text('مفيش فئات مصروفات'), findsNothing);
    expect(find.text('تعذّر تحميل فئات المصروفات.'), findsOneWidget);
  });

  testWidgets(
    'payroll records fetches a separate bare array only after period selection',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1040, 672));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final key = GlobalKey();
      final api = FixtureApi({
        '/payroll-periods': empty,
        '/payroll-periods/9/records': const ApiResult.ok([record]),
      });
      await tester.pumpWidget(
        financeTestApp(PayrollRecordsPage(api: api), key),
      );
      await tester.pumpAndSettle();
      expect(find.text('مفيش فترات رواتب'), findsOneWidget);
      await captureFinanceFixture(tester, key, 'PAYROLL_RECORDS_PREVIEW');
      api.responses['/payroll-periods'] = const ApiResult.ok([
        {
          'payroll_period_id': 9,
          'period_label': 'Fixture period',
          'period_start': '2026-12-17',
          'period_end': '2026-12-31',
          'status': 'open',
        },
      ]);
      await tester.tap(find.text('تحديث'));
      await tester.pumpAndSettle();
      expect(api.gets.map((entry) => entry.$1), [
        '/payroll-periods',
        '/payroll-periods',
      ]);
      await tester.tap(
        find.descendant(
          of: find.byType(FinanceDropdown<int>),
          matching: find.byType(OutlinedButton),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fixture period'));
      await tester.pumpAndSettle();
      expect(api.gets.last.$1, '/payroll-periods/9/records');
      expect(find.text('10,005.50 EGP'), findsOneWidget);
      expect(find.text('33.46 EGP'), findsOneWidget);
      expect(find.text('27.75 EGP'), findsOneWidget);
      expect(find.text('11.12 EGP'), findsNothing);
      final amounts = PayrollRecordData.fromJson(record);
      expect(amounts.additionsSnapshot.displayTwoDecimals(), '11.12');
      expect(amounts.deductionsSnapshot.displayTwoDecimals(), '7.31');
    },
  );

  for (final expense in [false, true]) {
    testWidgets(
      '${expense ? 'expense' : 'payment'} write stays disabled, with a reference-data reason',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1030, 672));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final key = GlobalKey();
        final route = expense ? '/expenses' : '/payments';
        final api = FixtureApi({route: zero});
        await tester.pumpWidget(
          financeTestApp(
            expense
                ? ExpensesPage(api: api, today: today)
                : PaymentsPage(api: api, today: today),
            key,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('غير متاح. يجب إعداد'), findsOneWidget);
        await captureFinanceFixture(
          tester,
          key,
          expense ? 'EXPENSES_PREVIEW' : 'PAYMENTS_PREVIEW',
        );
        final action = find.widgetWithText(
          OutlinedButton,
          expense ? 'إرسال المصروف' : 'تسجيل الدفعة',
        );
        expect(tester.widget<OutlinedButton>(action).onPressed, isNull);
        expect(api.posts, isEmpty);
        expect(api.gets.single.$1, route);
      },
    );
  }
}
