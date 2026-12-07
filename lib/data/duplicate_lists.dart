import 'database.dart';

/// Forme comparable d'un nom de liste : casse et espaces autour ignorés.
String listNameKey(String name) => name.trim().toLowerCase();

/// Ce qu'il faut écrire pour fusionner les listes de même nom ; [moved] :
/// liste retirée → liste gardée.
typedef ListMerge = ({
  List<TaskList> lists,
  List<Task> tasks,
  Map<String, String> moved,
});

/// Fusion des listes de même nom (affiché : [label]). Gardée : celle de Google
/// Tasks, à défaut la plus ancienne, le même choix sur tous les appareils.
/// Ses tâches la rejoignent, les autres listes sont supprimées.
ListMerge mergeSameNameLists(
  List<TaskList> lists,
  List<Task> tasks, {
  required String Function(TaskList) label,
  required DateTime now,
}) {
  int order(TaskList a, TaskList b) {
    if ((a.googleId == null) != (b.googleId == null)) {
      return a.googleId == null ? 1 : -1;
    }
    final age = a.createdAt.compareTo(b.createdAt);
    return age != 0 ? age : a.id.compareTo(b.id);
  }

  final kept = <String, TaskList>{};
  final removed = <TaskList>[];
  final moved = <String, String>{};
  final live = [
    for (final l in lists)
      if (!l.deleted) l,
  ]..sort(order);
  for (final list in live) {
    final first = kept.putIfAbsent(listNameKey(label(list)), () => list);
    if (first.id == list.id) continue;
    moved[list.id] = first.id;
    removed.add(list.copyWith(deleted: true, updatedAt: now));
  }
  return (
    lists: removed,
    tasks: [
      for (final t in tasks)
        if (!t.deleted && moved.containsKey(t.listId))
          t.copyWith(listId: moved[t.listId]!, updatedAt: now),
    ],
    moved: moved,
  );
}
