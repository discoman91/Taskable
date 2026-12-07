import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/database.dart';
import '../data/task_extensions.dart';
import '../data/task_store.dart';
import '../l10n/l10n.dart';
import 'settings_style.dart';

/// TERMINER sur fond vert, suppression sur fond rouge (comme Snoozable).
const finishGreen = Color(0xFF2E9E4F);
const pauseRed = Color(0xFFD32F2F);

ButtonStyle finishButtonStyle() => FilledButton.styleFrom(
  backgroundColor: finishGreen,
  foregroundColor: Colors.white,
);

ButtonStyle pauseButtonStyle() => FilledButton.styleFrom(
  backgroundColor: pauseRed,
  foregroundColor: Colors.white,
);

/// Fenêtre de confirmation ; vrai si [action] est choisi.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
  ButtonStyle? style,
}) async =>
    await showScaledDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(tr('common.cancel')),
          ),
          FilledButton(
            style: style,
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

/// TERMINER une tâche.
Future<void> finishTask(BuildContext context, Task task) =>
    context.read<TaskStore>().finish(task);

/// « Terminer la tâche ? » : vrai si confirmé.
Future<bool> confirmFinish(BuildContext context, Task task) => confirm(
  context,
  title: tr('finish.askTitle'),
  body: tr('finish.quoted', {'title': task.displayTitle}),
  action: tr('finish.askAction'),
  style: finishButtonStyle(),
);

/// Rond d'une tâche : toujours demander avant de la terminer.
Future<void> askFinish(BuildContext context, Task task) async {
  final store = context.read<TaskStore>();
  if (await confirmFinish(context, task)) await store.finish(task);
}

/// Barre du bas des tâches cochées : TERMINER, appliqué à toutes.
class TaskActionBar extends StatelessWidget {
  const TaskActionBar({super.key, required this.tasks, required this.onClose});

  /// Tâches cochées (au moins une).
  final List<Task> tasks;
  final VoidCallback onClose;

  Future<bool> _finish(BuildContext context) async {
    final targets = List.of(tasks);
    final store = context.read<TaskStore>();
    if (targets.length > 1) {
      final ok = await confirm(
        context,
        title: tr('finishAll.tasksTitle'),
        body: targets.map((t) => '• ${t.displayTitle}').join('\n'),
        action: tr('finishAll.button'),
        style: finishButtonStyle(),
      );
      if (!ok) return false;
    }
    for (final t in targets) {
      await store.finish(t);
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surfaceContainerHigh,
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          heightFactor: 1,
          child: FilledButton.icon(
            style: finishButtonStyle(),
            icon: const Icon(Icons.check),
            label: Text(tr('action.done')),
            onPressed: () async {
              if (await _finish(context)) onClose();
            },
          ),
        ),
      ),
    ),
  );
}
