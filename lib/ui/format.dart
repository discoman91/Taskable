import 'package:intl/intl.dart';

import '../data/database.dart';
import '../data/recurrence.dart';
import '../l10n/l10n.dart';

int _daysFrom(DateTime d, DateTime now) => DateTime.utc(
  d.year,
  d.month,
  d.day,
).difference(DateTime.utc(now.year, now.month, now.day)).inDays;

String _capitalize(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// « lun. 24 nov. » (année ajoutée si elle diffère).
String shortDay(DateTime d) => DateFormat(
  d.year == DateTime.now().year
      ? 'EEE ${L10n.dayPattern} MMM'
      : 'EEE ${L10n.dayPattern} MMM y',
  L10n.locale,
).format(d);

/// « Aujourd'hui 14:30 », « Demain 09:00 », « lun. 24 nov. 18:00 »…
String formatDue(DateTime d) {
  final time = L10n.timeFormat().format(d);
  return switch (_daysFrom(d, DateTime.now())) {
    0 => tr('date.todayAt', {'time': time}),
    1 => tr('date.tomorrowAt', {'time': time}),
    -1 => tr('date.yesterdayAt', {'time': time}),
    _ => '${shortDay(d)} $time',
  };
}

/// Échéance d'une tâche : jour, et heure si elle en a une ; vide sans date.
String formatTaskDue(Task task) {
  final due = task.dueAt;
  if (due == null) return '';
  if (task.hasTime) return formatDue(due);
  return switch (_daysFrom(due, DateTime.now())) {
    0 => tr('date.today'),
    1 => tr('date.tomorrow'),
    _ => _capitalize(shortDay(due)),
  };
}

/// Jour avec le nom complet de la semaine : « Lundi 24 nov. ».
String dayLabel(DateTime d, {required DateTime now}) => _capitalize(
  DateFormat(
    d.year == now.year
        ? 'EEEE ${L10n.dayPattern} MMM'
        : 'EEEE ${L10n.dayPattern} MMM y',
    L10n.locale,
  ).format(d),
);

/// « Aujourd'hui », « Demain », « Dans 3 jours » (« Passé » avant aujourd'hui).
String relativeDayLabel(DateTime d, {required DateTime now}) {
  final days = _daysFrom(d, now);
  return switch (days) {
    < 0 => tr('date.past'),
    0 => tr('date.today'),
    1 => tr('date.tomorrow'),
    _ => tr('date.inDays', {'n': days}),
  };
}

/// Jours de la semaine, du lundi (index 0) au dimanche.
List<String> get weekDayShort => tr('weekDays.letters').split(',');
List<String> get weekDayAbbr => tr('weekDays.abbr').split(',');

/// Premier jour de la semaine ([DateTime.weekday]).
class WeekStart {
  WeekStart._();

  static int first = DateTime.monday;
}

/// Index des jours (0 = lundi … 6 = dimanche) dans l'ordre d'affichage.
List<int> weekDayOrder([int? first]) {
  final start = (first ?? WeekStart.first) - 1;
  return [for (var i = 0; i < 7; i++) (start + i) % 7];
}

/// Nom complet d'un jour ([DateTime.weekday]).
String weekDayName(int weekday) =>
    // Le 2 novembre 2026 est un lundi.
    _capitalize(
      DateFormat('EEEE', L10n.locale).format(DateTime(2026, 11, 1 + weekday)),
    );

/// « Tous les jours », « En semaine », « Le week-end » ou « lun., mer. ».
String repeatDaysLabel(int? days) {
  final mask = effectiveDays(days);
  if (mask == allWeekDays) return tr('repeatDays.everyDay');
  if (mask == 0x1F) return tr('repeatDays.weekdays');
  if (mask == 0x60) return tr('repeatDays.weekend');
  final abbr = weekDayAbbr;
  return [
    for (final i in weekDayOrder())
      if (mask & (1 << i) != 0) abbr[i],
  ].join(', ');
}

/// Alerte avant l'échéance (minutes, null : aucune).
Map<int?, String> get reminderLabels => {
  null: tr('reminder.none'),
  0: tr('reminder.atDue'),
  10: tr('reminder.10min'),
  30: tr('reminder.30min'),
  60: tr('reminder.1h'),
  1440: tr('reminder.1day'),
};

Map<Repeat, String> get repeatLabels => {
  Repeat.none: tr('repeat.none'),
  Repeat.daily: tr('repeat.everyDay'),
  Repeat.weekly: tr('repeat.weekly'),
  Repeat.monthly: tr('repeat.monthly'),
  Repeat.yearly: tr('repeat.yearly'),
};

/// Heure « 09:00 » d'une minute depuis minuit.
String minuteLabel(int minute) =>
    L10n.timeFormat().format(DateTime(2000, 1, 1, 0, minute));
