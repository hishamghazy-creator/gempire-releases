// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import '../offline/offline_notice.dart';
import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../page_api.dart';
import '../finance/finance_reader.dart';
import '../finance/finance_widgets.dart';
import 'performance_data.dart';

/// Blank while the amber strip is already saying there is no connection.
String offlineText(BuildContext context, String text) =>
    OfflineScope.isOffline(context) ? '' : text;

/// Body for `/sla` — the web's SLA screen.
///
/// Reads `GET /sla-definitions` and draws every dimension the server reports,
/// configured or not. A dimension with no target is drawn as not configured;
/// this page never fills a target in.
class SlaPage extends StatefulWidget {
  const SlaPage({super.key, required this.api, this.onUnauthorized});

  final PageApi api;
  final VoidCallback? onUnauthorized;

  @override
  State<SlaPage> createState() => _SlaPageState();
}

class _SlaPageState extends State<SlaPage> {
  final _reader = FinanceReader<(ApiResult, List<SlaDimension>?, int?)>();

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(covariant SlaPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.api, widget.api)) _read();
  }

  @override
  void dispose() {
    _reader.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final api = widget.api;
    await _reader.load(() async {
      final result = await api.get(
        '/sla-definitions',
        query: const {'page_size': '100'},
      );
      final items = result.ok ? envelopeItems(result.json) : null;
      return (
        result,
        items == null
            ? null
            : [for (final row in items) SlaDimension.fromJson(row)],
        result.ok ? envelopeTotal(result.json) : null,
      );
    });
    if (mounted &&
        identical(api, widget.api) &&
        _reader.value?.$1.kind == ApiResultKind.unauthorized) {
      widget.onUnauthorized?.call();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _reader,
    builder: (context, _) {
      final arabic = Directionality.of(context) == TextDirection.rtl;
      String t(String ar, String en) => arabic ? ar : en;
      final answer = _reader.value?.$1;
      final rows = _reader.value?.$2;
      final total = _reader.value?.$3;
      final loading = _reader.status == FinanceReadStatus.loading;
      if (answer?.kind == ApiResultKind.locked ||
          answer?.kind == ApiResultKind.unauthorized) {
        return const SizedBox.shrink();
      }
      final configured = rows?.where((row) => row.isConfigured).length;

      // The web's page head, minus one thing: the web prints a ticket code,
      // SC-43, as its eyebrow - a leftover in its markup, not a section name.
      // Parity with a bug is not parity, so the eyebrow is the section this
      // page lives in, the same 'الأداء' / 'Performance' the sibling KPI page
      // draws (team_kpi_body.dart). The long title and the sentence about
      // configuring targets by client tier and service type are the web's own.
      // It carries no refresh button, so neither does this one.
      return FinancePageBody(
        eyebrow: t('الأداء', 'Performance'),
        title: t(
          'إعدادات اتفاقية مستوى الخدمة (SLA)',
          'SLA settings',
        ),
        description: t(
          'تهيئة أهداف الخدمة حسب مستوى العميل ونوع الخدمة.',
          'Configuring service targets by client tier and service type.',
        ),
        children: [
          FinancePanel(
            eyebrow: t('عناصر التحكم الأساسية', 'Core controls'),
            title: t('الأبعاد المُهيَّأة', 'Configured dimensions'),
            // The web prints the chip in the empty case too: "0 أبعاد".
            trailing: rows == null
                ? null
                : FinanceCountChip(
                    arabic
                        ? switch (configured ?? 0) {
                            0 => '0 أبعاد',
                            1 => 'بُعد واحد',
                            2 => 'بُعدين',
                            >= 3 && <= 10 => '$configured أبعاد',
                            _ => '$configured بُعد',
                          }
                        : configured == 1
                        ? '1 dimension'
                        : '${configured ?? 0} dimensions',
                  ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (loading)
                  Center(
                    child: Text(
                      t(
                        'جارٍ تحميل تعريفات اتفاقية مستوى الخدمة...',
                        'Loading SLA definitions...',
                      ),
                    ),
                  )
                else if (rows == null)
                  Center(
                    child: Text(
                      t(
                        offlineText(context, 'تعذّر تحميل تعريفات مستوى الخدمة.'),
                        'Could not load the SLA definitions.',
                      ),
                    ),
                  )
                else if (rows.isEmpty)
                  // No eyebrow above the title: the web's empty box carries
                  // none, and the panel heading is the only line above it.
                  FinanceEmptyState(
                    title: t(
                      'مفيش أهداف متعرّفة لاتفاقية مستوى الخدمة (SLA)',
                      'No SLA dimensions configured yet',
                    ),
                    description: t(
                      'لا يتم عرض أو افتراض أي هدف رقمي لاتفاقية مستوى الخدمة SLA.',
                      'No numeric SLA target is displayed or invented.',
                    ),
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columns: [
                        for (final name in [
                          t('البُعد', 'Dimension'),
                          t('الهدف', 'Target'),
                          t('الحالة', 'State'),
                          t('مستوى العميل', 'Client tier'),
                          t('نوع الخدمة', 'Service type'),
                        ])
                          DataColumn(label: Text(name)),
                      ],
                      rows: [
                        for (final row in rows)
                          DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  row.dimensionName.isEmpty
                                      ? '-'
                                      : row.dimensionName,
                                ),
                              ),
                              DataCell(Text(_target(row))),
                              DataCell(
                                Text(
                                  row.isConfigured
                                      ? t('مُهيَّأ', 'Configured')
                                      : t('غير مُهيَّأ', 'Not configured'),
                                ),
                              ),
                              DataCell(
                                Text(
                                  row.clientTierId == null
                                      ? t('كل التصنيفات', 'Every tier')
                                      : '\u2066#${row.clientTierId}\u2069',
                                ),
                              ),
                              DataCell(
                                Text(
                                  row.serviceType ??
                                      t('كل أنواع الخدمة', 'Every service'),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                if (total != null && rows != null && total > rows.length)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      t(
                        'بيظهر $total بُعد على الخادم، والجدول فيه ${rows.length}.',
                        'The server reports $total dimensions; this table shows ${rows.length}.',
                      ),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );

  String _target(SlaDimension row) {
    final value = row.targetValue;
    if (value == null) return '-';
    final number = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2);
    if (row.targetUnit == null) return '\u2066$number\u2069';
    return '\u2066$number ${row.targetUnit}\u2069';
  }
}
