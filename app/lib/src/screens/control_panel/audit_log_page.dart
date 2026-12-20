/// سجل التدقيق, the web's `/audit-log` page.
///
/// The review record with actor identity and client-scoped visibility. Three
/// blocks in the web's order: what an actor label means, the toolbar that
/// narrows the stream (actor type, action text, and the count per actor on this
/// page), then the table itself with the pager under it and the scope guard's
/// one paragraph at the end. Nothing here writes: an audit event has no edit
/// and no delete.
library;

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import 'control_panel_kit.dart';

class AuditLogPage extends StatefulWidget {
  const AuditLogPage({super.key, required this.api});

  final PageApi api;

  @override
  State<AuditLogPage> createState() => _AuditLogPageState();
}

class _AuditLogPageState extends State<AuditLogPage> {
  List<Map<String, dynamic>> _rows = const [];
  int _page = 1;
  int _pageSize = 25;
  int _total = 0;
  String _actorType = '';
  bool _loading = true;
  String? _note;
  final TextEditingController _action = TextEditingController();

  bool get _arabic => Directionality.of(context) == TextDirection.rtl;
  String _t(String ar, String en) => _arabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _action.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final query = <String, String>{
      'page': '$_page',
      'page_size': '$_pageSize',
      'sort': 'occurred_at',
      'direction': 'desc',
      if (_actorType.isNotEmpty) 'actor_type': _actorType,
      if (_action.text.trim().isNotEmpty) 'action': _action.text.trim(),
    };
    final result = await widget.api.get('/audit-events', query: query);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.kind == ApiResultKind.ok) {
        final body = cpMap(result.json);
        _rows = cpRows(result.json);
        if (_rows.isEmpty && body != null) _rows = cpRows(body['events']);
        _total = cpInt(
          cpField(body ?? const {}, const ['total', 'total_count', 'totalCount']),
          _rows.length,
        );
        _note = null;
      } else {
        _note = switch (result.kind) {
          ApiResultKind.offline => _t(
            'مفيش اتصال. سجل التدقيق مش متاح من غير اتصال.',
            'No connection. Audit data is never cached for offline viewing — a stale audit trail would be '
                'misleading.',
          ),
          _ => _t('مقدرناش نقرا سجل التدقيق.', "Couldn't load the audit log"),
        };
      }
    });
  }

  String _actorLabel(Map<String, dynamic> row) {
    final type = cpStr(cpField(row, const ['actor_type', 'actorType']));
    final id = cpIntOrNull(cpField(row, const ['actor_id', 'actorId', 'actor_user_id']));
    return switch (type) {
      'internal_user' => id == null
          ? _t('مستخدم داخلي', 'Internal user')
          : _t('مستخدم داخلي \u2068#$id\u2069', 'Internal user #$id'),
      'client_contact' => id == null
          ? _t('جهة اتصال عميل', 'Client contact')
          : _t('جهة اتصال عميل \u2068#$id\u2069', 'Client contact #$id'),
      'system' => _t('النظام', 'System'),
      _ => cpStr(cpField(row, const ['actor_label', 'actorLabel']), _t('—', '—')),
    };
  }

  /// The web's "في هذه الصفحة" strip: how many events each actor holds in the
  /// rows on screen, biggest first.
  List<({String label, int count})> get _perActor {
    final counts = <String, int>{};
    for (final row in _rows) {
      final label = _actorLabel(row);
      counts[label] = (counts[label] ?? 0) + 1;
    }
    final entries = [
      for (final entry in counts.entries) (label: entry.key, count: entry.value),
    ]..sort((a, b) => b.count.compareTo(a.count));
    return entries;
  }

  int get _pageCount => _total <= 0 ? 1 : ((_total - 1) ~/ _pageSize) + 1;

  @override
  Widget build(BuildContext context) {
    return CpPage(
      eyebrow: _t('السجل', 'Log'),
      title: _t('سجل التدقيق', 'Audit log'),
      subtitle: _t(
        'أحداث المراجعة مع هوية الفاعل ورؤية محددة النطاق للعميل.',
        'Review events with actor identity and client-scoped visibility.',
      ),
      actions: [CpButton(_t('تحديث', 'Refresh'), onPressed: _loading ? null : _load)],
      children: [
        if (_note != null) CpNote(_note!),
        CpCard(
          eyebrow: _t('قواعد الظهور', 'Visibility rules'),
          title: _t('تسميات الجهة الفاعلة', 'Actor labels'),
          tag: CpTag(_t('إسناد صريح', 'Explicit attribution'), tone: CpTone.accent),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _actorRule(_t('مستخدم داخلي', 'Internal user'), _t('أحداث الجهات الداخلية', 'Internal actor events')),
                const SizedBox(width: 22),
                _actorRule(
                  _t('جهة اتصال العميل', 'Client contact'),
                  _t('مرتبط بنطاق العميل عبر المهمة ← العميل', 'Client-scoped through task → client'),
                ),
                const SizedBox(width: 22),
                _actorRule(
                  _t('النظام', 'System'),
                  _t('مرتبط بنطاق العميل عبر المهمة ← العميل', 'Client-scoped through task → client'),
                ),
              ],
            ),
          ],
        ),
        CpSurface(
          children: [
            Row(
              children: [
                Expanded(
                  child: CpSelect(
                    value: _actorType,
                    items: [
                      (value: '', label: _t('كل أنواع الجهات الفاعلة', 'All actor types')),
                      (value: 'internal_user', label: _t('مستخدم داخلي', 'Internal user')),
                      (value: 'client_contact', label: _t('جهة اتصال عميل', 'Client contact')),
                      (value: 'system', label: _t('النظام', 'System')),
                    ],
                    onChanged: (next) {
                      setState(() {
                        _actorType = next ?? '';
                        _page = 1;
                      });
                      _load();
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: CpInput(
                    controller: _action,
                    hint: _t('التصفية حسب الإجراء...', 'Filter by action...'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                CpButton(_t('تطبيق', 'Apply'), compact: true, onPressed: _loading ? null : _load),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  _t('في هذه الصفحة:', 'On this page:'),
                  style: const TextStyle(color: DesktopTokens.meta, fontSize: 12),
                ),
                for (final actor in _perActor)
                  CpTag('${actor.label} · ${actor.count}'),
              ],
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Center(child: CircularProgressIndicator(color: DesktopTokens.accent)),
              )
            else if (_rows.isEmpty)
              CpEmptyState(
                eyebrow: _t('مفيش أحداث', 'No events'),
                title: _t('لا توجد أحداث تدقيق مطابقة', 'No audit events match these filters'),
              )
            else
              CpTable(
                columns: [
                  CpColumn(_t('وقت الحدوث', 'Occurred at'), flex: 3),
                  CpColumn(_t('الجهة الفاعلة', 'Actor'), flex: 3),
                  CpColumn(_t('إجراء', 'Action'), flex: 4),
                  CpColumn(_t('الكيان', 'Entity'), flex: 3),
                  CpColumn(_t('السبب', 'Reason'), flex: 4),
                ],
                rows: [
                  for (final row in _rows)
                    [
                      CpCell(
                        cpWhen(cpField(row, const ['occurred_at', 'occurredAt', 'created_at']), _arabic),
                        muted: true,
                      ),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: CpTag(_actorLabel(row)),
                      ),
                      CpCell(
                        cpStr(cpField(row, const ['action_label', 'actionLabel', 'action'])),
                        strong: true,
                      ),
                      CpCell(
                        _entity(row),
                        muted: true,
                      ),
                      CpCell(
                        cpStr(cpField(row, const ['reason', 'note']), '—'),
                        muted: true,
                      ),
                    ],
                ],
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  _t(
                    'صفحة $_page من $_pageCount · $_total حدث إجمالًا',
                    'Page $_page of $_pageCount · $_total events in total',
                  ),
                  style: const TextStyle(color: DesktopTokens.meta, fontSize: 12.5),
                ),
                const Spacer(),
                CpButton(
                  _t('السابق', 'Previous'),
                  compact: true,
                  onPressed: _page <= 1 || _loading
                      ? null
                      : () {
                          setState(() => _page -= 1);
                          _load();
                        },
                ),
                const SizedBox(width: 8),
                CpButton(
                  _t('التالي', 'Next'),
                  compact: true,
                  onPressed: _page >= _pageCount || _loading
                      ? null
                      : () {
                          setState(() => _page += 1);
                          _load();
                        },
                ),
              ],
            ),
          ],
        ),
        CpCard(
          eyebrow: _t('حارس النطاق', 'Scope guard'),
          title: _t('حارس النطاق', 'Scope guard'),
          note: _t(
            'لا يجوز أبدًا إسناد أحداث العميل والنظام إلى قسم. يُحجب إسناد القسم ما لم يُقدَّم صراحةً لجهة فاعلة '
                'من مستخدم داخلي. هذا العرض للقراءة فقط — لا يوجد إجراء تعديل أو حذف لحدث تدقيق.',
            'Client and system events must never be attributed to a department. Department attribution is '
                'withheld unless explicitly supplied for an internal user actor. This view is read-only — there '
                'is no edit or delete action for an audit event.',
          ),
        ),
      ],
    );
  }

  /// The web prints the entity as its kind and id: `موظف #34`, `نسخة احتياطية
  /// #88`, or the raw server reference when it sends one.
  String _entity(Map<String, dynamic> row) {
    final raw = cpStr(
      cpField(row, const ['entity_label', 'entityLabel', 'entity', 'entity_reference']),
    );
    if (raw.isNotEmpty) return raw;
    final type = cpStr(cpField(row, const ['entity_type', 'entityType']));
    final id = cpIntOrNull(cpField(row, const ['entity_id', 'entityId']));
    if (type.isEmpty && id == null) return '—';
    return id == null ? type : '$type \u2068#$id\u2069';
  }

  Widget _actorRule(String title, String detail) => Expanded(
    child: Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: DesktopTokens.sunken,
        border: Border.all(color: DesktopTokens.hairline),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
      ),
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: DesktopTokens.ink,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            fontVariations: [FontVariation.weight(700)],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          detail,
          style: const TextStyle(color: DesktopTokens.meta, fontSize: 12, height: 1.5),
        ),
      ],
      ),
    ),
  );
}
