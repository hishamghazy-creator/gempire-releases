import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
        final unsaved = widget.app.unsavedWrites.where((w) => w.entityId == '${task.taskId}').toList();
        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                Text('${En.tr(Ar.task, En.task)} رقم ${task.taskId}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(width: 12),
                // The badge follows the newest write, not just the row: words
                // this PC could not keep are not "synced" by any reading.
                if (unsaved.isNotEmpty)
                  SyncBadge('rejected', label: En.tr(Ar.notSavedHere, En.notSavedHere))
                else
                  SyncBadge(task.syncState),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Center(
                  child: Text(
                    widget.app.lastSync == null
                        ? En.tr(Ar.neverSynced, En.neverSynced)
                        : '${En.tr(Ar.lastSynced, En.lastSynced)} ${arTime(widget.app.lastSync!)}',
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
                tooltip: En.tr(Ar.close, En.close),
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
                    _Chip(text: '${En.tr(Ar.due, En.due)} ${arDate(task.dueDate)}', color: ErpTheme.dim),
                  const Spacer(),
                  OutlinedButton(
                    onPressed: () => _edit(context),
                    child: Text(En.tr(Ar.editTitleStatus, En.editTitleStatus)),
                  ),
                ],
              ),
              _WriteStates(app: widget.app, task: task, unsaved: unsaved),
              const SizedBox(height: 26),
              Text(En.tr(Ar.comments, En.comments), style: TextStyle(color: ErpTheme.dim, fontSize: 11.5)),
              const SizedBox(height: 8),
              for (final c in comments) _CommentRow(op: c),
              if (comments.isEmpty)
                Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(En.tr(Ar.noComments, En.noComments), style: TextStyle(color: ErpTheme.dim, fontSize: 12.5)),
                ),
              const SizedBox(height: 10),
              TextField(
                controller: _comment,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: En.tr(Ar.writeComment, En.writeComment),
                  hintText: En.tr(Ar.commentHint, En.commentHint),
                ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ElevatedButton(
                  onPressed: () {
                    final text = _comment.text.trim();
                    if (text.isEmpty) return;
                    widget.app.addComment(task.taskId, text);
                    _comment.clear();
                  },
                  child: Text(En.tr(Ar.saveComment, En.saveComment)),
                ),
              ),
              const SizedBox(height: 26),
              Text(En.tr(Ar.files, En.files), style: TextStyle(color: ErpTheme.dim, fontSize: 11.5)),
              const SizedBox(height: 8),
              _AttachControl(online: widget.app.online),
            ],
          ),
        );
      },
    );
  }

  Future<void> _edit(BuildContext context) async {
    // The freshest copy: the card may have been refreshed by a sync since the
    // route opened, and editing stale text would overwrite what came back.
    final fresh = widget.app.taskById(widget.task.taskId) ?? widget.task;
    final title = TextEditingController(text: fresh.title ?? '');
    final current = fresh.status ?? 'Task';
    final allowed = widget.app.allowedStatuses(current);
    var status = current;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: ErpTheme.card,
        title: Text(En.tr(Ar.editCard, En.editCard), style: TextStyle(fontSize: 15)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: title, decoration: InputDecoration(labelText: En.tr(Ar.title, En.title))),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: status,
              decoration: InputDecoration(labelText: En.tr(Ar.status, En.status)),
              items: [
                for (final st in [current, ...allowed.where((s) => s != current)])
                  DropdownMenuItem(value: st, child: Text(arStatus(st), style: const TextStyle(fontSize: 13))),
              ],
              onChanged: (value) => status = value ?? status,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(En.tr(Ar.cancel, En.cancel))),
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
            onPressed: null,
            icon: const Icon(Icons.attach_file, size: 16),
            label: Text(En.tr(Ar.attach, En.attach)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(En.tr(Ar.attachNotReady, En.attachNotReady),
                style: TextStyle(color: ErpTheme.dim, fontSize: 11.5)),
          ),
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
          Expanded(
            child: Text(
              En.tr(Ar.attachOffline, En.attachOffline),
              style: TextStyle(color: ErpTheme.amber, fontSize: 12.5),
            ),
          ),
          TextButton(onPressed: null, child: Text(En.tr(Ar.attach, En.attach))),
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
    final landed = op.state == 'applied' || op.state == 'duplicate';
    final refused = op.isRefused;
    // A comment that has landed says so; one still waiting says that; one the
    // server turned down keeps the person's words with the server's reason.
    final label = landed
        ? Ar.sent
        : switch (op.state) {
            'conflict' => En.tr(Ar.conflict, En.conflict),
            'rejected' => En.tr(Ar.refused, En.refused),
            _ => En.tr(Ar.waiting, En.waiting),
          };
    final reason = arSyncNote(op.lastError);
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
              SyncBadge(
                refused ? op.state : (landed ? 'synced' : 'pending'),
                label: label,
              ),
              const SizedBox(width: 8),
              if (refused)
                Expanded(
                  child: Text(reason.isEmpty ? En.tr(Ar.commentRefusedFallback, En.commentRefusedFallback) : reason,
                      style: const TextStyle(color: ErpTheme.red, fontSize: 11.5)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// What has actually happened to this person's words on this task.
///
/// Three states, said apart and never merged into one another:
///   * this machine could not keep them (they are in memory only),
///   * the server refused them (they are still theirs to keep or drop),
///   * they are saved here and waiting for a line.
/// A state that reads as another one of these is the bug this card exists to
/// not have.
class _WriteStates extends StatelessWidget {
  const _WriteStates({required this.app, required this.task, required this.unsaved});
  final AppState app;
  final TaskRow task;
  final List<UnsavedWrite> unsaved;

  @override
  Widget build(BuildContext context) {
    final refused = app.refusedWritesFor(task.taskId);
    final waiting = app
        .queuedWritesFor(task.taskId)
        .where((op) => op.isQueued && op.entityType != 'task_comment')
        .toList();
    // A row that carries a state no write explains still says it. Nothing
    // that happened to the work is allowed to be invisible.
    final noteOnly = refused.isEmpty &&
        unsaved.isEmpty &&
        waiting.isEmpty &&
        (task.syncState == 'conflict' || task.syncState == 'rejected') &&
        (task.syncNote ?? '').isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (unsaved.isNotEmpty) _UnsavedBlock(app: app, writes: unsaved),
        if (refused.isNotEmpty) _RefusedBlock(app: app, task: task, writes: refused),
        if (waiting.isNotEmpty) _WaitingBlock(ops: waiting),
        if (noteOnly)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(arSyncNote(task.syncNote), style: const TextStyle(color: ErpTheme.red, fontSize: 12.5)),
          ),
      ],
    );
  }
}

/// The frame the three states share, so they read as three answers to the same
/// question rather than three unrelated pieces of furniture.
class _StateBox extends StatelessWidget {
  const _StateBox({required this.title, required this.color, required this.children});
  final String title;
  final Color color;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 18),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.06),
          border: Border.all(color: color.withValues(alpha: 0.5)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      );
}

/// State one: this PC could not keep the words. They are in memory for this
/// run only, so the card says both things at once - not saved, and not going
/// to survive closing the program - and offers to try again or to copy them
/// out.
class _UnsavedBlock extends StatelessWidget {
  const _UnsavedBlock({required this.app, required this.writes});
  final AppState app;
  final List<UnsavedWrite> writes;

  @override
  Widget build(BuildContext context) {
    return _StateBox(
      title: En.tr(Ar.unsavedTitle, En.unsavedTitle),
      color: ErpTheme.red,
      children: [
        for (final write in writes) ...[
          Text(_words(write), style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 4),
          Text(
            '${En.tr(Ar.unsavedBody, En.unsavedBody)} ${arUnsavedReason(code: write.code, message: write.message)}',
            style: const TextStyle(color: ErpTheme.red, fontSize: 12, height: 1.5),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton(onPressed: () => _retry(context, write), child: Text(En.tr(Ar.tryAgain, En.tryAgain))),
              OutlinedButton(onPressed: () => _copy(context, write), child: Text(En.tr(Ar.copyOut, En.copyOut))),
              TextButton(onPressed: () => _dismiss(context, write), child: Text(En.tr(Ar.dismissUnsaved, En.dismissUnsaved))),
            ],
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  /// Exactly what the person typed, field names and all.
  String _words(UnsavedWrite write) {
    if (write.entityType == 'task_comment') return '${write.changes['text'] ?? ''}';
    return write.changes.entries.map((e) => '${arFieldName(e.key)}: ${e.value}').join(' · ');
  }

  /// The engine's own retry: it re-queues with the operation id the words
  /// already carry, so a later send is not answered as a duplicate.
  void _retry(BuildContext context, UnsavedWrite write) {
    final queued = app.retryUnsaved(write.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(queued ? En.tr(Ar.waitingTitle, En.waitingTitle) : Ar.stillCannotSave)),
    );
  }

  /// Clears a write that will never be sent, once the person has copied it out
  /// or decided against it. Behind a confirm: nothing here can be undone.
  Future<void> _dismiss(BuildContext context, UnsavedWrite write) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: ErpTheme.card,
        title: Text(En.tr(Ar.dismissUnsavedTitle, En.dismissUnsavedTitle), style: TextStyle(fontSize: 15)),
        content: Text(En.tr(Ar.dismissUnsavedBody, En.dismissUnsavedBody), style: TextStyle(fontSize: 13, height: 1.6)),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text(Ar.stay)),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(En.tr(Ar.dismissUnsavedConfirm, En.dismissUnsavedConfirm))),
        ],
      ),
    );
    if (go == true) app.discardUnsaved(write.id);
  }

  Future<void> _copy(BuildContext context, UnsavedWrite write) async {
    await Clipboard.setData(ClipboardData(text: _words(write)));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(En.tr(Ar.copiedOut, En.copiedOut))));
  }
}

/// State two: the server refused the words. They are still the person's, so
/// they stay on the card with the server's reason, and the two ways out are
/// offered - send again as a new operation, or take the server's copy.
class _RefusedBlock extends StatelessWidget {
  const _RefusedBlock({required this.app, required this.task, required this.writes});
  final AppState app;
  final TaskRow task;
  final List<OutboxOp> writes;

  @override
  Widget build(BuildContext context) {
    // "Try again" only where the task is still theirs: once it is gone there
    // is nothing to send back, and offering it would be a button that lies.
    final theirs = app.tasks.any((t) => t.taskId == task.taskId);
    return _StateBox(
      title: En.tr(Ar.refusedTitle, En.refusedTitle),
      color: ErpTheme.red,
      children: [
        for (final op in writes) ...[
          Text(_ownWords(op), style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 4),
          Text(_reason(op), style: const TextStyle(color: ErpTheme.red, fontSize: 12, height: 1.5)),
          const SizedBox(height: 10),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (theirs)
              ElevatedButton(onPressed: () => _retry(context), child: Text(En.tr(Ar.tryAgain, En.tryAgain))),
            OutlinedButton(onPressed: () => _takeServer(context), child: Text(En.tr(Ar.takeServerValue, En.takeServerValue))),
          ],
        ),
        if (!theirs) ...[
          const SizedBox(height: 6),
          Text(En.tr(Ar.retryNotOffered, En.retryNotOffered), style: TextStyle(color: ErpTheme.dim, fontSize: 11.5)),
        ],
      ],
    );
  }

  String _ownWords(OutboxOp op) {
    final own = op.ownChanges;
    if (own.isEmpty) return En.tr(Ar.yourText, En.yourText);
    return own.entries.map((e) => '${arFieldName(e.key)}: ${e.value}').join(' · ');
  }

  /// The server's reason, in Arabic from its stable code. The raw JSON the
  /// engine stores is never shown to a person.
  String _reason(OutboxOp op) {
    final said = arSyncNote(op.lastError);
    return said.isEmpty ? En.tr(Ar.refusedNoReason, En.refusedNoReason) : said;
  }

  /// The engine's retry, not a re-queue of the same text: a new operation with
  /// a new id and fresh base values, or the server would answer `duplicate`
  /// and the words would never run while the card said they were waiting.
  void _retry(BuildContext context) {
    final operationId = app.retryRefused(task.taskId);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(operationId == null ? En.tr(Ar.retryNothing, En.retryNothing) : En.tr(Ar.retrySent, En.retrySent))),
    );
  }

  void _takeServer(BuildContext context) {
    app.takeServerValue(task.taskId);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(En.tr(Ar.tookServerValue, En.tookServerValue))));
  }
}

/// State three: saved here, waiting for a line. Nothing to do but wait, so the
/// box says that and lists what is waiting.
class _WaitingBlock extends StatelessWidget {
  const _WaitingBlock({required this.ops});
  final List<OutboxOp> ops;

  @override
  Widget build(BuildContext context) => _StateBox(
        title: En.tr(Ar.waitingTitle, En.waitingTitle),
        color: ErpTheme.amber,
        children: [
          Text(En.tr(Ar.waitingBody, En.waitingBody), style: TextStyle(color: ErpTheme.dim, fontSize: 12)),
          const SizedBox(height: 8),
          for (final op in ops) _WaitingRow(op: op),
        ],
      );
}

class _WaitingRow extends StatelessWidget {
  const _WaitingRow({required this.op});
  final OutboxOp op;

  @override
  Widget build(BuildContext context) {
    final what = op.entityType == 'task_comment' ? En.tr(Ar.queuedWriteComment, En.queuedWriteComment) : En.tr(Ar.queuedWriteTask, En.queuedWriteTask);
    final detail = op.entityType == 'task_comment'
        ? ((op.payload['body'] as Map?)?['text'] as String? ?? '')
        : ((op.payload['changes'] as Map?) ?? const {})
            .entries
            .map((e) => '${arFieldName(e.key)}: ${e.value}')
            .join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: ErpTheme.card,
        border: Border.all(color: ErpTheme.line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Text(what, style: const TextStyle(fontSize: 12.5)),
          const SizedBox(width: 10),
          Expanded(child: Text(detail, style: const TextStyle(color: ErpTheme.dim, fontSize: 12))),
        ],
      ),
    );
  }
}
