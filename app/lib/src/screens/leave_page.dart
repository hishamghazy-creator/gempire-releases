// Keep Material aligned with the application dependency.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../app_state.dart';
import '../design/desktop_tokens.dart';
import '../leave_balance.dart';
import '../page_api.dart';
import '../rail_titles.dart';
import '../strings.dart';
import '../widgets/leave_request.dart';
import 'finance/finance_widgets.dart';
import 'hr/hr_data.dart';
import 'offline/offline_copy.dart';
import 'offline/offline_notice.dart';
import 'hr/hr_widgets.dart';

/// Leave, drawn the way the web draws it.
///
/// The web's page is a rule line, a notice when the person has no HR file yet,
/// then one card per request: the range, the state, the days and the number,
/// and the moment it was sent. Asking for leave is a panel under the same
/// heading rather than a dialog, so the rule the page states and the form that
/// follows it are read together.
///
/// The balance is still the reason a person opens this page, so it keeps the
/// first panel - but it is drawn as one line of the same family as the rest of
/// the section, not as a second, larger product.
class LeavePage extends StatefulWidget {
  const LeavePage({
    super.key,
    required this.app,
    required this.api,
    this.cache,
    this.userId,
    this.now,
  });

  final AppState app;
  final PageApi api;

  /// Where the last successful read is kept. Null in a test that does not care
  /// about the offline copy.
  final LeaveBalanceStore? cache;

  /// Defaults to the person who is signed in. A manager reading someone else's
  /// balance is a separate question and is not enabled here.
  final int? userId;

  /// The clock, injectable so a test can pin the "as of" line.
  final DateTime Function()? now;

  @override
  State<LeavePage> createState() => _LeavePageState();
}

class _LeavePageState extends State<LeavePage> {
  LeaveBalance? _balance;
  List<LeaveEntry> _requests = const [];
  bool _loading = true;

  /// True when the request list was never asked. The balance and the server's
  /// list are not types this PC carries, so an empty list here is not "no
  /// requests": it is a page that has nothing to show.
  bool _offline = false;
  bool _noProfile = false;
  String? _note;

  int? get _userId => widget.userId ?? (widget.app.account?['user_id'] as int?);

  DateTime _now() => (widget.now ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final id = _userId;
    setState(() => _loading = true);

    // The copy from last time, before the network: a page that can draw
    // yesterday's number with yesterday's date is more use than a spinner.
    final cache = widget.cache;
    if (_balance == null && cache != null && id != null) {
      final saved = await cache.read(id);
      if (!mounted) return;
      if (saved != null) setState(() => _balance = saved);
    }

    final requests = await widget.api.get('/hr/leave');
    if (!mounted) return;
    _offline = requests.kind == ApiResultKind.offline;
    if (requests.ok && requests.list != null) {
      setState(() {
        _requests = [
          for (final row in requests.list!) LeaveEntry.fromJson(row),
        ];
      });
    }

    if (id == null) {
      setState(() {
        _loading = false;
        _note = Ar.leaveBalanceNeverRead;
      });
      return;
    }

    final profile = await widget.api.get('/hr/profiles/$id');
    if (!mounted) return;
    if (profile.kind == ApiResultKind.notFound) {
      setState(() {
        _loading = false;
        _noProfile = true;
        _note = null;
      });
      return;
    }
    if (profile.kind != ApiResultKind.ok) {
      setState(() {
        _loading = false;
        _note = _balance == null
            ? Ar.leaveBalanceNeverRead
            : Ar.leaveBalanceSaved;
      });
      return;
    }

    final comp = await widget.api.get(
      '/hr/comp-days/balance',
      query: {'user_id': '$id'},
    );
    if (!mounted) return;
    final fresh = LeaveBalance.fromPayloads(
      profile.json,
      comp.kind == ApiResultKind.ok ? comp.json : null,
      fetchedAt: _now(),
    );
    if (fresh == null) {
      setState(() {
        _loading = false;
        _note = _balance == null
            ? Ar.leaveBalanceNeverRead
            : Ar.leaveBalanceSaved;
      });
      return;
    }

    setState(() {
      _balance = fresh;
      _loading = false;
      _noProfile = false;
      _note = null;
    });
    await cache?.write(id, fresh);
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final balance = _balance;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    String t(String ar, String en) => rtl ? ar : en;

    // The shell mounts a page body without a Material ancestor of its own,
    // and a field without one asserts. The page owns its surface.
    return Material(
      color: DesktopTokens.canvas,
      child: FinancePageBody(
      eyebrow: t('الأفراد', 'People'),
      title: railTitle(app, RailRoutes.leave, Ar.leavePage),
      description: t(
        'اطلب قبلها بيوم على الأقل. منسقة العمليات أو المالك هما اللي يقرروا. الجمعة مش بتتحسب.',
        'Ask at least a day ahead. The operations coordinator or the owner decide. Fridays are not counted.',
      ),
      refreshLabel: t('تحديث', 'Refresh'),
      onRefresh: () => unawaited(_load()),
      descriptionLines: 2,
      children: [
        if (_note != null) ...[
          HrStrip(
            text: _note!,
            color: DesktopTokens.warning,
            icon: Icons.info_outline,
          ),
          const SizedBox(height: DesktopTokens.space20),
        ],
        if (_noProfile) ...[
          HrPanel(
            child: HrNote(
              t(
                'لسه مفيش ملف موارد بشرية ليك. اطلب من منسقة العمليات تضيف تاريخ تعيينك.',
                'There is no HR file for you yet. Ask the operations coordinator to add your hire date.',
              ),
              size: 14,
            ),
          ),
          const SizedBox(height: DesktopTokens.space32),
        ],
        if (balance != null) ...[
          HrPanel(
            title: Ar.leaveBalanceLabel,
            trailing: Text(
              '${Ar.leaveAsOf}: ${arDate(balance.fetchedAt.toIso8601String())} ${arTime(balance.fetchedAt)}',
              style: const TextStyle(color: DesktopTokens.meta, fontSize: 12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${balance.remaining}',
                            style: const TextStyle(
                              color: DesktopTokens.accent,
                              fontSize: 34,
                              fontWeight: FontWeight.w700,
                              height: 1.1,
                            ),
                          ),
                          TextSpan(
                            text: ' / ${balance.allowance}',
                            style: const TextStyle(
                              color: DesktopTokens.meta,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${Ar.leaveEarnedLabel}: ',
                          style: const TextStyle(
                            color: DesktopTokens.secondary,
                            fontSize: 13.5,
                          ),
                        ),
                        Text(
                          '${balance.earned ?? '—'}',
                          style: const TextStyle(
                            color: DesktopTokens.accent,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                HrNote(
                  '${arDate(balance.yearStart)} - ${arDate(balance.yearEnd)}',
                ),
                if (balance.inProbation && balance.probationEnd != null) ...[
                  const SizedBox(height: DesktopTokens.space12),
                  HrStrip(
                    text: '${Ar.leaveTrialChip} ${arDate(balance.probationEnd)}',
                    color: DesktopTokens.accent,
                  ),
                  const SizedBox(height: DesktopTokens.space8),
                  HrNote(Ar.leaveTrialRule),
                ],
              ],
            ),
          ),
          const SizedBox(height: DesktopTokens.space32),
        ],
        if (_loading && balance == null && !_noProfile)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: CircularProgressIndicator(color: DesktopTokens.accent),
            ),
          ),
        HrPanel(
          child: LeaveRequestPanel(
            app: app,
            submitLabel: Ar.sendLeaveRequest,
            showRequests: false,
          ),
        ),
        const SizedBox(height: DesktopTokens.space32),
        HrSectionHeading(
          t('طلباتي', 'My requests'),
          // A count of zero is a claim about the server's list, which with no
          // line was never read.
          trailing: _offline
              ? null
              : Text(
                  '${_requests.length}',
                  style: const TextStyle(
                    color: DesktopTokens.meta,
                    fontSize: 13,
                  ),
                ),
        ),
        if (_offline &&
            _requests.isEmpty &&
            app.leaveRequests.isEmpty &&
            app.leaves.isEmpty)
          // The requests this PC queued are still drawn below; what is missing
          // is the server's own list, and that is what the sentence names.
          OfflineEmptyBody(arabic: rtl, kind: OfflineClass.notCarried)
        else if (_requests.isEmpty &&
            app.leaveRequests.isEmpty &&
            app.leaves.isEmpty)
          HrPanel(child: HrEmpty(Ar.leaveNone))
        else ...[
          for (final entry in _requests) _LeaveCard(entry: entry, arabic: rtl),
          for (final op in app.leaveRequests) LeaveRow(op: op),
          for (final row in app.leaves) ServerLeaveRow(row: row),
        ],
      ],
      ),
    );
  }
}

/// One request, drawn as the web draws it: the range, the state pill, the days
/// and the request's own number, then when it was sent.
class _LeaveCard extends StatelessWidget {
  const _LeaveCard({required this.entry, required this.arabic});

  final LeaveEntry entry;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    String t(String ar, String en) => arabic ? ar : en;
    final color = switch (entry.status) {
      'approved' => DesktopTokens.success,
      'declined' || 'rejected' => DesktopTokens.danger,
      'cancelled' => DesktopTokens.accent,
      _ => DesktopTokens.warning,
    };
    final label = switch (entry.status) {
      'approved' => Ar.leaveApproved,
      'declined' || 'rejected' => Ar.leaveDeclined,
      'cancelled' => Ar.leaveCancelled,
      _ => Ar.leaveRequested,
    };
    final range = entry.startDate == entry.endDate
        ? hrLongDay(entry.startDate)
        : '${hrLongDay(entry.startDate)} - ${hrLongDay(entry.endDate)}';
    return Padding(
      padding: const EdgeInsets.only(bottom: DesktopTokens.space12),
      child: HrPanel(
        padding: const EdgeInsets.all(DesktopTokens.space20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              range,
              textAlign: TextAlign.start,
              style: const TextStyle(
                color: DesktopTokens.ink,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                height: 1.5,
              ),
            ),
            const SizedBox(height: DesktopTokens.space12),
            HrStrip(text: label, color: color),
            const SizedBox(height: DesktopTokens.space12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                '${entry.days} ${t('يوم', 'days')} · ${hrRef(entry.leaveId)}',
                style: const TextStyle(
                  color: DesktopTokens.secondary,
                  fontSize: 13.5,
                  fontFamilyFallback: ['Roboto'],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                '${t('اتبعت:', 'Sent:')}: ${hrLongDay(entry.requestedAt)}، ${hrClock(entry.requestedAt)}',
                style: const TextStyle(
                  color: DesktopTokens.meta,
                  fontSize: 12.5,
                  fontFamilyFallback: ['Roboto'],
                ),
              ),
            ),
            if (entry.decisionNote != null) ...[
              const SizedBox(height: DesktopTokens.space8),
              HrNote(entry.decisionNote!),
            ],
          ],
        ),
      ),
    );
  }
}
