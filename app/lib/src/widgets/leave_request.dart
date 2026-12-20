import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../app_state.dart';
import '../strings.dart';
import '../theme.dart';

/// A leave request is complete at the moment it is typed, so it is queued
/// like a comment: saved here, sent when the line is back, and the person's
/// own words stay visible if the server refuses it.
class LeaveRequestPanel extends StatefulWidget {
  LeaveRequestPanel({
    super.key,
    required this.app,
    this.submitLabel,
    this.showRequests = true,
  });
  final AppState app;

  /// The page and the dialog say the same thing in different words on purpose:
  /// the dialog's button is إرسال, the page's is his ابعت الطلب. The label is
  /// passed in rather than read from a global so neither surface can change the
  /// other's word by accident.
  /// The button's word. Null means this build's own word for it, in the
  /// language the app is drawing - a default cannot be computed in a const
  /// constructor.
  final String? submitLabel;

  /// The page puts the person's requests under its own heading, with an empty
  /// state; the dialog draws them right under the form. One row rendering, two
  /// arrangements.
  final bool showRequests;

  @override
  State<LeaveRequestPanel> createState() => _LeaveRequestPanelState();
}

class _LeaveRequestPanelState extends State<LeaveRequestPanel> {
  final _start = TextEditingController();
  final _end = TextEditingController();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _start.dispose();
    _end.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final requests = widget.app.leaveRequests;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(En.tr(Ar.requestLeaveTitle, En.requestLeaveTitle), style: TextStyle(color: ErpTheme.dim, fontSize: 11.5)),
        const SizedBox(height: 8),
        // A wrap, not a fixed row: the panel is opened in a 720-wide dialog,
        // and the fields have to fall onto a second line instead of running
        // off the edge of it.
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(width: 185, child: TextField(controller: _start, decoration: InputDecoration(labelText: En.tr(Ar.from, En.from)))),
            SizedBox(width: 185, child: TextField(controller: _end, decoration: InputDecoration(labelText: En.tr(Ar.to, En.to)))),
            SizedBox(
              width: 340,
              child: TextField(
                controller: _reason,
                decoration: InputDecoration(labelText: En.tr(Ar.reason, En.reason), hintText: En.tr(Ar.reasonHint, En.reasonHint)),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                final start = _start.text.trim();
                final end = _end.text.trim().isEmpty ? start : _end.text.trim();
                if (start.isEmpty) return;
                widget.app.requestLeave(startDate: start, endDate: end, reason: _reason.text.trim());
                _start.clear();
                _end.clear();
                _reason.clear();
              },
              child: Text(widget.submitLabel ?? En.tr(Ar.send, En.send)),
            ),
          ],
        ),
        if (widget.showRequests) ...[
          const SizedBox(height: 10),
          for (final r in requests) LeaveRow(op: r),
          // What the server says about them, including the decider's own words,
          // so the person can read the answer offline.
          for (final row in widget.app.leaves) ServerLeaveRow(row: row),
        ],
      ],
    );
  }
}

class LeaveRow extends StatelessWidget {
  const LeaveRow({super.key, required this.op});
  final OutboxOp op;

  @override
  Widget build(BuildContext context) {
    final body = (op.payload['body'] as Map?)?.cast<String, dynamic>() ?? const {};
    final span = '${En.tr(Ar.spanFrom, En.spanFrom)} ${arDate(body['start_date'] as String?)} '
        '${En.tr(Ar.spanTo, En.spanTo)} ${arDate(body['end_date'] as String?)}';
    final reason = (body['reason'] as String?) ?? '';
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
          Text(span, style: const TextStyle(fontSize: 13)),
          if (reason.isNotEmpty) ...[
            const SizedBox(width: 10),
            Expanded(child: Text(reason, style: const TextStyle(color: ErpTheme.dim, fontSize: 12))),
          ] else
            const Spacer(),
          // A refusal keeps the request and says why, in Arabic, from the
          // server's stable code rather than its English sentence.
          if (op.isRefused) ...[
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                arSyncNote(op.lastError),
                style: const TextStyle(color: ErpTheme.red, fontSize: 12),
              ),
            ),
          ],
          SyncBadge(op.state, label: label),
        ],
      ),
    );
  }
}

class ServerLeaveRow extends StatelessWidget {
  const ServerLeaveRow({super.key, required this.row});
  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final status = row['status'] as String?;
    final color = switch (status) {
      'approved' => ErpTheme.green,
      'declined' => ErpTheme.red,
      _ => ErpTheme.amber,
    };
    final note = (row['decision_note'] as String?) ?? '';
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
          Text(
            '${En.tr(Ar.spanFrom, En.spanFrom)} ${arDate(row['start_date'] as String?)} ${En.tr(Ar.spanTo, En.spanTo)} ${arDate(row['end_date'] as String?)}',
            style: const TextStyle(fontSize: 13),
          ),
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
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
            decoration: BoxDecoration(
              border: Border.all(color: color.withValues(alpha: 0.5)),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(arLeaveStatus(status), style: TextStyle(color: color, fontSize: 11.5)),
          ),
        ],
      ),
    );
  }
}
