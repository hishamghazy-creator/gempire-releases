/// المتابعات, the web's `/follow-ups` page.
///
/// What was agreed with a client, when, and what happens next. The page reads
/// the same endpoint the app writes to, so a follow-up typed anywhere appears
/// here; with nothing recorded it shows the web's own empty panel.
library;

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import 'control_panel_kit.dart';

class FollowUpsPage extends StatefulWidget {
  const FollowUpsPage({super.key, required this.api});

  final PageApi api;

  @override
  State<FollowUpsPage> createState() => _FollowUpsPageState();
}

class _FollowUpsPageState extends State<FollowUpsPage> {
  List<Map<String, dynamic>> _rows = const [];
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
    final result = await widget.api.get('/internal/follow-ups', query: const {'page_size': '100'});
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
          _ => _t('مقدرناش نقرا المتابعات.', "Couldn't load the follow-ups"),
        };
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return CpPage(
      eyebrow: _t('الشغل', 'Work'),
      title: _t('المتابعات', 'Follow-ups'),
      subtitle: _t(
        'اللي ات اتفق عليه مع العميل، امتى، واللي جاي.',
        'What was agreed with a client, when, and what happens next.',
      ),
      actions: [CpButton(_t('تحديث', 'Refresh'), onPressed: _loading ? null : _load)],
      children: [
        if (_note != null) CpNote(_note!),
        CpSurface(
          children: [
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Center(child: CircularProgressIndicator(color: DesktopTokens.accent)),
              )
            else if (_rows.isEmpty)
              CpEmptyState(
                eyebrow: _t('لسه مفيش', 'Nothing yet'),
                title: _t('مفيش متابعات مسجلة', 'No follow-ups recorded'),
                description: _t(
                  'أي متابعة تتكتب في التطبيق تظهر هنا.',
                  'A follow-up written in the app appears here.',
                ),
              )
            else
              CpTable(
                columns: [
                  CpColumn(_t('العميل', 'Client'), flex: 3),
                  CpColumn(_t('الملخص', 'Summary'), flex: 5),
                  CpColumn(_t('التالي', 'Next'), flex: 3),
                ],
                rows: [
                  for (final row in _rows)
                    [
                      CpCell(
                        cpStr(cpField(row, const ['client_name', 'clientName', 'client']), '—'),
                        strong: true,
                      ),
                      CpCell(cpStr(cpField(row, const ['summary', 'notes']))),
                      CpCell(
                        cpWhen(
                          cpField(row, const [
                            'next_follow_up_at',
                            'nextFollowUpAt',
                            'due_at',
                          ]),
                          _arabic,
                        ),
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
