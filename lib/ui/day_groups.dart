import 'package:intl/intl.dart';

import '../data/database.dart';
import '../data/task_extensions.dart';
import '../l10n/l10n.dart';

/// Ordres de la liste.
enum TaskSort { due, title, created, google }

/// Une ligne de la liste : tâche, et vrai si affichée sous sa parente.
typedef TaskLine = ({Task task, bool child});

/// Un encadré de la liste : titre et lignes.
typedef TaskGroup = ({String? title, bool overdue, List<TaskLine> lines});

int _compareDue(Task a, Task b) {
  final da = a.dueAt, db = b.dueAt;
  if (da != null && db != null && da != db) return da.compareTo(db);
  if (da == null && db != null) return 1;
  if (da != null && db == null) return -1;
  return a.createdAt.compareTo(b.createdAt);
}

int Function(Task, Task) taskComparator(TaskSort sort) => switch (sort) {
  TaskSort.due => _compareDue,
  TaskSort.title => (a, b) => a.title.toLowerCase().compareTo(
    b.title.toLowerCase(),
  ),
  TaskSort.created => (a, b) => b.createdAt.compareTo(a.createdAt),
  TaskSort.google => (a, b) => (a.position ?? '~').compareTo(b.position ?? '~'),
};

/// Tâches à faire, chacune suivie de ses sous-tâches ouvertes. Une sous-tâche
/// dont la parente n'est pas affichée est une ligne à part.
List<TaskLine> nestTasks(List<Task> open, TaskSort sort) {
  final ids = {for (final t in open) t.id};
  final children = <String, List<Task>>{};
  final roots = <Task>[];
  for (final t in open) {
    if (t.parentId != null && ids.contains(t.parentId)) {
      (children[t.parentId!] ??= []).add(t);
    } else {
      roots.add(t);
    }
  }
  roots.sort(taskComparator(sort));
  return [
    for (final root in roots) ...[
      (task: root, child: false),
      for (final c in [
        ...?children[root.id],
      ]..sort(taskComparator(TaskSort.google)))
        (task: c, child: true),
    ],
  ];
}

/// Regroupe par jour d'échéance de la tâche principale : « En retard »,
/// chaque jour, puis « Sans date ».
List<TaskGroup> groupByDay(List<Task> open, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final groups = <TaskGroup>[];
  String? currentKey;
  for (final line in nestTasks(open, TaskSort.due)) {
    if (!line.child) {
      final due = line.task.dueAt;
      final day = due == null ? null : DateTime(due.year, due.month, due.day);
      final overdue = day != null && day.isBefore(today);
      final title = overdue ? tr('dayGroup.overdue') : dayGroupLabel(day, now);
      if (title != currentKey) {
        currentKey = title;
        groups.add((title: title, overdue: overdue, lines: []));
      }
    }
    groups.last.lines.add(line);
  }
  return groups;
}

/// En-tête d'un jour : « Aujourd'hui mar. 24 nov. », « Lundi 30 nov. »,
/// « Sans date ».
String dayGroupLabel(DateTime? day, DateTime now) {
  if (day == null) return tr('dayGroup.undated');
  final today = DateTime(now.year, now.month, now.day);
  final days = DateTime.utc(
    day.year,
    day.month,
    day.day,
  ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
  final yearSuffix = day.year == now.year ? '' : ' y';
  final short = days == 0 || days == 1;
  final text = DateFormat(
    '${short ? 'EEE' : 'EEEE'} ${L10n.dayPattern} MMM$yearSuffix',
    L10n.locale,
  ).format(day);
  if (short) {
    return tr(days == 0 ? 'dayGroup.today' : 'dayGroup.tomorrow', {
      'date': text,
    });
  }
  return text[0].toUpperCase() + text.substring(1);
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
