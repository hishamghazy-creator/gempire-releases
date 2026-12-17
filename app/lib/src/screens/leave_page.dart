import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../app_state.dart';
import '../leave_balance.dart';
import '../page_api.dart';
import '../rail_titles.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/leave_request.dart';
import '../widgets/status_banner.dart';

/// The leave page: how many days are left, then asking for one, then what was
/// asked for before.
///
/// The balance is the reason this page exists - a person opens it to find out
/// how much leave they have - so it is the first thing drawn and the biggest
/// thing on the screen. It comes from two reads: the annual leave numbers on
/// the person's profile, and the earned days from comp-days. The requests come
/// from sync, like every other write this person made, so the page does not ask
/// the server for them a second time.
///
/// Nothing here computes a balance. `leave_remaining` is the server's own
/// arithmetic; a client that subtracts is a second opinion that will disagree
/// with the web the first time a rule changes.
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
  bool _loading = true;
  bool _failed = false;
  String? _note;

  int? get _userId => widget.userId ?? (widget.app.account?['user_id'] as int?);
  DateTime _now() => (widget.now ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = _userId;
    if (id == null) {
      setState(() {
        _loading = false;
        _failed = true;
        _note = Ar.leaveBalanceNeverRead;
      });
      return;
    }

    // The copy from last time, before the network: a page that can draw
    // yesterday's number with yesterday's date is more use than a spinner.
    final cache = widget.cache;
    if (_balance == null && cache != null) {
      final saved = await cache.read(id);
      if (!mounted) return;
      if (saved != null) setState(() => _balance = saved);
    }

    final profile = await widget.api.get('/hr/profiles/$id');
    if (!mounted) return;
    if (profile.kind != ApiResultKind.ok) {
      setState(() {
        _loading = false;
        _failed = true;
        _note = _balance == null ? Ar.leaveBalanceNeverRead : Ar.leaveBalanceSaved;
      });
      return;
    }

    final comp = await widget.api.get('/hr/comp-days/balance', query: {'user_id': '$id'});
    if (!mounted) return;
    final fresh = LeaveBalance.fromPayloads(
      profile.json,
      comp.kind == ApiResultKind.ok ? comp.json : null,
      fetchedAt: _now(),
    );
    if (fresh == null) {
      setState(() {
        _loading = false;
        _failed = true;
        _note = _balance == null ? Ar.leaveBalanceNeverRead : Ar.leaveBalanceSaved;
      });
      return;
    }

    setState(() {
      _balance = fresh;
      _loading = false;
      _failed = false;
      _note = null;
    });
    await cache?.write(id, fresh);
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final balance = _balance;
    return Scaffold(
      backgroundColor: ErpTheme.bg,
      appBar: AppBar(
        title: Row(
          children: [
            Text(railTitle(app, RailRoutes.leave, Ar.leavePage),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            const SizedBox(width: 16),
            Text(app.online ? Ar.online : Ar.offline,
                style: TextStyle(color: app.online ? ErpTheme.green : ErpTheme.red, fontSize: 12)),
          ],
        ),
        actions: [
          IconButton(tooltip: Ar.refresh, onPressed: _load, icon: const Icon(Icons.refresh, size: 19)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
        children: [
          if (_failed && _note != null) StatusBanner(text: _note!, color: ErpTheme.amber),
          if (balance == null && _loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator(color: ErpTheme.gold)),
            ),
          if (balance != null) ...[
            _BalanceCard(balance: balance),
            const SizedBox(height: 12),
            _EarnedCard(balance: balance),
            const SizedBox(height: 20),
            const Text(Ar.leaveAsk,
                style: TextStyle(color: ErpTheme.text, fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            LeaveRequestPanel(
              app: app,
              submitLabel: Ar.sendLeaveRequest,
              showRequests: false,
            ),
            const SizedBox(height: 18),
            const Text(Ar.leaveMyRequests,
                style: TextStyle(color: ErpTheme.text, fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            if (app.leaveRequests.isEmpty && app.leaves.isEmpty)
              Text(Ar.leaveNone, style: const TextStyle(color: ErpTheme.dim, fontSize: 12.5))
            else ...[
              for (final op in app.leaveRequests) LeaveRow(op: op),
              for (final row in app.leaves) ServerLeaveRow(row: row),
            ],
          ],
        ],
      ),
    );
  }
}

/// The number the person came for: how much leave is left, out of how much,
/// for which year, and when this PC read it.
class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.balance});
  final LeaveBalance balance;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ErpTheme.card,
        border: Border.all(color: ErpTheme.line),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('${Ar.leaveBalanceLabel}: ',
                  style: const TextStyle(color: ErpTheme.text, fontSize: 13.5)),
              Text('${balance.remaining} / ${balance.allowance}',
                  style: const TextStyle(color: ErpTheme.gold, fontSize: 20, fontWeight: FontWeight.w700)),
              const Spacer(),
              // The marker sits on the number's own line, not at the foot of the
              // card: a person reading 15 / 15 has to be able to see whether it
              // is today's or last week's without looking for it.
              Text('${Ar.leaveAsOf}: ${arDate(balance.fetchedAt.toIso8601String())} ${arTime(balance.fetchedAt)}',
                  style: const TextStyle(color: ErpTheme.dim, fontSize: 11)),
            ],
          ),
          const SizedBox(height: 6),
          Text('${arDate(balance.yearStart)} - ${arDate(balance.yearEnd)}',
              style: const TextStyle(color: ErpTheme.dim, fontSize: 12)),
          if (balance.inProbation && balance.probationEnd != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: ErpTheme.gold.withValues(alpha: 0.14),
                    border: Border.all(color: ErpTheme.gold.withValues(alpha: 0.5)),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text('${Ar.leaveTrialChip} ${arDate(balance.probationEnd)}',
                      style: const TextStyle(color: ErpTheme.gold, fontSize: 11.5)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(Ar.leaveTrialRule, style: const TextStyle(color: ErpTheme.dim, fontSize: 12)),
          ],
        ],
      ),
    );
  }
}

/// Earned days: the days that were added for working a Friday or a holiday.
/// Unknown is drawn as unknown, not as zero.
class _EarnedCard extends StatelessWidget {
  const _EarnedCard({required this.balance});
  final LeaveBalance balance;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ErpTheme.card,
        border: Border.all(color: ErpTheme.line),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('${Ar.leaveEarnedLabel}: ',
                  style: const TextStyle(color: ErpTheme.text, fontSize: 13.5)),
              Text(balance.earned == null ? '—' : '${balance.earned}',
                  style: const TextStyle(color: ErpTheme.gold, fontSize: 18, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 6),
          Text(balance.earned == null ? Ar.leaveEarnedUnknown : Ar.leaveEarnedRule,
              style: const TextStyle(color: ErpTheme.dim, fontSize: 12)),
        ],
      ),
    );
  }
}
