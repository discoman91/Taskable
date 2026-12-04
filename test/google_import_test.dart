import 'package:flutter_test/flutter_test.dart';
import 'package:googleapis/tasks/v1.dart' as g;
import 'package:taskable/sync/google_tasks_import.dart';

void main() {
  test('échéance Google : seul le jour compte', () {
    expect(googleDueDay('2026-12-04T00:00:00.000Z'), DateTime(2026, 12, 4));
    expect(googleDueDay(null), isNull);
  });

  test('import : identifiants stables, tâches supprimées ignorées', () {
    final remote = [
      (
        list: g.TaskList(id: 'L', title: 'Courses'),
        tasks: [
          g.Task(id: 'a', title: 'Pain', status: 'needsAction'),
          g.Task(id: 'b', title: 'Lait', status: 'completed'),
        ],
      ),
    ];
    final plan = planImport(
      remote,
      lists: const [],
      tasks: const [],
      ignored: {'b'},
      now: DateTime(2026, 12, 4),
    );
    expect(plan.tasks.map((t) => t.id), ['g_a']);
    expect(plan.added, 1);
  });
}
