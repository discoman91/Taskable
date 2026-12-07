import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app.dart' show appColor;
import '../config/settings.dart';
import '../data/database.dart';
import '../data/list_order.dart';
import '../data/task_extensions.dart';
import '../data/task_store.dart';
import 'day_groups.dart';
import 'list_avatar.dart';
import 'system_insets.dart';
import 'task_list.dart';

/// Colonnes visibles à la fois sur tablette.
const boardColumns = 3;

/// Tablette : une colonne par liste, de gauche à droite, trois à l'écran
/// (défilement horizontal au-delà). Appui long sur une tâche : la glisser à
/// une autre place de sa colonne, ou dans une autre colonne (autre liste).
/// L'en-tête d'une colonne se glisse à gauche ou à droite pour la déplacer.
class TaskBoard extends StatefulWidget {
  const TaskBoard({
    super.key,
    required this.lists,
    required this.tasks,
    required this.sort,
    required this.onManualOrder,
  });

  final List<TaskList> lists;

  /// Tâches à faire, déjà filtrées et triées selon [sort].
  final List<Task> tasks;
  final TaskSort sort;

  /// Une tâche a été rangée à la main : afficher l'ordre manuel.
  final VoidCallback onManualOrder;

  @override
  State<TaskBoard> createState() => _TaskBoardState();
}

class _TaskBoardState extends State<TaskBoard> {
  /// Bande, sur chaque bord, où une tâche glissée fait défiler les colonnes.
  static const _edge = 70.0;

  final _scroll = ScrollController();
  Timer? _autoScroll;
  double _speed = 0;

  @override
  void dispose() {
    _autoScroll?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final box = context.findRenderObject()! as RenderBox;
    final x = box.globalToLocal(details.globalPosition).dx;
    _speed = x < _edge
        ? -12
        : x > box.size.width - _edge
        ? 12
        : 0;
    if (_speed == 0) return _stopScroll();
    _autoScroll ??= Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!_scroll.hasClients) return;
      final position = _scroll.position;
      _scroll.jumpTo(
        (position.pixels + _speed).clamp(0.0, position.maxScrollExtent),
      );
    });
  }

  void _stopScroll() {
    _autoScroll?.cancel();
    _autoScroll = null;
  }

  /// [dragged] lâchée dans la liste [listId], sur la tâche [targetId] (null :
  /// sur la colonne elle-même, donc à la fin).
  Future<void> _drop(Task dragged, String listId, String? targetId) async {
    if (dragged.id == targetId) return;
    final store = context.read<TaskStore>();
    final task = store.taskById(dragged.id);
    if (task == null) return;
    final sameList = task.listId == listId;
    // Changement de liste hors ordre manuel : le tri en cours place la tâche.
    if (!sameList && widget.sort != TaskSort.google) {
      return store.save(task.copyWith(listId: listId));
    }
    // Colonne entière, y compris les tâches masquées par un filtre.
    final column = sortTasks([
      for (final t in store.tasks)
        if (!t.done && t.listId == listId) t,
    ], widget.sort);
    await store.arrange(listId, placeTask(column, task, targetId));
    widget.onManualOrder();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<Settings>();
    final lists = inOrder(widget.lists, settings.listOrder, (l) => l.id);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 8) / boardColumns;
        return SingleChildScrollView(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          // Toutes les colonnes restent construites : celle de la tâche glissée
          // doit le rester pendant le défilement.
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final list in lists)
                SizedBox(
                  key: ValueKey(list.id),
                  width: width,
                  // Colonne glissée par son en-tête : elle prend cette place.
                  child: DragTarget<TaskList>(
                    onWillAcceptWithDetails: (d) => d.data.id != list.id,
                    onAcceptWithDetails: (d) => settings.setListOrder(
                      takePlace(
                        [for (final l in lists) l.id],
                        d.data.id,
                        list.id,
                      ),
                    ),
                    builder: (context, moving, _) => _Column(
                      list: list,
                      tasks: [
                        for (final t in widget.tasks)
                          if (t.listId == list.id) t,
                      ],
                      width: width,
                      targeted: moving.isNotEmpty,
                      onDragUpdate: _onDragUpdate,
                      onDragEnd: _stopScroll,
                      onDrop: (task, targetId) =>
                          _drop(task, list.id, targetId),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Column extends StatelessWidget {
  const _Column({
    required this.list,
    required this.tasks,
    required this.width,
    required this.targeted,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDrop,
  });

  final TaskList list;
  final List<Task> tasks;
  final double width;

  /// Une autre colonne est glissée au-dessus.
  final bool targeted;
  final DragUpdateCallback onDragUpdate;
  final VoidCallback onDragEnd;
  final void Function(Task task, String? targetId) onDrop;

  Widget _header(ThemeData theme) => ColoredBox(
    // Toute la bande de l'en-tête se saisit.
    color: Colors.transparent,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: Row(
        children: [
          ListAvatar.of(list, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              list.label,
              style: theme.textTheme.titleSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text('${tasks.length}', style: theme.textTheme.bodySmall),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DragTarget<Task>(
      onAcceptWithDetails: (details) => onDrop(details.data, null),
      builder: (context, candidates, _) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
        child: Material(
          color: scheme.surfaceContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            // Colonne visée par la tâche glissée.
            side: BorderSide(
              color: targeted || candidates.any((t) => t?.listId != list.id)
                  ? appColor
                  : Colors.transparent,
              width: 2,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Glisser horizontal sur l'en-tête : déplace la colonne.
              Draggable<TaskList>(
                data: list,
                affinity: Axis.horizontal,
                onDragUpdate: onDragUpdate,
                onDragEnd: (_) => onDragEnd(),
                feedback: _ListFeedback(list: list, width: width - 16),
                childWhenDragging: Opacity(
                  opacity: 0.35,
                  child: _header(theme),
                ),
                child: MouseRegion(
                  cursor: SystemMouseCursors.grab,
                  child: _header(theme),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: withSystemInsets(
                    context,
                    const EdgeInsets.only(bottom: 8),
                  ),
                  children: [
                    for (final task in tasks)
                      DragTarget<Task>(
                        key: ValueKey(task.id),
                        onAcceptWithDetails: (details) =>
                            onDrop(details.data, task.id),
                        builder: (context, over, _) => Container(
                          // Place que prendra la tâche glissée.
                          foregroundDecoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(
                                color: over.any((t) => t?.id != task.id)
                                    ? appColor
                                    : Colors.transparent,
                                width: 3,
                              ),
                            ),
                          ),
                          child: LongPressDraggable<Task>(
                            data: task,
                            onDragUpdate: onDragUpdate,
                            onDragEnd: (_) => onDragEnd(),
                            feedback: _Feedback(task: task, width: width - 16),
                            childWhenDragging: Opacity(
                              opacity: 0.35,
                              child: TaskRow.inBoard(task: task),
                            ),
                            child: TaskRow.inBoard(task: task),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// En-tête de la colonne glissée.
class _ListFeedback extends StatelessWidget {
  const _ListFeedback({required this.list, required this.width});

  final TaskList list;
  final double width;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: width,
      child: Material(
        elevation: 6,
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              ListAvatar.of(list, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  list.label,
                  style: theme.textTheme.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tâche sous le doigt pendant le glisser.
class _Feedback extends StatelessWidget {
  const _Feedback({required this.task, required this.width});

  final Task task;
  final double width;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: width,
      child: Material(
        elevation: 6,
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Text(
            task.displayTitle,
            style: theme.textTheme.titleMedium,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}
