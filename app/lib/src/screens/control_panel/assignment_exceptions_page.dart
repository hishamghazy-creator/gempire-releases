/// استثناءات الإسناد, the web's `/assignment-exceptions` page.
///
/// When an employee is deactivated their open tasks become exceptions here
/// instead of being reassigned silently. The page narrows the queue by state
/// and says how many it holds; each one is meant to be reassigned by hand.
library;

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import 'control_panel_kit.dart';

class AssignmentExceptionsPage extends StatefulWidget {
  const AssignmentExceptionsPage({super.key, required this.api});

  final PageApi api;

  @override
  State<AssignmentExceptionsPage> createState() => _AssignmentExceptionsPageState();
}

class _AssignmentExceptionsPageState extends State<AssignmentExceptionsPage> {
  List<Map<String, dynamic>> _rows = const [];
  String _filter = 'open';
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
    final result = await widget.api.get(
      '/assignment-exceptions',
      query: {'resolved': _filter == 'all' ? 'all' : (_filter == 'resolved' ? 'true' : 'false')},
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.kind == ApiResultKind.ok) {
        _rows = cpRows(result.json);
        _note = null;
      } else {
        _note = switch (result.kind) {
          ApiResultKind.offline => _t(
            'مفيش اتصال. الصفحة دي بتقرا من السيرفر.',
            'No connection. This page reads from the server.',
          ),
          _ => _t(
            'مقدرناش نقرا قائمة استثناءات الإسناد.',
            "Couldn't load the assignment exception queue",
          ),
        };
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return CpPage(
      eyebrow: _t('الدفعة 6', 'Batch 6'),
      title: _t('استثناءات الإسناد', 'Assignment Exceptions'),
      subtitle: _t(
        'عند تعطيل موظف، تتحول مهامه المفتوحة إلى استثناءات هنا بدل إعادة إسنادها بصمت (المخطط §2.20). '
            'عالج كل واحدة بإعادة إسناد المهمة يدويًا، ثم سجّل ما تم.',
        'Task assignments left open by a deactivated employee, awaiting manual reassignment.',
      ),
      actions: [CpButton(_t('تحديث', 'Refresh'), onPressed: _loading ? null : _load)],
      children: [
        if (_note != null) CpNote(_note!),
        CpCard(
          eyebrow: _t('الفلاتر', 'Filters'),
          title: _t('تضييق قائمة الانتظار', 'Narrow the queue'),
          tag: CpTag(_t('الإجمالي ${_rows.length}', 'Total ${_rows.length}')),
          children: [
            CpFormRow(
              children: [
                CpField(
                  label: _t('الحالة', 'Status'),
                  flex: 2,
                  child: CpSelect(
                    value: _filter,
                    items: [
                      (value: 'open', label: _t('مفتوح', 'Open')),
                      (value: 'resolved', label: _t('تم الحل', 'Resolved')),
                      (value: 'all', label: _t('الكل', 'All')),
                    ],
                    onChanged: (next) {
                      if (next == null) return;
                      setState(() => _filter = next);
                      _load();
                    },
                  ),
                ),
                const Spacer(flex: 5),
              ],
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Center(child: CircularProgressIndicator(color: DesktopTokens.accent)),
              )
            else if (_rows.isEmpty)
              CpEmptyState(
                eyebrow: _t('لا توجد نتائج', 'No results'),
                title: _t(
                  'لا توجد استثناءات تكليف مطابقة لهذا الفلتر',
                  'No assignment exceptions match this filter',
                ),
              )
            else
              CpTable(
                columns: [
                  CpColumn(_t('المهمة', 'Task'), flex: 4),
                  CpColumn(_t('الموظف', 'Employee'), flex: 3),
                  CpColumn(_t('الحالة', 'Status'), flex: 2),
                  CpColumn(_t('اتحل في', 'Resolved'), flex: 3),
                ],
                rows: [
                  for (final row in _rows)
                    [
                      CpCell(
                        cpStr(
                          cpField(row, const ['task_title', 'taskTitle']),
                          '#${cpInt(cpField(row, const ['task_id', 'taskId']))}',
                        ),
                        strong: true,
                      ),
                      CpCell(cpStr(cpField(row, const ['employee_name', 'employeeName', 'employee']))),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: CpTag(
                          cpStr(cpField(row, const ['resolved_at', 'resolvedAt'])).isEmpty
                              ? _t('مفتوح', 'Open')
                              : _t('تم الحل', 'Resolved'),
                          tone: cpStr(cpField(row, const ['resolved_at', 'resolvedAt'])).isEmpty
                              ? CpTone.accent
                              : CpTone.success,
                        ),
                      ),
                      CpCell(
                        cpWhen(cpField(row, const ['resolved_at', 'resolvedAt']), _arabic),
                        muted: true,
                      ),
                    ],
                ],
              ),
          ],
        ),
      ],
    );
  }
}
