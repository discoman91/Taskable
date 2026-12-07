import '../data/database.dart';
import '../data/task_extensions.dart';

/// Ordres de la liste.
enum TaskSort { created, title, google }

/// Un encadré de la liste : titre et tâches.
typedef TaskGroup = ({String? title, List<Task> tasks});

int Function(Task, Task) taskComparator(TaskSort sort) => switch (sort) {
  TaskSort.title => (a, b) => a.title.toLowerCase().compareTo(
    b.title.toLowerCase(),
  ),
  TaskSort.created => (a, b) => b.createdAt.compareTo(a.createdAt),
  // Ordre manuel (celui de Google après import) ; sans rang : à la fin, les
  // plus récentes d'abord.
  TaskSort.google => (a, b) {
    final rank = (a.position ?? '~').compareTo(b.position ?? '~');
    return rank != 0 ? rank : b.createdAt.compareTo(a.createdAt);
  },
};

List<Task> sortTasks(List<Task> tasks, TaskSort sort) =>
    [...tasks]..sort(taskComparator(sort));

/// [column] (dans l'ordre affiché) après avoir lâché [moved] sur la tâche
/// [targetId] : elle en prend la place. Null : à la fin.
List<Task> placeTask(List<Task> column, Task moved, String? targetId) {
  final target = column.indexWhere((t) => t.id == targetId);
  final next = [
    for (final t in column)
      if (t.id != moved.id) t,
  ];
  next.insert(target < 0 ? next.length : target, moved);
  return next;
}

/// Texte sans casse ni accents (recherche).
String foldText(String s) {
  const from = 'àâäáãçéèêëíìîïñóòôöõúùûüýÿ';
  const to = 'aaaaaceeeeiiiinooooouuuuyy';
  final out = StringBuffer();
  for (final char in s.toLowerCase().split('')) {
    final i = from.indexOf(char);
    out.write(i < 0 ? char : to[i]);
  }
  return out.toString();
}

bool matchesQuery(Task task, String query, String? listLabel) {
  final q = foldText(query.trim());
  return q.isEmpty ||
      foldText(
        '${task.displayTitle} ${task.notes} ${listLabel ?? ''}',
      ).contains(q);
}
