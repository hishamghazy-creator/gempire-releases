// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/design/desktop_theme.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_desktop/src/screens/finance/finance_overview_page.dart';
import 'package:gempire_desktop/src/screens/performance/performance_overview_page.dart';
import 'package:gempire_desktop/src/screens/performance/team_kpi_body.dart';
import 'package:gempire_sync/gempire_sync.dart';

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
Widget _app(Widget body, GlobalKey key) => RepaintBoundary(
  key: key,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: DesktopTheme.dark(arabic: true),
    home: Scaffold(body: body),
  ),
);

Future<void> _capture(WidgetTester tester, GlobalKey key, String env) async {
  final path = Platform.environment[env];
  if (path == null) return;
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    await File(path).writeAsBytes(bytes.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final cairo = FontLoader('Cairo')
      ..addFont(rootBundle.load('assets/fonts/cairo-variable.ttf'));
    await cairo.load();
  });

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
        _app(FinanceOverviewPage(api: api, onOpen: opened.add), key),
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
      await _capture(tester, key, 'FINANCE_OVERVIEW_PREVIEW');
      await tester.tap(find.text('الفواتير'));
      expect(opened, ['/finance/invoices']);
    },
  );

  testWidgets(
    'performance hub renders only server-supplied counts and no invented destination',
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
        _app(PerformanceOverviewPage(api: api, onOpen: opened.add), key),
      );
      await tester.pumpAndSettle();
      expect(find.text('0 KPIs defined'), findsOneWidget);
      expect(find.text('0 reports'), findsOneWidget);
      expect(find.text('0 definitions'), findsOneWidget);
      expect(find.text('SLA'), findsOneWidget);
      expect(find.text('SLAs'), findsNothing);
      await _capture(tester, key, 'PERFORMANCE_OVERVIEW_PREVIEW');
      await tester.tap(find.text('مؤشرات الأداء'));
      await tester.tap(find.text('التقارير'));
      expect(opened, ['/performance']);
    },
  );

  testWidgets(
    'Team KPI table has exactly eleven RTL headings and preserves the supplied value',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1030, 672));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final key = GlobalKey();
      const departments = ['العمليات', 'التصميم', 'الدعم'];
      const percent = [91, 68, 100, 84, 42, 73, 97, 56, 88];
      const overdue = [2, 8, 0, 3, 7, 1, 4, 5, 6];
      final rows = [
        for (var i = 0; i < 9; i++)
          TeamKpiRow(
            name: 'تجريبي ${i + 1}',
            department: departments[i % departments.length],
            assigned: '${18 - i} مهام',
            approved: '${i + 2} مهام',
            onTime: '${i + 1} مهام',
            overdueAndOpen: '${overdue[i]} مهام',
            reviews: '${(i + 2) % 5} مرات',
            averageQuality: i % 3 == 0 ? null : '${84 + i} %',
            onTimeRate: '${percent[i]} %',
            averageDelay: i % 4 == 0 ? null : '${i + 10} س',
            activeTasks: '${i + 3} مهام',
          ),
      ];
      await tester.pumpWidget(
        _app(TeamKpiBody(rows: rows, onRefresh: () {}), key),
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
      await _capture(tester, key, 'TEAM_KPI_PREVIEW');
    },
  );
}
