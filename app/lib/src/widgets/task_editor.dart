import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../app_state.dart';
import '../strings.dart';
import '../theme.dart';

/// One editor for a card, used by both the board and the list so the two
/// cannot drift apart.
Future<void> showTaskEditor(BuildContext context, AppState app, TaskRow task) async {
  final title = TextEditingController(text: task.title ?? '');
  var status = task.status ?? 'Task';
  final allowed = app.allowedStatuses(status);
  final statuses = allowed.isEmpty ? [status] : [status, ...allowed.where((s) => s != status)];
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: ErpTheme.card,
      title: Text('${Ar.task} #${task.taskId}', style: const TextStyle(fontSize: 15)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: title, decoration: const InputDecoration(labelText: Ar.title)),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: status,
            decoration: const InputDecoration(labelText: Ar.status),
            items: [
              for (final s in statuses)
                DropdownMenuItem(value: s, child: Text(arStatus(s), style: const TextStyle(fontSize: 13))),
            ],
            onChanged: (value) => status = value ?? status,
          ),
          const SizedBox(height: 10),
          Text(
            En.tr(Ar.savedHereFirst, En.savedHereFirst),
            style: TextStyle(color: ErpTheme.dim, fontSize: 11.5),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text(Ar.cancel)),
        ElevatedButton(
          onPressed: () {
            Navigator.pop(context);
            app.editTask(task.taskId, title: title.text.trim(), status: status);
          },
          child: Text(En.tr(Ar.save, En.save)),
        ),
      ],
    ),
  );
  title.dispose();
}
