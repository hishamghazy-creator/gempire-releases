import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../app_state.dart';
import '../rail_titles.dart';
import '../strings.dart';
import '../theme.dart';

/// Attendance, told honestly.
///
/// The punch is the one write that cannot be queued: it only means something
/// from the office network. So the button says that before it is pressed, and
/// the way out when the line was down is a correction request that a
/// coordinator decides. Nothing here pretends a punch landed.
class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key, required this.app, this.onBack});
  final AppState app;
  final VoidCallback? onBack;

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  final _date = TextEditingController();
  final _in = TextEditingController();
  final _out = TextEditingController();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _date.dispose();
    _in.dispose();
    _out.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    return Scaffold(
      backgroundColor: ErpTheme.bg,
      appBar: AppBar(
        title: Row(
          children: [
            Text(railTitle(app, RailRoutes.attendance, Ar.attendance),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            const SizedBox(width: 16),
            _Pill(text: app.online ? Ar.online : Ar.offline, color: app.online ? ErpTheme.green : ErpTheme.red),
          ],
        ),
        actions: [
          IconButton(
            tooltip: Ar.backToList,
            onPressed: widget.onBack ?? () {
              // The flag that puts this screen in front is cleared here too, or
              // the back button leaves the person looking at the same screen.
              app.attendanceView = false;
              app.showList();
            },
            icon: const Icon(Icons.arrow_back, size: 19),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
        children: [
          // The sentence that keeps the offline story honest. Impossible to
          // miss on purpose: full width, bordered, at the top of the screen.
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: ErpTheme.amber.withValues(alpha: 0.08),
              border: Border.all(color: ErpTheme.amber.withValues(alpha: 0.55)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.wifi_off, size: 18, color: ErpTheme.amber),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    Ar.punchNeedsOffice,
                    style: TextStyle(color: ErpTheme.amber, fontSize: 13, height: 1.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              ElevatedButton.icon(
                onPressed: app.online ? () => app.punch(checkIn: true) : null,
                icon: const Icon(Icons.login, size: 17),
                label: const Text(Ar.punchIn),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: app.online ? null : ErpTheme.dim,
                  side: BorderSide(color: app.online ? ErpTheme.line : ErpTheme.line.withValues(alpha: 0.5)),
                ),
                onPressed: app.online ? () => app.punch(checkIn: false) : null,
                icon: const Icon(Icons.logout, size: 17),
                label: const Text(Ar.punchOut),
              ),
              const SizedBox(width: 14),
              if (app.punchMessage == 'punch-ok')
                const Text(Ar.punchDone, style: TextStyle(color: ErpTheme.green, fontSize: 12.5)),
              if (app.error != null)
                Flexible(child: Text(arAppMessage(app.error), style: const TextStyle(color: ErpTheme.red, fontSize: 12))),
            ],
          ),
          const SizedBox(height: 26),
          const Text(Ar.correctionTitle, style: TextStyle(color: ErpTheme.dim, fontSize: 11.5)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(width: 205, child: TextField(controller: _date, decoration: const InputDecoration(labelText: Ar.workDate))),
              SizedBox(width: 150, child: TextField(controller: _in, decoration: const InputDecoration(labelText: Ar.checkInAt))),
              SizedBox(width: 150, child: TextField(controller: _out, decoration: const InputDecoration(labelText: Ar.checkOutAt))),
              SizedBox(
                width: 300,
                child: TextField(
                  controller: _reason,
                  decoration: const InputDecoration(labelText: Ar.correctionReason, hintText: Ar.reasonHint),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  final day = _date.text.trim();
                  final reason = _reason.text.trim();
                  if (day.isEmpty || reason.isEmpty) return;
                  app.requestCorrection(
                    workDate: day,
                    checkInAt: _in.text.trim().isEmpty ? null : '${day}T${_in.text.trim()}',
                    checkOutAt: _out.text.trim().isEmpty ? null : '${day}T${_out.text.trim()}',
                    reason: reason,
                  );
                  _date.clear();
                  _in.clear();
                  _out.clear();
                  _reason.clear();
                },
                child: const Text(Ar.sendCorrection),
              ),
            ],
          ),
          const SizedBox(height: 26),
          const Text(Ar.myCorrections, style: TextStyle(color: ErpTheme.dim, fontSize: 11.5)),
          const SizedBox(height: 8),
          if (app.queuedCorrections.isEmpty && app.corrections.isEmpty)
            const Text(Ar.noCorrections, style: TextStyle(color: ErpTheme.dim, fontSize: 12.5)),
          for (final op in app.queuedCorrections) _QueuedCorrection(op: op),
          for (final row in app.corrections) _ServerCorrection(row: row),
        ],
      ),
    );
  }
}

class _QueuedCorrection extends StatelessWidget {
  const _QueuedCorrection({required this.op});
  final OutboxOp op;

  @override
  Widget build(BuildContext context) {
    final body = (op.payload['body'] as Map?)?.cast<String, dynamic>() ?? const {};
    final label = switch (op.state) {
      'applied' || 'duplicate' => Ar.sent,
      'conflict' => Ar.conflict,
      'rejected' => Ar.refused,
      _ => Ar.waiting,
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: ErpTheme.card,
        border: Border.all(color: op.isRefused ? ErpTheme.red.withValues(alpha: 0.5) : ErpTheme.line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Text(arDate(body['work_date'] as String?), style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 10),
          Expanded(child: Text((body['reason'] as String?) ?? '', style: const TextStyle(color: ErpTheme.dim, fontSize: 12))),
          if (op.isRefused) ...[
            const SizedBox(width: 10),
            Flexible(
              child: Text(arSyncNote(op.lastError), style: const TextStyle(color: ErpTheme.red, fontSize: 12)),
            ),
          ],
          const SizedBox(width: 10),
          _Pill(text: label, color: op.isRefused ? ErpTheme.red : ErpTheme.amber),
        ],
      ),
    );
  }
}

class _ServerCorrection extends StatelessWidget {
  const _ServerCorrection({required this.row});
  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final status = row['status'] as String?;
    final color = switch (status) {
      'approved' => ErpTheme.green,
      'rejected' => ErpTheme.red,
      _ => ErpTheme.amber,
    };
    final note = (row['decide_note'] as String?) ?? '';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: ErpTheme.card,
        border: Border.all(color: ErpTheme.line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Text(arDate(row['work_date'] as String?), style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              (row['reason'] as String?) ?? '',
              style: const TextStyle(color: ErpTheme.dim, fontSize: 12),
            ),
          ),
          if (note.isNotEmpty) ...[
            Flexible(child: Text(note, style: const TextStyle(color: ErpTheme.dim, fontSize: 12))),
            const SizedBox(width: 10),
          ],
          _Pill(text: arCorrectionStatus(status), color: color),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        decoration: BoxDecoration(
          border: Border.all(color: color.withValues(alpha: 0.5)),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text, style: TextStyle(color: color, fontSize: 11.5)),
      );
}
