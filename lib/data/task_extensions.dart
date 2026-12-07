import '../l10n/l10n.dart';
import 'database.dart';

extension TaskInfo on Task {
  String get displayTitle => title.isEmpty ? tr('task.untitled') : title;
}

extension ListInfo on TaskList {
  String get label => name.isEmpty ? tr('list.default') : name;
}
