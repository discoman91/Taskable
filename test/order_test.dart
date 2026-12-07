import 'package:flutter_test/flutter_test.dart';
import 'package:taskable/data/database.dart';
import 'package:taskable/ui/day_groups.dart';

Task task(String id) => Task(
  id: id,
  listId: 'l',
  title: id,
  notes: '',
  hasTime: false,
  done: false,
  starred: false,
  repeat: Repeat.none,
  repeatInterval: 1,
  deleted: false,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

void main() {
  final column = [task('a'), task('b'), task('c')];
  List<String> place(Task moved, String? target) => [
    for (final t in placeTask(column, moved, target)) t.id,
  ];

  test('rangement : la tâche prend la place visée', () {
    expect(place(column[0], 'c'), ['b', 'c', 'a']);
    expect(place(column[2], 'a'), ['c', 'a', 'b']);
    expect(place(column[0], null), ['b', 'c', 'a']);
    expect(place(task('x'), 'b'), ['a', 'x', 'b', 'c']);
  });
}
