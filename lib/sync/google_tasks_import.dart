import 'dart:convert';

import 'package:googleapis/tasks/v1.dart' as g;
import 'package:http/http.dart' as http;

import '../data/database.dart';
import '../data/duplicate_lists.dart';
import '../data/lists.dart';

/// Une liste Google Tasks et toutes ses tâches.
typedef GoogleList = ({g.TaskList list, List<g.Task> tasks});

/// Lit toutes les listes et toutes les tâches (terminées, masquées et
/// attribuées comprises), page par page.
Future<List<GoogleList>> fetchGoogleTasks(http.Client client) async {
  final api = g.TasksApi(client);
  final lists = <g.TaskList>[];
  String? page;
  do {
    final result = await api.tasklists.list(maxResults: 100, pageToken: page);
    lists.addAll(result.items ?? const []);
    page = result.nextPageToken;
  } while (page != null);

  final all = <GoogleList>[];
  for (final list in lists) {
    final tasks = <g.Task>[];
    do {
      final result = await api.tasks.list(
        list.id!,
        maxResults: 100,
        pageToken: page,
        showCompleted: true,
        showHidden: true,
        showAssigned: true,
        showDeleted: false,
      );
      tasks.addAll(result.items ?? const []);
      page = result.nextPageToken;
    } while (page != null);
    all.add((list: list, tasks: tasks));
  }
  return all;
}

/// Résultat d'un import : ce qu'il faut écrire en base.
class ImportResult {
  final lists = <TaskList>[];
  final tasks = <Task>[];
  var added = 0;
  var updated = 0;
}

/// Date d'échéance de Google : seul le jour compte (heure non transmise).
DateTime? googleDueDay(String? due) {
  final d = due == null ? null : DateTime.tryParse(due)?.toUtc();
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

DateTime? _instant(String? value) =>
    value == null ? null : DateTime.tryParse(value)?.toLocal();

/// Prépare l'import de [remote] dans les listes et tâches locales.
///
/// Identifiants déduits de ceux de Google (`g_…`) : deux appareils qui
/// importent ne créent pas de doublons. Une tâche inchangée chez Google n'est
/// pas touchée ; modifiée chez Google, elle reprend les champs Google et garde
/// ceux propres à Taskable (heure, répétition, étoile, alerte).
ImportResult planImport(
  List<GoogleList> remote, {
  required List<TaskList> lists,
  required List<Task> tasks,
  Set<String> ignored = const {},
  required DateTime now,
}) {
  final result = ImportResult();
  final listByGoogle = {
    for (final l in lists)
      if (l.googleId != null) l.googleId!: l,
  };
  final taskByGoogle = {
    for (final t in tasks)
      if (t.googleId != null) t.googleId!: t,
  };
  var colorIndex = lists.length;
  for (final entry in remote) {
    final googleListId = entry.list.id!;
    final title = entry.list.title ?? '';
    var list = listByGoogle[googleListId];
    // Liste supprimée (fusionnée) dont une autre porte le nom : ses tâches y
    // vont, elle n'est pas recréée.
    final twin = list?.deleted != true
        ? null
        : lists
              .where(
                (l) => !l.deleted && listNameKey(l.name) == listNameKey(title),
              )
              .firstOrNull;
    if (twin != null) {
      list = twin;
    } else if (list == null || list.deleted) {
      list = TaskList(
        id: list?.id ?? 'g_$googleListId',
        name: title,
        icon: list?.icon ?? 'checklist',
        color: list?.color ?? listColors[colorIndex++ % listColors.length],
        googleId: googleListId,
        deleted: false,
        createdAt: list?.createdAt ?? now,
        updatedAt: now,
      );
      result.lists.add(list);
    } else if (list.name != title) {
      list = list.copyWith(name: title, updatedAt: now);
      result.lists.add(list);
    }

    String? localId(String? googleId) =>
        googleId == null ? null : taskByGoogle[googleId]?.id ?? 'g_$googleId';

    for (final item in entry.tasks) {
      final id = item.id;
      if (id == null || item.deleted == true || ignored.contains(id)) continue;
      final old = taskByGoogle[id];
      if (old != null && (old.deleted || old.googleUpdated == item.updated)) {
        continue;
      }
      final done = item.status == 'completed';
      final day = googleDueDay(item.due);
      // Heure choisie dans Taskable : gardée.
      final timed = day != null && (old?.hasTime ?? false);
      final due = timed
          ? DateTime(
              day.year,
              day.month,
              day.day,
              old!.dueAt!.hour,
              old.dueAt!.minute,
            )
          : day;
      final links = [
        for (final l in item.links ?? const <g.TaskLinks>[])
          {'type': l.type, 'description': l.description, 'link': l.link},
      ];
      final info = item.assignmentInfo;
      result.tasks.add(
        Task(
          id: old?.id ?? 'g_$id',
          listId: list.id,
          parentId: localId(item.parent),
          title: item.title ?? '',
          notes: item.notes ?? '',
          dueAt: due,
          hasTime: timed,
          done: done,
          completedAt: done ? _instant(item.completed) : null,
          starred: old?.starred ?? false,
          repeat: due == null ? Repeat.none : old?.repeat ?? Repeat.none,
          repeatInterval: old?.repeatInterval ?? 1,
          repeatDays: old?.repeatDays,
          repeatUntil: old?.repeatUntil,
          repeatCount: old?.repeatCount,
          seriesDueAt: null,
          remindBeforeMinutes: due == null
              ? null
              : old == null || old.dueAt == null
              ? 0
              : old.remindBeforeMinutes,
          position: item.position,
          googleId: id,
          googleUpdated: item.updated,
          links: links.isEmpty ? null : jsonEncode(links),
          webViewLink: item.webViewLink,
          assignment: info == null
              ? null
              : jsonEncode({
                  'surface': info.surfaceType,
                  'link': info.linkToTask,
                }),
          deleted: false,
          createdAt: old?.createdAt ?? _instant(item.updated) ?? now,
          updatedAt: now,
        ),
      );
      old == null ? result.added++ : result.updated++;
    }
  }
  return result;
}
