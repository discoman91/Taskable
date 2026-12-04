import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app.dart' show appColor;
import '../data/database.dart';
import '../data/task_extensions.dart';
import '../data/task_store.dart';
import '../l10n/l10n.dart';
import 'day_groups.dart';
import 'format.dart';
import 'list_avatar.dart';
import 'system_insets.dart';
import 'task_actions.dart';
import 'task_edit_page.dart';
import 'two_columns.dart';

/// Ouvre la fiche d'une tâche.
Future<void> openTask(BuildContext context, Task task) => Navigator.of(
  context,
).push(MaterialPageRoute(builder: (_) => TaskEditPage(task: task)));

/// Liste des tâches à faire : un encadré par groupe (jour ou liste). Appui :
/// fiche ; appui long : sélection (cases à cocher, barre REPORTER / ACHEVER) ;
/// glisser vers la droite : achever, vers la gauche : reporter.
class TaskGroupList extends StatelessWidget {
  const TaskGroupList({
    super.key,
    required this.groups,
    required this.selectedIds,
    required this.onToggle,
    this.showListIcon = true,
  });

  final List<TaskGroup> groups;
  final Set<String> selectedIds;
  final ValueChanged<String> onToggle;
  final bool showListIcon;

  @override
  Widget build(BuildContext context) => AdaptiveColumnsList(
    padding: withSystemInsets(
      context,
      const EdgeInsets.only(top: 6, bottom: 16),
    ),
    itemCount: groups.length,
    itemBuilder: (context, i) => TaskCard(
      group: groups[i],
      selectedIds: selectedIds,
      onToggle: onToggle,
      showListIcon: showListIcon,
    ),
  );
}

/// Encadré d'un groupe : titre puis une ligne par tâche.
class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.group,
    required this.selectedIds,
    required this.onToggle,
    this.showListIcon = true,
  });

  final TaskGroup group;
  final Set<String> selectedIds;
  final ValueChanged<String> onToggle;
  final bool showListIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = group.title;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Material(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Text(
                  title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: group.overdue
                        ? theme.colorScheme.error
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              const SizedBox(height: 6),
            for (final line in group.lines)
              _TaskRow(
                key: ValueKey(line.task.id),
                line: line,
                selecting: selectedIds.isNotEmpty,
                selected: selectedIds.contains(line.task.id),
                onToggle: onToggle,
                showListIcon: showListIcon,
              ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({
    super.key,
    required this.line,
    required this.selecting,
    required this.selected,
    required this.onToggle,
    required this.showListIcon,
  });

  final TaskLine line;
  final bool selecting;
  final bool selected;
  final ValueChanged<String> onToggle;
  final bool showListIcon;

  @override
  Widget build(BuildContext context) {
    final task = line.task;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final store = context.watch<TaskStore>();
    final list = store.listById(task.listId);
    final subtasks = store.subtasksOf(task.id);
    final notes = task.notes.trim();
    final due = formatTaskDue(task);
    final overdue = task.isOverdue(DateTime.now());
    final small = theme.textTheme.bodySmall;

    Widget icon(IconData data, String? label, [String? text]) => Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(data, size: 18, color: scheme.primary, semanticLabel: label),
          if (text != null) ...[
            const SizedBox(width: 4),
            Text(text, style: small?.copyWith(color: scheme.primary)),
          ],
        ],
      ),
    );

    final row = Material(
      // Fond à la couleur de la liste, comme les catégories de Snoozable.
      color: selected
          ? appColor.withValues(alpha: 0.12)
          : list != null
          ? Color(list.color).withValues(alpha: 0.22)
          : Colors.transparent,
      child: InkWell(
        onTap: () => selecting ? onToggle(task.id) : openTask(context, task),
        onLongPress: () => onToggle(task.id),
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: selected ? appColor : Colors.transparent,
                width: 4,
              ),
            ),
          ),
          padding: EdgeInsets.fromLTRB(line.child ? 32 : 0, 2, 4, 2),
          child: Row(
            children: [
              if (selecting)
                Checkbox(value: selected, onChanged: (_) => onToggle(task.id))
              else
                IconButton(
                  icon: const Icon(Icons.radio_button_unchecked),
                  color: scheme.onSurfaceVariant,
                  tooltip: tr('action.done'),
                  onPressed: () => finishTask(context, task),
                ),
              if (showListIcon && list != null && !line.child) ...[
                ListAvatar.of(list, size: 22),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.displayTitle,
                      style: theme.textTheme.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (due.isNotEmpty)
                      Text(
                        due,
                        style: small?.copyWith(
                          color: overdue ? scheme.error : scheme.onSurface,
                        ),
                      ),
                    if (notes.isNotEmpty)
                      Text(
                        notes,
                        style: small?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontStyle: FontStyle.italic,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              if (subtasks.isNotEmpty)
                icon(
                  Icons.checklist,
                  tr('task.subtasks'),
                  '${subtasks.where((t) => t.done).length}/${subtasks.length}',
                ),
              if (task.links != null || task.assignment != null)
                icon(Icons.link, tr('google.links')),
              if (task.isRecurring) icon(Icons.repeat, tr('edit.repeat')),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(task.starred ? Icons.star : Icons.star_border),
                color: task.starred ? appColor : scheme.onSurfaceVariant,
                tooltip: tr('task.starred'),
                onPressed: () => store.toggleStar(task),
              ),
            ],
          ),
        ),
      ),
    );

    Widget background(Alignment alignment, Color color, IconData data) =>
        Container(
          color: color,
          alignment: alignment,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Icon(data, color: Colors.white),
        );

    return Dismissible(
      key: ValueKey('swipe-${task.id}'),
      background: background(Alignment.centerLeft, finishGreen, Icons.check),
      secondaryBackground: background(
        Alignment.centerRight,
        pauseRed,
        Icons.update,
      ),
      // L'action se fait ici : la liste se met à jour d'elle-même.
      confirmDismiss: (direction) async {
        final handled = direction == DismissDirection.startToEnd
            ? await finishTask(context, task)
            : await postponeTask(context, task);
        if (handled && selected) onToggle(task.id);
        return false;
      },
      child: row,
    );
  }
}
