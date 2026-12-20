/// النسخ الاحتياطي والاستعادة, the web's `/control-panel/backup` page.
///
/// Four surfaces in the web's order: the manual run, the schedule, the run log
/// with its two-step restore, and the danger zone. The two-step restore is the
/// web's own: `استعادة...` asks for a validation first, and only a validated
/// run can be confirmed - by typing `RESTORE <id>` into the field the page
/// prints. Nothing here restores on a single press, and the factory reset is
/// gated on its own typed phrase in the same way.
///
/// The words are the web's, including the two English lines it keeps in English
/// (`1. Validate`, `2. Restore (destructive)`); the Arabic is exactly what the
/// live page prints.
library;

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import 'control_panel_kit.dart';

class ControlPanelBackupPage extends StatefulWidget {
  const ControlPanelBackupPage({super.key, required this.api});

  final PageApi api;

  @override
  State<ControlPanelBackupPage> createState() => _ControlPanelBackupPageState();
}

class _ControlPanelBackupPageState extends State<ControlPanelBackupPage> {
  List<_BackupRun> _runs = const [];
  _Schedule _schedule = const _Schedule();
  bool _loading = true;
  bool _busy = false;
  String? _note;

  /// The run whose row is in the restore flow, and how far along it is.
  int? _restoring;
  bool _validated = false;
  final TextEditingController _confirm = TextEditingController();
  final TextEditingController _wipeConfirm = TextEditingController();
  bool _confirmingWipe = false;

  bool get _arabic => Directionality.of(context) == TextDirection.rtl;
  String _t(String ar, String en) => _arabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _confirm.dispose();
    _wipeConfirm.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final answers = await Future.wait([
      widget.api.get('/backup/runs', query: const {'page': '1', 'page_size': '100'}),
      widget.api.get('/backup/schedule'),
    ]);
    if (!mounted) return;
    setState(() {
      _loading = false;
      final runs = answers[0];
      if (runs.kind == ApiResultKind.ok) {
        _runs = [
          for (final row in cpRows(runs.json)) _BackupRun.fromJson(row),
        ];
        _note = null;
      } else {
        _note = _failure(runs);
      }
      final schedule = answers[1];
      if (schedule.kind == ApiResultKind.ok) {
        _schedule = _Schedule.fromJson(cpMap(schedule.json) ?? const {});
        _timeController.text = _schedule.runTime;
      }
    });
  }

  String _failure(ApiResult result) => switch (result.kind) {
    ApiResultKind.offline => _t(
      'مفيش اتصال. الصفحة دي بتقرا من السيرفر.',
      'No connection. This page reads from the server.',
    ),
    ApiResultKind.locked => _t('الجلسة مقفولة.', 'The session is locked.'),
    ApiResultKind.unauthorized => _t(
      'الجلسة انتهت. سجّل الدخول تاني.',
      'Your session has expired. Sign in again.',
    ),
    _ => _t('مقدرناش نقرا من السيرفر. جرّب تحديث.', 'Could not read from the server. Try Refresh.'),
  };

  Future<void> _runBackup() async {
    setState(() => _busy = true);
    final result = await widget.api.post('/backup/run');
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.kind != ApiResultKind.ok) _note = _failure(result);
    });
    if (result.kind == ApiResultKind.ok) await _load();
  }

  Future<void> _saveSchedule() async {
    setState(() => _busy = true);
    final result = await widget.api.put('/backup/schedule', body: {
      'frequency': _schedule.frequency,
      'run_time_utc': _schedule.runTime,
      'is_enabled': _schedule.enabled,
    });
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.kind != ApiResultKind.ok) _note = _failure(result);
    });
    if (result.kind == ApiResultKind.ok) await _load();
  }

  Future<void> _validate(_BackupRun run) async {
    setState(() {
      _busy = true;
      _restoring = run.id;
      _validated = false;
      _confirm.clear();
    });
    final result = await widget.api.post('/backup/runs/${run.id}/validate');
    if (!mounted) return;
    setState(() {
      _busy = false;
      _validated = result.kind == ApiResultKind.ok;
      if (result.kind != ApiResultKind.ok) _note = _failure(result);
    });
  }

  Future<void> _restore(_BackupRun run) async {
    setState(() => _busy = true);
    final result = await widget.api.post(
      '/backup/runs/${run.id}/restore',
      body: {'confirmation': _confirm.text.trim()},
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.kind != ApiResultKind.ok) _note = _failure(result);
      _restoring = null;
      _validated = false;
    });
    if (result.kind == ApiResultKind.ok) await _load();
  }

  Future<void> _delete(_BackupRun run) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: DesktopTokens.raised,
        title: Text(_t('حذف هذه النسخة الاحتياطية', 'Delete this backup')),
        content: Text(
          _t(
            'هيتحذف ملف النسخة الاحتياطية نهائيًا. مفيش طريقة ترجعها.',
            'The backup file is removed for good. There is no way back.',
          ),
          style: const TextStyle(color: DesktopTokens.secondary, fontSize: 13, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_t('إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_t('حذف', 'Delete')),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    setState(() => _busy = true);
    final result = await widget.api.delete('/backup/runs/${run.id}');
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.kind != ApiResultKind.ok) _note = _failure(result);
    });
    if (result.kind == ApiResultKind.ok) await _load();
  }

  Future<void> _wipe() async {
    setState(() => _busy = true);
    final result = await widget.api.post(
      '/control-panel/factory-reset',
      body: {'confirmation': _wipeConfirm.text.trim()},
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.kind != ApiResultKind.ok) _note = _failure(result);
      _confirmingWipe = false;
    });
    if (result.kind == ApiResultKind.ok) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return CpPage(
      eyebrow: _t('لوحة التحكم', 'Control Panel'),
      title: _t('النسخ الاحتياطي والاستعادة', 'Backup & Recovery'),
      subtitle: _t(
        'نسخ احتياطية يدوية ومجدولة لقاعدة البيانات، وسجل النسخ الاحتياطية، واستعادة مقصودة على خطوتين — '
            'تحقق من النسخة الاحتياطية أولًا، ثم أكّد النسخة الاحتياطية بالضبط التي تنوي استعادتها. يمكن فقط '
            'للمالك أو مسؤول فني تشغيل النسخ الاحتياطي أو جدولته أو استعادته.',
        'Manual and scheduled database backups, backup history, and a deliberately two-step restore — validate '
            'a backup first, then confirm the exact backup you mean to restore. Only the Owner or a technical '
            'administrator can trigger, schedule, or restore a backup.',
      ),
      actions: [CpButton(_t('تحديث', 'Refresh'), onPressed: _loading ? null : _load)],
      children: [
        if (_note != null) CpNote(_note!),
        _manualCard(),
        _scheduleCard(),
        _logCard(),
        _dangerCard(),
      ],
    );
  }

  Widget _manualCard() => CpCard(
    eyebrow: _t('يدوي', 'Manual'),
    title: _t('نسخ احتياطي الآن', 'Back up now'),
    note: _t(
      'بيعمل نسخة احتياطية حقيقية من قاعدة البيانات على طول. ومش بيتقال إنها نجحت غير لما يكون فيه ملف حقيقي '
          'فيه بيانات فعلًا.',
      'Runs a real pg_dump against the live database now. It is only reported as succeeded when a real file with '
          'real content exists afterward.',
    ),
    children: [
      // The web's own gold button spans the card, not a corner of it.
      SizedBox(
        width: double.infinity,
        child: CpButton(
          _t('نسخ احتياطي الآن', 'Back up now'),
          primary: true,
          onPressed: _busy ? null : _runBackup,
        ),
      ),
    ],
  );

  Widget _scheduleCard() => CpCard(
    eyebrow: _t('تلقائي', 'Automatic'),
    title: _t('الجدول', 'Schedule'),
    note: _t(
      'يتم التحقق من ذلك مرة كل دقيقة بواسطة عملية الخادم قيد التشغيل. إذا أُعيد تشغيل العملية، تتوقف النسخ '
          'الاحتياطية المجدولة مؤقتًا حتى تبدأ من جديد — وهذا قيد حقيقي لجدولة داخل العملية، وليس ثغرة خفية.',
      'Checked once a minute by the running backend process. If the process restarts, scheduled backups pause '
          'until it starts again — this is an honest limitation of an in-process scheduler, not a hidden gap.',
    ),
    children: [
      CpFormRow(
        children: [
          CpField(
            label: _t('التكرار', 'Frequency'),
            child: CpSelect(
              value: _schedule.frequency,
              items: [
                (value: 'daily', label: _t('يوميًا', 'Daily')),
                (value: 'weekly', label: _t('أسبوعي', 'Weekly')),
                (value: 'monthly', label: _t('شهريًا', 'Monthly')),
              ],
              onChanged: (next) => setState(
                () => _schedule = _schedule.copyWith(frequency: next ?? _schedule.frequency),
              ),
            ),
          ),
          CpField(
            label: _t('وقت التنفيذ (UTC)', 'Run time (UTC)'),
            child: CpInput(
              controller: _timeController,
              hint: '23:00:00',
              ltr: true,
              onChanged: (next) => _schedule = _schedule.copyWith(runTime: next),
            ),
          ),
        ],
      ),
      CpCheck(
        label: _t('مفعَّل', 'Enabled'),
        value: _schedule.enabled,
        onChanged: (next) => setState(() => _schedule = _schedule.copyWith(enabled: next)),
      ),
      Row(
        children: [
          CpButton(_t('حفظ الجدول', 'Save schedule'), onPressed: _busy ? null : _saveSchedule),
        ],
      ),
    ],
  );

  Widget _logCard() => CpCard(
    eyebrow: _t('السجل', 'History'),
    title: _t('عمليات النسخ الاحتياطي', 'Backup runs'),
    children: [
      if (_loading)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 18),
          child: Center(child: CircularProgressIndicator(color: DesktopTokens.accent)),
        )
      else if (_runs.isEmpty)
        CpEmptyState(
          eyebrow: _t('لسه مفيش', 'Nothing yet'),
          title: _t('لسه مفيش نسخ احتياطية', 'No backups have been run yet'),
          description: _t(
            'أول نسخة تشتغل هتظهر هنا بسجلها.',
            'The first run appears here with its log.',
          ),
        )
      else ...[
        CpTable(
          columns: [
            CpColumn(_t('بدأت', 'Started'), flex: 3),
            CpColumn(_t('النوع', 'Type'), flex: 2),
            CpColumn(_t('الحالة', 'Status'), flex: 2),
            CpColumn(_t('الحجم', 'Size'), flex: 2),
            const CpColumn('', flex: 3),
            const CpColumn('', flex: 4),
          ],
          rows: [
            for (final run in _runs) _runRow(run),
          ],
          subRows: {
            for (var index = 0; index < _runs.length; index++)
              if ((_runs[index].message ?? '').isNotEmpty)
                index: Text(
                  _runs[index].message!,
                  style: const TextStyle(color: DesktopTokens.meta, fontSize: 12, height: 1.5),
                ),
          },
        ),

      ],
    ],
  );

  List<Widget> _runRow(_BackupRun run) {
    final restoring = _restoring == run.id;
    return [
      CpCell(cpWhen(run.startedAt, _arabic)),
      CpCell(run.runType, muted: true),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: CpTag(
          run.status,
          tone: run.status == 'succeeded'
              ? CpTone.success
              : (run.status == 'failed' ? CpTone.danger : CpTone.neutral),
        ),
      ),
      CpCell(cpSize(run.sizeBytes), ltr: true),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CpCell(cpWhen(run.finishedAt, _arabic), muted: true),
          const SizedBox(height: 3),
          CpCell(
            run.bySchedule ? _t('الجدول', 'Schedule') : '#${run.id}',
            muted: true,
          ),
        ],
      ),
      if (!restoring)
        Row(
          children: [
            if (run.restorable)
              CpButton(
                _t('استعادة...', 'Restore...'),
                compact: true,
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _restoring = run.id;
                        _validated = false;
                        _confirm.clear();
                      }),
              ),
            const SizedBox(width: 6),
            IconButton(
              tooltip: _t('حذف هذه النسخة الاحتياطية', 'Delete this backup'),
              iconSize: 16,
              color: DesktopTokens.danger,
              onPressed: _busy ? null : () => _delete(run),
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        )
      else if (!_validated)
        Row(
          children: [
            CpButton(
              '1. Validate',
              compact: true,
              onPressed: _busy ? null : () => _validate(run),
            ),
            const SizedBox(width: 6),
            CpButton(
              _t('إلغاء', 'Cancel'),
              compact: true,
              onPressed: () => setState(() {
                _restoring = null;
                _validated = false;
              }),
            ),
          ],
        )
      else
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: _t('تم التحقق. اكتب ', 'Validated. Type '),
                    style: const TextStyle(color: DesktopTokens.secondary, fontSize: 12),
                  ),
                  TextSpan(
                    text: 'RESTORE ${run.id}',
                    style: const TextStyle(
                      color: DesktopTokens.ink,
                      fontSize: 12,
                      fontFamily: 'monospace',
                    ),
                  ),
                  TextSpan(
                    text: _t(' للتأكيد.', ' to confirm.'),
                    style: const TextStyle(color: DesktopTokens.secondary, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            CpInput(
              controller: _confirm,
              hint: 'RESTORE ${run.id}',
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                CpButton(
                  '2. Restore (destructive)',
                  compact: true,
                  primary: true,
                  onPressed: _busy || _confirm.text.trim() != 'RESTORE ${run.id}'
                      ? null
                      : () => _restore(run),
                ),
                const SizedBox(width: 6),
                CpButton(
                  _t('إلغاء', 'Cancel'),
                  compact: true,
                  onPressed: () => setState(() {
                    _restoring = null;
                    _validated = false;
                  }),
                ),
              ],
            ),
          ],
        ),
    ];
  }

  Widget _dangerCard() {
    final phrase = _t('حذف جميع البيانات', 'DELETE ALL DATA');
    final matches = _wipeConfirm.text.trim() == phrase;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: BoxDecoration(
        color: DesktopTokens.column,
        border: Border.all(color: DesktopTokens.danger.withValues(alpha: 0.75)),
        borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _t('منطقة الخطر', 'Danger zone'),
            style: const TextStyle(
              color: DesktopTokens.accent,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              fontVariations: [FontVariation.weight(700)],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _t('إعادة ضبط المصنع', 'Factory reset'),
            style: const TextStyle(
              color: DesktopTokens.ink,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              fontVariations: [FontVariation.weight(800)],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _t(
              'هذا محو كامل وغير مقيّد بنطاق — لا يقتصر على العملاء أو المشاريع أو الموظفين.',
              'This is a full, unscoped wipe — not limited to clients, projects, or employees.',
            ),
            style: const TextStyle(
              color: DesktopTokens.ink,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _t(
              'يمحو هذا الإجراء نهائيًا كل عميل ومشروع ومهمة وموظف ومستخدم ودور وصلاحية وإعداد وسجل تدقيق في '
                  'النظام — كل شيء، دون طريقة للتراجع إلا بنسخة احتياطية من قاعدة البيانات تم إنشاؤها مسبقًا. '
                  'يُعاد إنشاء حساب تسجيل دخولك أنت كمالك/مسؤول فني فقط بعد ذلك (بنفس البريد الإلكتروني وكلمة '
                  'المرور)، حتى تتمكن من تسجيل الدخول من جديد والبدء من الصفر. تُحاول أولًا نسخة احتياطية '
                  'احترازية، لكن إعادة الضبط تستمر حتى لو فشلت تلك النسخة الاحتياطية — اقرأ الرسالة المعروضة بعد '
                  'إعادة الضبط للتأكد من نجاحها فعليًا قبل الاعتماد عليها.',
              'It permanently erases every client, project, task, employee, user, role, permission, setting, and '
                  'audit record in the system — everything, with no way back except a database backup made '
                  'beforehand. Only your own Owner/technical-administrator login is re-created afterward (same '
                  'email and password), so you can sign back in and start fresh. A safety backup is attempted '
                  'first, but the reset proceeds even if that backup fails — read the message shown after '
                  'resetting to confirm it actually succeeded before you rely on it.',
            ),
            style: const TextStyle(color: DesktopTokens.secondary, fontSize: 13, height: 1.65),
          ),
          if (_confirmingWipe) ...[
            const SizedBox(height: 12),
            Text(
              _t(
                'يؤدي هذا إلى محو قاعدة البيانات بأكملها، وليس فقط بيانات الأعمال، ولا يمكن التراجع عنه.',
                'This wipes the ENTIRE database, not just business data, and cannot be undone.',
              ),
              style: const TextStyle(
                color: DesktopTokens.danger,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: _t('اكتب ', 'Type '),
                    style: const TextStyle(color: DesktopTokens.secondary, fontSize: 12.5),
                  ),
                  TextSpan(
                    text: phrase,
                    style: const TextStyle(color: DesktopTokens.ink, fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  TextSpan(
                    text: _t(' للتأكيد.', ' to confirm.'),
                    style: const TextStyle(color: DesktopTokens.secondary, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            CpInput(
              controller: _wipeConfirm,
              hint: phrase,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                CpButton(
                  _t('تأكيد المسح الكامل — لا يمكن التراجع عنه', 'Confirm full wipe — cannot be undone'),
                  compact: true,
                  primary: true,
                  onPressed: _busy || !matches ? null : _wipe,
                ),
                const SizedBox(width: 8),
                CpButton(
                  _t('إلغاء', 'Cancel'),
                  compact: true,
                  onPressed: () => setState(() {
                    _confirmingWipe = false;
                    _wipeConfirm.clear();
                  }),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 12),
            Row(
              children: [
                CpButton(
                  _t('محو النظام بأكمله...', 'Wipe the entire system...'),
                  compact: true,
                  onPressed: () => setState(() => _confirmingWipe = true),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  final TextEditingController _timeController = TextEditingController();
}

class _BackupRun {
  const _BackupRun({
    required this.id,
    required this.runType,
    required this.status,
    required this.sizeBytes,
    required this.startedAt,
    required this.finishedAt,
    required this.message,
    required this.bySchedule,
  });

  final int id;
  final String runType;
  final String status;
  final int sizeBytes;
  final String? startedAt;
  final String? finishedAt;
  final String? message;
  final bool bySchedule;

  /// Only a succeeded run with a real file can be restored; the web offers the
  /// button on those rows alone.
  bool get restorable => status == 'succeeded' && sizeBytes > 0;

  factory _BackupRun.fromJson(Map<String, dynamic> row) => _BackupRun(
    id: cpInt(cpField(row, const ['id', 'run_id', 'backup_run_id'])),
    runType: cpStr(cpField(row, const ['run_type', 'runType', 'type']), '—'),
    status: cpStr(cpField(row, const ['status']), '—'),
    sizeBytes: cpInt(
      cpField(row, const ['size_bytes', 'file_size_bytes', 'sizeBytes', 'fileSizeBytes']),
    ),
    startedAt: cpStrOrNull(cpField(row, const ['started_at', 'startedAt', 'created_at'])),
    finishedAt: cpStrOrNull(cpField(row, const ['finished_at', 'completed_at', 'finishedAt'])),
    message: cpStrOrNull(cpField(row, const ['message', 'error_message', 'detail'])),
    bySchedule:
        cpStr(cpField(row, const ['trigger', 'triggered_by', 'run_trigger'])).toLowerCase() ==
        'schedule',
  );
}

class _Schedule {
  const _Schedule({
    this.frequency = 'daily',
    this.runTime = '23:00:00',
    this.enabled = true,
    this.dayOfWeek,
    this.lastRunAt,
    this.updatedAt,
  });

  final String frequency;
  final String runTime;
  final bool enabled;
  final String? dayOfWeek;
  final String? lastRunAt;
  final String? updatedAt;

  factory _Schedule.fromJson(Map<String, dynamic> row) => _Schedule(
    frequency: cpStr(cpField(row, const ['frequency']), 'daily'),
    runTime: cpStr(cpField(row, const ['run_time_utc', 'run_time', 'runTimeUtc']), '23:00:00'),
    enabled: cpBool(cpField(row, const ['is_enabled', 'enabled']), true),
    dayOfWeek: cpStrOrNull(cpField(row, const ['day_of_week', 'dayOfWeek'])),
    lastRunAt: cpStrOrNull(cpField(row, const ['last_run_at', 'lastRunAt'])),
    updatedAt: cpStrOrNull(cpField(row, const ['updated_at', 'updatedAt'])),
  );

  _Schedule copyWith({String? frequency, String? runTime, bool? enabled}) => _Schedule(
    frequency: frequency ?? this.frequency,
    runTime: runTime ?? this.runTime,
    enabled: enabled ?? this.enabled,
    dayOfWeek: dayOfWeek,
    lastRunAt: lastRunAt,
    updatedAt: updatedAt,
  );
}
