import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../app_state.dart';
import '../strings.dart';
import '../theme.dart';

/// The task card: what the work is, the actions that are safe to queue, and
/// one thing that is not queueable at all, said plainly before a file is
/// picked rather than after an upload fails.
class TaskCardScreen extends StatefulWidget {
  const TaskCardScreen({super.key, required this.app, required this.task});
  final AppState app;
  final TaskRow task;

  @override
  State<TaskCardScreen> createState() => _TaskCardScreenState();
}

class _TaskCardScreenState extends State<TaskCardScreen> {
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.app,
      builder: (context, _) {
        final task = widget.app.taskById(widget.task.taskId) ?? widget.task;
        final comments = widget.app.commentsFor(task.taskId);
        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                Text('${Ar.task} #${task.taskId}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(width: 12),
                SyncBadge(task.syncState),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Center(
                  child: Text(
                    widget.app.lastSync == null
                        ? Ar.neverSynced
                        : '${Ar.lastSynced} ${arTime(widget.app.lastSync!)}',
                    style: const TextStyle(color: ErpTheme.dim, fontSize: 11.5),
                  ),
                ),
              ),
              IconButton(
                tooltip: Ar.syncNow,
                onPressed: widget.app.busy ? null : () => widget.app.syncNow(),
                icon: widget.app.busy
                    ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.sync, size: 18),
              ),
              IconButton(
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.close, size: 19),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
            children: [
              Text(task.title ?? '', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text(task.description ?? '', style: const TextStyle(color: ErpTheme.dim, fontSize: 13.5)),
              const SizedBox(height: 14),
              Row(
                children: [
                  _Chip(text: arStatus(task.status), color: ErpTheme.text),
                  const SizedBox(width: 8),
                  if ((task.dueDate ?? '').isNotEmpty)
                    _Chip(text: '${Ar.due} ${arDate(task.dueDate)}', color: ErpTheme.dim),
                  const Spacer(),
                  OutlinedButton(
                    onPressed: () => _edit(context),
                    child: const Text(Ar.editTitleStatus),
                  ),
                ],
              ),
              if (task.syncNote != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(arSyncNote(task.syncNote), style: const TextStyle(color: ErpTheme.red, fontSize: 12.5)),
                ),
              if (widget.app.queuedWritesFor(task.taskId).where((op) => op.entityType != 'task_comment').isNotEmpty) ...[
                const SizedBox(height: 22),
                const Text(Ar.queuedWrites,
                    style: TextStyle(color: ErpTheme.dim, fontSize: 11.5, letterSpacing: 0.8)),
                const SizedBox(height: 8),
                for (final op in widget.app.queuedWritesFor(task.taskId).where((op) => op.entityType != 'task_comment'))
                  _QueuedWrite(op: op),
              ],
              const SizedBox(height: 26),
              const Text(Ar.comments, style: TextStyle(color: ErpTheme.dim, fontSize: 11.5, letterSpacing: 0.8)),
              const SizedBox(height: 8),
              for (final c in comments) _CommentRow(op: c),
              if (comments.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(Ar.noComments, style: TextStyle(color: ErpTheme.dim, fontSize: 12.5)),
                ),
              const SizedBox(height: 10),
              TextField(
                controller: _comment,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: Ar.writeComment,
                  hintText: Ar.commentHint,
                ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: ElevatedButton(
                  onPressed: () {
                    final text = _comment.text.trim();
                    if (text.isEmpty) return;
                    widget.app.addComment(task.taskId, text);
                    _comment.clear();
                  },
                  child: const Text(Ar.saveComment),
                ),
              ),
              const SizedBox(height: 26),
              const Text(Ar.files, style: TextStyle(color: ErpTheme.dim, fontSize: 11.5, letterSpacing: 0.8)),
              const SizedBox(height: 8),
              _AttachControl(online: widget.app.online),
            ],
          ),
        );
      },
    );
  }

  Future<void> _edit(BuildContext context) async {
    final title = TextEditingController(text: widget.task.title ?? '');
    final current = widget.task.status ?? 'Task';
    final allowed = widget.app.allowedStatuses(current);
    var status = current;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: ErpTheme.card,
        title: const Text(Ar.editCard, style: TextStyle(fontSize: 15)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: title, decoration: const InputDecoration(labelText: Ar.title)),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: status,
              decoration: const InputDecoration(labelText: Ar.status),
              items: [
                for (final st in [current, ...allowed.where((s) => s != current)])
                  DropdownMenuItem(value: st, child: Text(arStatus(st), style: const TextStyle(fontSize: 13))),
              ],
              onChanged: (value) => status = value ?? status,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text(Ar.cancel)),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              widget.app.editTask(widget.task.taskId, title: title.text.trim(), status: status);
            },
            child: const Text(Ar.save),
          ),
        ],
      ),
    );
    title.dispose();
  }
}

/// An upload is binary and cannot be replayed honestly later, so it is not
/// queued. Offline the control says so before a file is picked: no file
/// chooser opens, so no chosen file can vanish.
class _AttachControl extends StatelessWidget {
  const _AttachControl({required this.online});
  final bool online;

  @override
  Widget build(BuildContext context) {
    if (online) {
      return Row(
        children: [
          OutlinedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.attach_file, size: 16),
            label: const Text(Ar.attach),
          ),
          const SizedBox(width: 10),
          const Text(Ar.attachOnlineNote,
              style: TextStyle(color: ErpTheme.dim, fontSize: 11.5)),
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: ErpTheme.amber.withValues(alpha: 0.45)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_outlined, size: 17, color: ErpTheme.amber),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              Ar.attachOffline,
              style: TextStyle(color: ErpTheme.amber, fontSize: 12.5),
            ),
          ),
          TextButton(onPressed: null, child: const Text(Ar.attach)),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.color});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(border: Border.all(color: ErpTheme.line), borderRadius: BorderRadius.circular(6)),
        child: Text(text, style: TextStyle(color: color, fontSize: 12)),
      );
}

class _CommentRow extends StatelessWidget {
  const _CommentRow({required this.op});
  final OutboxOp op;
  @override
  Widget build(BuildContext context) {
    final text = (op.payload['body'] as Map?)?['text'] as String? ?? '';
    final refused = op.isRefused;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: ErpTheme.card,
        border: Border.all(color: refused ? ErpTheme.red.withValues(alpha: 0.5) : ErpTheme.line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 5),
          Row(
            children: [
              SyncBadge(refused ? op.state : 'pending',
                  label: refused ? Ar.refused : Ar.waiting),
              const SizedBox(width: 8),
              if (refused)
                Expanded(
                  child: Text(op.lastError ?? 'the server refused this comment',
                      style: const TextStyle(color: ErpTheme.red, fontSize: 11.5)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One of the person's own writes that the server has not accepted yet, with
/// what it is and where it stands. It is here so the card tells the truth
/// about what has actually landed.
class _QueuedWrite extends StatelessWidget {
  const _QueuedWrite({required this.op});
  final OutboxOp op;

  @override
  Widget build(BuildContext context) {
    final what = op.entityType == 'task_comment' ? Ar.queuedWriteComment : Ar.queuedWriteTask;
    final detail = op.entityType == 'task_comment'
        ? ((op.payload['body'] as Map?)?['text'] as String? ?? '')
        : ((op.payload['changes'] as Map?) ?? const {}).entries.map((e) => '${arFieldName(e.key)}: ${e.value}').join(' · ');
    final label = switch (op.state) {
      'conflict' => Ar.conflict,
      'rejected' => Ar.refused,
      _ => Ar.waiting,
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: ErpTheme.card,
        border: Border.all(color: op.isRefused ? ErpTheme.red.withValues(alpha: 0.45) : ErpTheme.line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Text(what, style: const TextStyle(fontSize: 12.5)),
          const SizedBox(width: 10),
          Expanded(child: Text(detail, style: const TextStyle(color: ErpTheme.dim, fontSize: 12))),
          const SizedBox(width: 10),
          SyncBadge(op.isRefused ? op.state : 'pending', label: label),
        ],
      ),
    );
  }
}
