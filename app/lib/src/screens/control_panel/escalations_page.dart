/// التصعيدات, the web's `/escalations` page.
///
/// One status filter and the queue under it. What was raised above its owner,
/// why, and who holds it now - and, when nothing is raised, the web's own empty
/// panel rather than a blank table.
library;

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import 'control_panel_kit.dart';

class EscalationsPage extends StatefulWidget {
  const EscalationsPage({super.key, required this.api});

  final PageApi api;

  @override
  State<EscalationsPage> createState() => _EscalationsPageState();
}

class _EscalationsPageState extends State<EscalationsPage> {
  List<Map<String, dynamic>> _rows = const [];
  bool _loading = true;
  String? _note;
  final TextEditingController _status = TextEditingController();

  bool get _arabic => Directionality.of(context) == TextDirection.rtl;
  String _t(String ar, String en) => _arabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _status.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final result = await widget.api.get('/escalations', query: const {'page_size': '100'});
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
          _ => _t('مقدرناش نقرا التصعيدات.', "Couldn't load the escalations"),
        };
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final visible = _filtered;
    return CpPage(
      eyebrow: _t('الشغل', 'Work'),
      title: _t('التصعيدات', 'Escalations'),
      subtitle: _t(
        'اللي اترفع فوق صاحبه، وليه، ومين ماسكه دلوقتي.',
        'What was raised above its owner, why, and who holds it now.',
      ),
      actions: [CpButton(_t('تحديث', 'Refresh'), onPressed: _loading ? null : _load)],
      children: [
        if (_note != null) CpNote(_note!),
        CpSurface(
          children: [
            CpFormRow(
              children: [
                CpField(
                  label: _t('الحالة', 'Status'),
                  flex: 2,
                  child: CpInput(
                    controller: _status,
                    hint: _t('كل الحالات', 'All statuses'),
                    onChanged: (_) => setState(() {}),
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
            else if (visible.isEmpty)
              CpEmptyState(
                eyebrow: _t('مفيش حاجة اترفعت', 'Nothing raised'),
                title: _t('مفيش تصعيدات', 'No escalations'),
                description: _t(
                  'مفيش حاجة اترفعت فوق صاحبها.',
                  'Nothing has been raised above its owner.',
                ),
              )
            else
              CpTable(
                columns: [
                  CpColumn(_t('المهمة', 'Task'), flex: 4),
                  CpColumn(_t('السبب', 'Why'), flex: 4),
                  CpColumn(_t('مين ماسكها', 'Held by'), flex: 3),
                  CpColumn(_t('الحالة', 'Status'), flex: 2),
                ],
                rows: [
                  for (final row in visible)
                    [
                      CpCell(
                        cpStr(
                          cpField(row, const ['task_title', 'taskTitle', 'task', 'summary']),
                          '#${cpInt(cpField(row, const ['task_id', 'taskId']))}',
                        ),
                        strong: true,
                      ),
                      CpCell(cpStr(cpField(row, const ['trigger_reason', 'triggerReason', 'reason']))),
                      CpCell(cpStr(cpField(row, const ['holder', 'current_holder', 'holder_name']))),
                      CpCell(cpStr(cpField(row, const ['status'])), muted: true),
                    ],
                ],
              ),
          ],
        ),
      ],
    );
  }

  /// The web's status box is free text: a row stays when its status contains
  /// what was typed, and every row stays when nothing was typed.
  List<Map<String, dynamic>> get _filtered {
    final needle = _status.text.trim().toLowerCase();
    if (needle.isEmpty) return _rows;
    return [
      for (final row in _rows)
        if (cpStr(cpField(row, const ['status'])).toLowerCase().contains(needle)) row,
    ];
  }
}
