/// النظام والبيانات, the web's `/control-panel/system` page.
///
/// Three figures the server answers from the live connection (database,
/// environment, applied migrations), the latest migration's own file and date,
/// and the real row count of every core business table - queried, never cached
/// and never estimated. The two buttons at the bottom are the web's own way on
/// to the backup and audit pages.
library;

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../../shell/desktop_shell.dart';
import 'control_panel_kit.dart';

class ControlPanelSystemPage extends StatefulWidget {
  const ControlPanelSystemPage({super.key, required this.api});

  final PageApi api;

  @override
  State<ControlPanelSystemPage> createState() => _ControlPanelSystemPageState();
}

class _ControlPanelSystemPageState extends State<ControlPanelSystemPage> {
  Map<String, dynamic> _info = const {};
  List<({String name, int rows})> _tables = const [];
  bool _loading = true;
  String? _note;

  bool get _arabic => Directionality.of(context) == TextDirection.rtl;
  String _t(String ar, String en) => _arabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final result = await widget.api.get('/control-panel/system');
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.kind == ApiResultKind.ok) {
        _info = cpMap(result.json) ?? const {};
        _tables = [
          for (final row in cpRows(cpField(_info, const ['tables', 'table_counts', 'tableCounts'])))
            (
              name: cpStr(cpField(row, const ['table', 'name', 'table_name', 'tableName']), '—'),
              rows: cpInt(cpField(row, const ['rows', 'row_count', 'rowCount', 'count'])),
            ),
        ];
        _note = null;
      } else {
        _note = switch (result.kind) {
          ApiResultKind.offline => _t(
            'مفيش اتصال. الصفحة دي بتقرا من السيرفر.',
            'No connection. This page reads from the server.',
          ),
          _ => _t('مقدرناش نقرا معلومات النظام.', "Couldn't load system information"),
        };
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final database = cpStr(cpField(_info, const ['database', 'database_name', 'databaseName']), '—');
    final environment = cpStr(
      cpField(_info, const ['environment', 'environment_name', 'environmentName']),
      '—',
    );
    final migrations = cpInt(
      cpField(_info, const ['migrations_applied', 'migration_count', 'migrationCount', 'applied']),
    );
    final latestFile = cpStr(
      cpField(_info, const [
        'latest_migration_file',
        'latest_migration',
        'latestMigrationFile',
        'latestMigration',
      ]),
      '—',
    );
    final latestVersion = cpStr(
      cpField(_info, const [
        'latest_migration_version',
        'migration_version',
        'latestMigrationVersion',
      ]),
      '$migrations',
    );
    final appliedAt = cpWhen(
      cpField(_info, const ['latest_applied_at', 'latestAppliedAt', 'applied_at']),
      _arabic,
    );

    return CpPage(
      eyebrow: _t('لوحة التحكم', 'Control Panel'),
      title: _t('النظام والبيانات', 'System & data'),
      subtitle: _t(
        'قاعدة البيانات اللي البيئة دي متوصلة بيها فعلًا، وحالة الـ migrations، وأعداد السجلات الحقيقية في جداول '
            'الشغل الأساسية.',
        'Which database this environment is actually connected to, its migration state, and real record counts '
            'for the core business tables.',
      ),
      actions: [CpButton(_t('تحديث', 'Refresh'), onPressed: _loading ? null : _load)],
      children: [
        if (_note != null) CpNote(_note!),
        IntrinsicHeight(
          child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CpMetric(
              label: _t('قاعدة البيانات المتصلة', 'Connected database'),
              value: database,
            ),
            const SizedBox(width: 14),
            CpMetric(
              label: _t('البيئة', 'Environment'),
              value: environment,
              note: _t('من إعدادات البيئة', 'From the environment settings'),
            ),
            const SizedBox(width: 14),
            CpMetric(
              label: _t('الترحيلات المُطبَّقة', 'Applied migrations'),
              value: '$migrations',
              note: latestFile,
            ),
          ],
        ),
        ),
        CpCard(
          eyebrow: _t('المخطط', 'Schema'),
          title: _t('أحدث ترحيل', 'Latest migration'),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _fact(_t('الإصدار', 'Version'), latestVersion),
                _fact(_t('ملف', 'File'), latestFile),
                _fact(_t('مُطبَّق', 'Applied'), appliedAt),
              ],
            ),
          ],
        ),
        CpCard(
          eyebrow: _t('البيانات', 'Data'),
          title: _t('أعداد جداول الأعمال الأساسية', 'Core business table counts'),
          note: _t(
            'أعداد صفوف حقيقية، مُستعلَم عنها مباشرة — وليست مخزّنة مؤقتًا ولا مُقدَّرة.',
            'Real row counts, queried live — not cached and not estimated.',
          ),
          children: [
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Center(child: CircularProgressIndicator(color: DesktopTokens.accent)),
              )
            else if (_tables.isEmpty)
              CpEmptyState(
                eyebrow: _t('مفيش جداول', 'No tables'),
                title: _t('مفيش أعداد متاحة', 'No counts came back'),
                description: _t(
                  'السيرفر مردّش بأعداد الصفوف.',
                  'The server returned no row counts.',
                ),
              )
            else
              CpTable(
                columns: [
                  CpColumn(_t('جدول', 'Table'), flex: 3),
                  CpColumn(_t('الصفوف', 'Rows'), flex: 2),
                ],
                rows: [
                  for (final table in _tables)
                    [
                      CpCell(table.name, muted: true),
                      CpCell('${table.rows}'),
                    ],
                ],
              ),
            Row(
              children: [
                CpButton(
                  _t('النسخ الاحتياطي والاستعادة', 'Backup & Recovery'),
                  compact: true,
                  onPressed: () => ShellNavigator.maybeOf(context)?.open('/control-panel/backup'),
                ),
                const SizedBox(width: 8),
                CpButton(
                  _t('سجل التدقيق', 'Audit log'),
                  compact: true,
                  onPressed: () => ShellNavigator.maybeOf(context)?.open('/audit-log'),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _fact(String label, String value) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: DesktopTokens.meta, fontSize: 12, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            color: DesktopTokens.ink,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            fontVariations: [FontVariation.weight(700)],
          ),
        ),
      ],
    ),
  );
}
