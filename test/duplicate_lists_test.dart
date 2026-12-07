import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:googleapis/tasks/v1.dart' as g;
import 'package:taskable/data/database.dart';
import 'package:taskable/data/duplicate_lists.dart';
import 'package:taskable/sync/google_tasks_import.dart';

TaskList list(String id, String name, {String? googleId}) =>
    AppDatabase.initialList().copyWith(
      id: id,
      name: name,
      googleId: Value(googleId),
    );

void main() {
  final now = DateTime(2026, 12, 4);

  test('listes de même nom : celle de Google est gardée', () {
    final merge = mergeSameNameLists(
      [
        list(defaultListId, ''),
        list('g_L', 'mes tâches ', googleId: 'L'),
        list('x', 'Courses'),
      ],
      const [],
      label: (l) => l.name.isEmpty ? 'Mes tâches' : l.name,
      now: now,
    );
    expect(merge.moved, {defaultListId: 'g_L'});
    expect(merge.lists.single.deleted, isTrue);
  });

  test('import : une liste fusionnée n’est pas recréée', () {
    final plan = planImport(
      [
        (list: g.TaskList(id: 'B', title: 'Courses'), tasks: [g.Task(id: 'a')]),
      ],
      lists: [
        list('g_A', 'Courses', googleId: 'A'),
        list('g_B', 'Courses', googleId: 'B').copyWith(deleted: true),
      ],
      tasks: const [],
      now: now,
    );
    expect(plan.lists, isEmpty);
    expect(plan.tasks.single.listId, 'g_A');
  });
}
