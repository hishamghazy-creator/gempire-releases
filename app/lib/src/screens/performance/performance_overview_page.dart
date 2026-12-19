// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../page_api.dart';
import '../finance/finance_reader.dart';
import '../finance/finance_widgets.dart';
import '../finance/overview_grid.dart';

class PerformanceOverviewPage extends StatefulWidget {
  const PerformanceOverviewPage({
    super.key,
    required this.api,
    required this.onOpen,
    this.onUnauthorized,
  });
  final PageApi api;
  final ValueChanged<String> onOpen;
  final VoidCallback? onUnauthorized;

  @override
  State<PerformanceOverviewPage> createState() =>
      _PerformanceOverviewPageState();
}

class _PerformanceOverviewPageState extends State<PerformanceOverviewPage> {
  final _reader = FinanceReader<List<ApiResult>>();

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(covariant PerformanceOverviewPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.api, widget.api)) _read();
  }

  Future<void> _read() async {
    final api = widget.api;
    await _reader.load(
      () => Future.wait([
        for (final path in ['/kpis', '/reports', '/sla-definitions'])
          api.get(path, query: const {'page_size': '1'}),
      ]),
    );
    if (mounted &&
        identical(api, widget.api) &&
        _reader.value?.any((r) => r.kind == ApiResultKind.unauthorized) ==
            true) {
      widget.onUnauthorized?.call();
    }
  }

  @override
  void dispose() {
    _reader.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _reader,
    builder: (context, _) {
      final answers = _reader.value;
      if (answers?.any(
            (r) =>
                r.kind == ApiResultKind.locked ||
                r.kind == ApiResultKind.unauthorized,
          ) ==
          true) {
        return const SizedBox.shrink();
      }
      final arabic = Directionality.of(context) == TextDirection.rtl;
      String t(String ar, String en) => arabic ? ar : en;
      String total(
        int index,
        String manyAr,
        String manyEn,
        String oneAr,
        String oneEn,
      ) {
        final result = answers?[index];
        if (result?.ok != true) {
          return t('العدد غير متاح', 'Count unavailable');
        }
        final number = result!.map?['total'];
        if (number is! int || number < 0) {
          return t('العدد غير متاح', 'Count unavailable');
        }
        if (number == 1) return arabic ? oneAr : oneEn;
        return '$number ${arabic ? manyAr : manyEn}';
      }

      return FinancePageBody(
        eyebrow: t('مركز القيادة', 'Command Center'),
        title: t('الأداء', 'Performance'),
        description: t(
          'مؤشرات الأداء الرئيسية والتقارير والامتثال لاتفاقية مستوى الخدمة — في مكان واحد.',
          'KPIs, reports, and SLA compliance in one place.',
        ),
        children: [
          OverviewGrid(
            cards: [
              OverviewCard(
                title: t('مؤشرات الأداء', 'KPI & Performance'),
                description: t(
                  'مؤشرات الأداء الرئيسية المحددة ومدى تتبع النشاط لها.',
                  'Defined KPIs and how the business is tracking against them.',
                ),
                footer: total(
                  0,
                  'مؤشرات الأداء الرئيسية',
                  'KPIs defined',
                  'مؤشر واحد',
                  '1 KPI defined',
                ),
                onPressed: () => widget.onOpen('/performance'),
              ),
              OverviewCard(
                title: t('التقارير', 'Reports'),
                description: t(
                  'تقارير تشغيلية ومالية تم إنشاؤها.',
                  'Generated operational and financial reports.',
                ),
                footer: total(1, 'تقارير', 'reports', 'تقرير واحد', '1 report'),
                onPressed: () => widget.onOpen('/reports'),
              ),
              OverviewCard(
                title: 'SLA',
                description: t(
                  'تعريفات مستوى الخدمة وساعات المهام التي تتبعها.',
                  'Service-level definitions and the task clocks tracking them.',
                ),
                footer: total(
                  2,
                  'تعريفات',
                  'definitions',
                  'تعريف واحد',
                  '1 definition',
                ),
                onPressed: () => widget.onOpen('/sla'),
              ),
            ],
          ),
        ],
      );
    },
  );
}
