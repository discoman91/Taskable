import 'package:intl/intl.dart';

import '../l10n/l10n.dart';

int _daysFrom(DateTime d, DateTime now) => DateTime.utc(
  d.year,
  d.month,
  d.day,
).difference(DateTime.utc(now.year, now.month, now.day)).inDays;

/// « lun. 24 nov. » (année ajoutée si elle diffère).
String shortDay(DateTime d) => DateFormat(
  d.year == DateTime.now().year
      ? 'EEE ${L10n.dayPattern} MMM'
      : 'EEE ${L10n.dayPattern} MMM y',
  L10n.locale,
).format(d);

/// « Aujourd'hui 14:30 », « Hier 09:00 », « lun. 24 nov. 18:00 »…
String formatDue(DateTime d) {
  final time = L10n.timeFormat().format(d);
  return switch (_daysFrom(d, DateTime.now())) {
    0 => tr('date.todayAt', {'time': time}),
    1 => tr('date.tomorrowAt', {'time': time}),
    -1 => tr('date.yesterdayAt', {'time': time}),
    _ => '${shortDay(d)} $time',
  };
}
