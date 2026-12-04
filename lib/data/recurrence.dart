import 'database.dart';

/// Tous les jours de la semaine (bit 0 = lundi … bit 6 = dimanche).
const allWeekDays = 0x7F;

int effectiveDays(int? days) =>
    days == null || days & allWeekDays == 0 ? allWeekDays : days & allWeekDays;

/// Même heure, [days] jours plus tard (juste au changement d'heure).
DateTime _addDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days, d.hour, d.minute);

/// [months] mois plus tard, au jour [anchor] ramené à la fin du mois.
DateTime _addMonths(DateTime d, int months, int anchor) {
  final last = DateTime(d.year, d.month + months + 1, 0).day;
  return DateTime(
    d.year,
    d.month + months,
    anchor < last ? anchor : last,
    d.hour,
    d.minute,
  );
}

/// Échéance qui suit [from], ou null sans répétition.
DateTime? nextOccurrence(
  DateTime from, {
  required Repeat repeat,
  int interval = 1,
  int? days,
}) {
  final step = interval < 1 ? 1 : interval;
  switch (repeat) {
    case Repeat.none:
      return null;
    case Repeat.daily:
      return _addDays(from, step);
    case Repeat.weekly:
      if (days == null || days & allWeekDays == 0) {
        return _addDays(from, 7 * step);
      }
      // Jour coché suivant dans la semaine (du lundi au dimanche).
      for (var weekday = from.weekday + 1; weekday <= 7; weekday++) {
        if (days & (1 << (weekday - 1)) != 0) {
          return _addDays(from, weekday - from.weekday);
        }
      }
      // Sinon : premier jour coché, [step] semaines plus tard.
      final monday = 1 - from.weekday + 7 * step;
      for (var i = 0; i < 7; i++) {
        if (days & (1 << i) != 0) return _addDays(from, monday + i);
      }
      return null;
    case Repeat.monthly:
      return _addMonths(from, step, days ?? from.day);
    case Repeat.yearly:
      return _addMonths(from, 12 * step, days ?? from.day);
  }
}

/// Prochaine échéance d'une tâche répétée achevée à [now] : les occurrences
/// des jours passés sont sautées. Null : la répétition est finie. `consumed` :
/// nombre d'occurrences consommées (pour la fin « après n fois »).
({DateTime due, int consumed})? rollForward(Task task, DateTime now) {
  final base = task.seriesDueAt ?? task.dueAt;
  if (base == null || task.repeat == Repeat.none) return null;
  final today = DateTime(now.year, now.month, now.day);
  var due = base;
  var consumed = 0;
  do {
    final next = nextOccurrence(
      due,
      repeat: task.repeat,
      interval: task.repeatInterval,
      days: task.repeatDays,
    );
    if (next == null) return null;
    due = next;
    consumed++;
    final count = task.repeatCount;
    if (count != null && consumed >= count) return null;
  } while (due.isBefore(today) && consumed < 5000);
  final until = task.repeatUntil;
  if (until != null &&
      due.isAfter(DateTime(until.year, until.month, until.day, 23, 59, 59))) {
    return null;
  }
  return (due: due, consumed: consumed);
}
