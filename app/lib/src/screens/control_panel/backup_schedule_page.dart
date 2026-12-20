/// جدولة النسخ الاحتياطي, the web's `/control-panel/backup-schedule` page.
///
/// One sheet and one line: when the system takes its backup, whether the
/// schedule is running, and the note that the schedule is changed on the
/// backups page. The page itself changes nothing - the web's own sheet has no
/// controls either.
library;

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../../shell/desktop_shell.dart';
import 'control_panel_kit.dart';

class ControlPanelBackupSchedulePage extends StatefulWidget {
  const ControlPanelBackupSchedulePage({super.key, required this.api});

  final PageApi api;

  @override
  State<ControlPanelBackupSchedulePage> createState() =>
      _ControlPanelBackupSchedulePageState();
}

class _ControlPanelBackupSchedulePageState extends State<ControlPanelBackupSchedulePage> {
  Map<String, dynamic> _schedule = const {};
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
    final result = await widget.api.get('/backup/schedule');
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.kind == ApiResultKind.ok) {
        _schedule = cpMap(result.json) ?? const {};
        _note = null;
      } else {
        _note = switch (result.kind) {
          ApiResultKind.offline => _t(
            'مفيش اتصال. الصفحة دي بتقرا من السيرفر.',
            'No connection. This page reads from the server.',
          ),
          _ => _t(
            'مقدرناش نقرا جدولة النسخ الاحتياطي.',
            "Couldn't load the backup schedule",
          ),
        };
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final frequency = cpStr(cpField(_schedule, const ['frequency']), '—');
    final day = cpStr(cpField(_schedule, const ['day_of_week', 'dayOfWeek']), '—');
    final time = cpClock(cpField(_schedule, const ['run_time_utc', 'run_time', 'runTimeUtc']));
    final enabled = cpBool(cpField(_schedule, const ['is_enabled', 'enabled']));
    final lastRun = cpWhen(cpField(_schedule, const ['last_run_at', 'lastRunAt']), _arabic);
    final updated = cpWhen(cpField(_schedule, const ['updated_at', 'updatedAt']), _arabic);

    return CpPage(
      eyebrow: _t('لوحة التحكم', 'Control Panel'),
      title: _t('جدولة النسخ الاحتياطي', 'Backup schedule'),
      subtitle: _t(
        'النظام بياخد النسخة الاحتياطية امتى، والجدولة شغالة ولا لأ.',
        'When the system takes its backup, and whether the schedule is running.',
      ),
      actions: [
        CpButton(
          _t('النسخ الاحتياطي والاسترجاع', 'Backup & Recovery'),
          onPressed: () => ShellNavigator.maybeOf(context)?.open('/control-panel/backup'),
        ),
        CpButton(_t('تحديث', 'Refresh'), onPressed: _loading ? null : _load),
      ],
      children: [
        if (_note != null) CpNote(_note!),
        CpSurface(
          children: [
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Center(child: CircularProgressIndicator(color: DesktopTokens.accent)),
              )
            else
              CpKeyValueSheet(
                rows: [
                  (label: _t('التكرار', 'Frequency'), value: frequency),
                  (label: _t('اليوم', 'Day'), value: day),
                  (label: _t('الوقت', 'Time'), value: time),
                  (label: _t('شغالة', 'Running'), value: enabled ? _t('نعم', 'Yes') : _t('لا', 'No')),
                  (label: _t('آخر تشغيل', 'Last run'), value: lastRun),
                  (label: _t('آخر تعديل', 'Last changed'), value: updated),
                ],
              ),
            const SizedBox(height: 10),
            Text(
              _t(
                'الجدولة بتتغير من صفحة النسخ الاحتياطي والاسترجاع.',
                'The schedule is changed on the backups and recovery page.',
              ),
              style: const TextStyle(color: DesktopTokens.meta, fontSize: 12, height: 1.5),
            ),
          ],
        ),
      ],
    );
  }
}
