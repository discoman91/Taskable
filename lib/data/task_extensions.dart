import '../l10n/l10n.dart';
import 'database.dart';

extension TaskInfo on Task {
  bool get isRecurring => repeat != Repeat.none && dueAt != null;

  /// En retard : date passée (ou heure passée si la tâche en a une).
  bool isOverdue(DateTime now) {
    final due = dueAt;
    if (done || due == null) return false;
    if (hasTime) return due.isBefore(now);
    return due.isBefore(DateTime(now.year, now.month, now.day));
  }

  /// Instant de l'alerte (heure [allDayMinute] sans heure d'échéance).
  DateTime? alertAt(int allDayMinute) {
    final due = dueAt, before = remindBeforeMinutes;
    if (done || due == null || before == null) return null;
    final base = hasTime
        ? due
        : DateTime(due.year, due.month, due.day, 0, allDayMinute);
    return base.subtract(Duration(minutes: before));
  }

  String get displayTitle => title.isEmpty ? tr('task.untitled') : title;
}

extension ListInfo on TaskList {
  String get label => name.isEmpty ? tr('list.default') : name;
}
