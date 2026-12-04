import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app.dart' show appColor;
import '../data/database.dart';
import '../data/task_extensions.dart';
import '../data/task_store.dart';
import '../l10n/l10n.dart';
import 'format.dart';
import 'settings_style.dart';
import 'wheel_date_time_picker.dart';

/// ACHEVER sur fond vert, REPORTER sur fond rouge (comme Snoozable).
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

/// ACHEVER une tâche. Tâche répétée : cette fois seulement, ou arrêt de la
/// répétition. Tâche avec sous-tâches ouvertes : confirmation. Vrai si faite.
Future<bool> finishTask(BuildContext context, Task task) async {
  final store = context.read<TaskStore>();
  if (task.isRecurring) {
    final whole = await showScaledDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(tr('finish.taskTitle')),
        content: Text(tr('finish.quoted', {'title': task.displayTitle})),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: Text(tr('common.cancel')),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: pauseRed),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(tr('finish.stop')),
          ),
          FilledButton(
            style: finishButtonStyle(),
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(tr('finish.thisTime')),
          ),
        ],
      ),
    );
    if (whole == null) return false;
    await store.finish(task, whole: whole);
    return true;
  }
  final open = store.subtasksOf(task.id).where((t) => !t.done).length;
  if (open > 0) {
    final ok = await confirm(
      context,
      title: tr('finish.taskTitle'),
      body: tr('finish.openSubtasks', {'n': open}),
      action: tr('action.done'),
      style: finishButtonStyle(),
    );
    if (!ok) return false;
  }
  await store.finish(task);
  return true;
}

/// Nouvelle échéance choisie dans la fenêtre REPORTER.
typedef Postponement = ({DateTime due, bool hasTime});

/// Fenêtre REPORTER : dans 1 heure, ce soir, demain, lundi prochain, ou une
/// date et une heure au choix. Null : annulé.
Future<Postponement?> showPostponeDialog(
  BuildContext context, {
  required String subtitle,
  Task? task,
}) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  final monday = DateTime(now.year, now.month, now.day + 8 - now.weekday);
  final inOneHour = DateTime(
    now.year,
    now.month,
    now.day,
    now.hour + 1,
    now.minute,
  );
  final evening = DateTime(today.year, today.month, today.day, 18);

  // Report à un jour : l'heure de la tâche est gardée.
  Postponement onDay(DateTime day) {
    final due = task?.dueAt;
    return task != null && task.hasTime && due != null
        ? (
            due: DateTime(day.year, day.month, day.day, due.hour, due.minute),
            hasTime: true,
          )
        : (due: day, hasTime: false);
  }

  return showDialog<Postponement>(
    context: context,
    builder: (dialog) {
      Widget choice(IconData icon, String label, Postponement value) =>
          ListTile(
            leading: Icon(icon, color: Theme.of(dialog).colorScheme.primary),
            title: Text(label),
            subtitle: Text(
              value.hasTime ? formatDue(value.due) : shortDay(value.due),
            ),
            onTap: () => Navigator.of(dialog).pop(value),
          );
      return AlertDialog(
        scrollable: true,
        title: Text(tr('snooze.title')),
        contentPadding: const EdgeInsets.fromLTRB(0, 8, 0, 0),
        content: SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 8),
              choice(Icons.timer_outlined, trPlural('snooze.inHours', 1), (
                due: inOneHour,
                hasTime: true,
              )),
              if (evening.isAfter(now))
                choice(Icons.nights_stay_outlined, tr('snooze.tonight'), (
                  due: evening,
                  hasTime: true,
                )),
              choice(
                Icons.today_outlined,
                tr('date.tomorrow'),
                onDay(tomorrow),
              ),
              choice(
                Icons.next_week_outlined,
                tr('snooze.nextWeek'),
                onDay(monday),
              ),
            ],
          ),
        ),
        actionsAlignment: MainAxisAlignment.spaceBetween,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: Text(tr('common.cancel')),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: appColor),
            onPressed: () async {
              final until = await showWheelDateTimePicker(
                dialog,
                initial: DateTime(now.year, now.month, now.day, now.hour + 1),
              );
              if (until != null && dialog.mounted) {
                Navigator.of(dialog).pop((due: until, hasTime: true));
              }
            },
            child: Text(tr('snooze.other')),
          ),
        ],
      );
    },
  );
}

/// REPORTER une tâche ; vrai si reportée.
Future<bool> postponeTask(BuildContext context, Task task) async {
  final store = context.read<TaskStore>();
  final value = await showPostponeDialog(
    context,
    subtitle: task.displayTitle,
    task: task,
  );
  if (value == null) return false;
  await store.postpone(task, value.due, hasTime: value.hasTime);
  return true;
}

/// Barre du bas des tâches cochées : REPORTER et ACHEVER, appliqués à toutes.
class TaskActionBar extends StatelessWidget {
  const TaskActionBar({super.key, required this.tasks, required this.onClose});

  /// Tâches cochées (au moins une).
  final List<Task> tasks;
  final VoidCallback onClose;

  Future<bool> _postpone(BuildContext context) async {
    final targets = List.of(tasks);
    if (targets.length == 1) return postponeTask(context, targets.first);
    final store = context.read<TaskStore>();
    final value = await showPostponeDialog(
      context,
      subtitle: targets.map((t) => t.displayTitle).join(', '),
    );
    if (value == null) return false;
    for (final t in targets) {
      await store.postpone(t, value.due, hasTime: value.hasTime);
    }
    return true;
  }

  Future<bool> _finish(BuildContext context) async {
    final targets = List.of(tasks);
    if (targets.length == 1) return finishTask(context, targets.first);
    final store = context.read<TaskStore>();
    final ok = await confirm(
      context,
      title: tr('finishAll.tasksTitle'),
      body: targets.map((t) => '• ${t.displayTitle}').join('\n'),
      action: tr('finishAll.button'),
      style: finishButtonStyle(),
    );
    if (!ok) return false;
    for (final t in targets) {
      // Sous-tâche cochée avec sa parente : déjà achevée.
      final current = store.taskById(t.id);
      if (current != null && !current.done) await store.finish(current);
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
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            FilledButton.icon(
              style: pauseButtonStyle(),
              icon: const Icon(Icons.update),
              label: Text(tr('action.pause')),
              onPressed: () async {
                if (await _postpone(context)) onClose();
              },
            ),
            FilledButton.icon(
              style: finishButtonStyle(),
              icon: const Icon(Icons.check),
              label: Text(tr('action.done')),
              onPressed: () async {
                if (await _finish(context)) onClose();
              },
            ),
          ],
        ),
      ),
    ),
  );
}
