import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/database.dart';
import '../data/task_extensions.dart';
import '../data/task_store.dart';
import '../l10n/l10n.dart';
import 'format.dart';
import 'home_page.dart' show EmptyState;
import 'list_avatar.dart';
import 'open_url.dart';
import 'system_insets.dart';
import 'task_actions.dart';
import 'task_list.dart';
import 'two_columns.dart';

/// Tâches terminées, les plus récemment terminées d'abord. « Supprimer » ou
/// glisser efface ; « Restaurer » les remet à faire.
class DoneTasksPage extends StatelessWidget {
  const DoneTasksPage({super.key, this.bottomBar});

  final Widget? bottomBar;

  @override
  Widget build(BuildContext context) {
    final done =
        [
          for (final t in context.watch<TaskStore>().tasks)
            if (t.done) t,
        ]..sort(
          (a, b) => (b.completedAt ?? b.updatedAt).compareTo(
            a.completedAt ?? a.updatedAt,
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text(tr('tab.done'))),
      bottomNavigationBar: bottomBar,
      body: done.isEmpty
          ? EmptyState(text: tr('done.empty'), icon: Icons.archive_outlined)
          : AdaptiveColumnsList(
              padding: withSystemInsets(
                context,
                const EdgeInsets.only(top: 6, bottom: 16),
              ),
              itemCount: done.length,
              itemBuilder: (context, i) => _DoneCard(task: done[i]),
            ),
    );
  }
}

class _DoneCard extends StatelessWidget {
  const _DoneCard({required this.task});

  final Task task;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final store = context.read<TaskStore>();
    final list = store.listById(task.listId);
    final completed = task.completedAt;

    Widget background(Alignment alignment) => Container(
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Dismissible(
        key: ValueKey(task.id),
        background: background(Alignment.centerLeft),
        secondaryBackground: background(Alignment.centerRight),
        onDismissed: (_) => store.delete(task),
        child: Material(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => openTask(context, task),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (list != null) ...[
                        ListAvatar.of(list, size: 22),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Text(
                          task.displayTitle,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: scheme.outline,
                          ),
                        ),
                      ),
                      TitleUrlButton(task.title),
                    ],
                  ),
                  if (completed != null)
                    Text(
                      tr('task.completedAt', {'date': formatDue(completed)}),
                      style: theme.textTheme.bodySmall,
                    ),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    children: [
                      FilledButton.icon(
                        style: pauseButtonStyle(),
                        icon: const Icon(Icons.delete_outline),
                        label: Text(tr('action.delete')),
                        onPressed: () => store.delete(task),
                      ),
                      FilledButton.icon(
                        icon: const Icon(Icons.settings_backup_restore),
                        label: Text(tr('action.restore')),
                        onPressed: () => store.restore(task),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
