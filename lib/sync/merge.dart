import '../data/database.dart';

/// Fusion de deux jeux d'éléments : par identifiant, la modification la plus
/// récente l'emporte (égalité : [local]).
List<T> mergeByDate<T>(
  List<T> local,
  List<T> remote,
  String Function(T) id,
  DateTime Function(T) updatedAt,
) {
  final result = {for (final e in local) id(e): e};
  for (final e in remote) {
    final mine = result[id(e)];
    if (mine == null || updatedAt(e).isAfter(updatedAt(mine))) {
      result[id(e)] = e;
    }
  }
  return result.values.toList();
}

/// Contenu partagé entre les appareils (fichier JSON sur Drive, sauvegarde).
class SyncData {
  const SyncData({
    required this.lists,
    required this.tasks,
    this.ignoredGoogle = const {},
  });

  final List<TaskList> lists;
  final List<Task> tasks;

  /// Tâches Google supprimées dans Taskable : plus jamais réimportées.
  final Set<String> ignoredGoogle;

  SyncData merge(SyncData remote) => SyncData(
    lists: mergeByDate(lists, remote.lists, (l) => l.id, (l) => l.updatedAt),
    tasks: mergeByDate(tasks, remote.tasks, (t) => t.id, (t) => t.updatedAt),
    ignoredGoogle: {...ignoredGoogle, ...remote.ignoredGoogle},
  );

  Map<String, dynamic> toJson() => {
    'version': 1,
    'lists': [for (final l in lists) l.toJson()],
    'tasks': [for (final t in tasks) t.toJson()],
    'ignoredGoogle': ignoredGoogle.toList(),
  };

  static SyncData fromJson(Map<String, dynamic> json) => SyncData(
    lists: [
      for (final l in json['lists'] as List? ?? const [])
        TaskList.fromJson(l as Map<String, dynamic>),
    ],
    tasks: [
      for (final t in json['tasks'] as List? ?? const [])
        Task.fromJson(t as Map<String, dynamic>),
    ],
    ignoredGoogle: {
      for (final i in json['ignoredGoogle'] as List? ?? const []) i as String,
    },
  );
}
