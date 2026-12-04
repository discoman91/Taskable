import 'package:flutter_test/flutter_test.dart';
import 'package:taskable/data/database.dart';
import 'package:taskable/sync/merge.dart';

void main() {
  test('la modification la plus récente l\'emporte', () {
    final old = AppDatabase.initialList();
    final renamed = old.copyWith(name: 'Maison', updatedAt: DateTime(2026));
    final local = SyncData(lists: [old], tasks: const [], ignoredGoogle: {'a'});
    final remote = SyncData(
      lists: [renamed],
      tasks: const [],
      ignoredGoogle: {'b'},
    );
    final merged = local.merge(remote);
    expect(merged.lists.single.name, 'Maison');
    expect(merged.ignoredGoogle, {'a', 'b'});
  });
}
