import 'package:material_ui/material_ui.dart';

import 'format.dart';
import 'wheel_time_picker.dart';
import '../l10n/l10n.dart';

/// Nombre de jours proposés, à partir d'aujourd'hui.
const _dayCount = 366;

/// Sélecteur de date et d'heure à roues (bouton « Autres… » du report,
/// échéance d'un rappel existant) : jour avec son nom (« Lundi 24 nov. »),
/// heures et minutes. Les jours vont d'aujourd'hui à un an. Une heure déjà
/// passée ne peut pas être validée.
/// Retourne l'instant choisi, ou null si l'utilisateur annule.
/// [minuteStep] : pas de la roue des minutes (réglage « Pas des minutes »).
Future<DateTime?> showWheelDateTimePicker(
  BuildContext context, {
  required DateTime initial,
  int minuteStep = 5,
}) {
  return showDialog<DateTime>(
    context: context,
    builder: (_) =>
        _WheelDateTimePicker(initial: initial, minuteStep: minuteStep),
  );
}

class _WheelDateTimePicker extends StatefulWidget {
  const _WheelDateTimePicker({required this.initial, required this.minuteStep});
  final DateTime initial;
  final int minuteStep;

  @override
  State<_WheelDateTimePicker> createState() => _WheelDateTimePickerState();
}

class _WheelDateTimePickerState extends State<_WheelDateTimePicker> {
  late DateTime _value = DateTimeWheels.snap(widget.initial, widget.minuteStep);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final past = !_value.isAfter(DateTime.now());
    return Dialog(
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DateTimeWheels(
              initial: widget.initial,
              minuteStep: widget.minuteStep,
              onChanged: (v) => setState(() => _value = v),
            ),
            Divider(height: 1, color: scheme.outlineVariant),
            // Annuler à gauche, valider à droite.
            Row(
              children: [
                Expanded(
                  child: IconButton(
                    tooltip: tr('common.cancel'),
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                Expanded(
                  child: IconButton(
                    tooltip: tr('common.validate'),
                    icon: const Icon(Icons.check),
                    onPressed: past
                        ? null
                        : () => Navigator.of(context).pop(_value),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Roues jour + heures + minutes, avec en tête l'instant choisi (« Lundi
/// 24 nov. à 10:05 », « dans 2 h » ou « Heure déjà passée » en rouge) et
/// le bouton calendrier.
/// Utilisées dans la fenêtre [showWheelDateTimePicker] et directement dans
/// la fiche d'un nouveau rappel. [onChanged] reçoit chaque nouvel instant
/// (pas l'instant de départ, qui vaut [snap] de [initial]).
class DateTimeWheels extends StatefulWidget {
  const DateTimeWheels({
    super.key,
    required this.initial,
    required this.onChanged,
    this.minuteStep = 5,
    this.visibleItems = 7,
    this.showHeader = true,
    this.selectionOnTop = false,
  });

  final DateTime initial;
  final ValueChanged<DateTime> onChanged;
  final int minuteStep;

  /// Valeurs visibles par roue (7 dans la fenêtre, moins dans la fiche).
  final int visibleItems;

  /// Faux : les roues seules, sans l'en-tête (fiche d'un nouveau rappel, dont
  /// le calendrier est dans la barre du haut : [DateTimeWheelsState.pickDay]).
  final bool showHeader;

  /// Bande de sélection sur la première ligne, sans les lignes vides
  /// au-dessus d'« Aujourd'hui » (fiche d'un nouveau rappel, [WheelBand]).
  final bool selectionOnTop;

  /// Instant réellement affiché par les roues pour [initial] : jour ramené
  /// entre aujourd'hui et un an, minutes arrondies en dessous au pas.
  static DateTime snap(DateTime initial, int minuteStep) {
    final today = DateUtils.dateOnly(DateTime.now());
    final dayIndex = DateUtils.dateOnly(
      initial,
    ).difference(today).inDays.clamp(0, _dayCount - 1);
    final minute = (initial.minute ~/ minuteStep) * minuteStep;
    return DateTime(
      today.year,
      today.month,
      today.day + dayIndex,
      initial.hour,
      minute,
    );
  }

  @override
  State<DateTimeWheels> createState() => DateTimeWheelsState();
}

class DateTimeWheelsState extends State<DateTimeWheels> {
  final DateTime _today = DateUtils.dateOnly(DateTime.now());
  late final int _minuteStep = widget.minuteStep;
  late final int _minuteCount = 60 ~/ _minuteStep;

  late int _day = DateUtils.dateOnly(
    widget.initial,
  ).difference(_today).inDays.clamp(0, _dayCount - 1);
  late int _hour = widget.initial.hour;
  late int _minuteIndex = (widget.initial.minute ~/ _minuteStep).clamp(
    0,
    _minuteCount - 1,
  );

  late final _days = FixedExtentScrollController(initialItem: _day);
  // Position de départ loin du début pour pouvoir défiler dans les deux sens.
  late final _hours = FixedExtentScrollController(
    initialItem: 24 * 100 + _hour,
  );
  late final _minutes = FixedExtentScrollController(
    initialItem: _minuteCount * 100 + _minuteIndex,
  );

  @override
  void dispose() {
    _days.dispose();
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  /// Jour [i] de la roue ; construit par le calendrier (et non par +24 h)
  /// pour rester juste au changement d'heure.
  DateTime _dayAt(int i) => DateTime(_today.year, _today.month, _today.day + i);

  DateTime get _value {
    final day = _dayAt(_day);
    return DateTime(
      day.year,
      day.month,
      day.day,
      _hour,
      _minuteIndex * _minuteStep,
    );
  }

  /// Petit calendrier : choix d'un jour dans un agenda mensuel, puis la
  /// roue des jours s'y place (l'heure ne change pas).
  Future<void> pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dayAt(_day),
      firstDate: _today,
      lastDate: _dayAt(_dayCount - 1),
    );
    if (picked == null || !mounted) return;
    final index = DateUtils.dateOnly(
      picked,
    ).difference(_today).inDays.clamp(0, _dayCount - 1);
    _set(() => _day = index);
    _days.jumpToItem(index);
  }

  void _set(VoidCallback change) {
    setState(change);
    widget.onChanged(_value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final now = DateTime.now();
    final value = _value;
    final past = !value.isAfter(now);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.showHeader) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              children: [
                Text(
                  tr('wheel.dayAt', {
                    'day': dayLabel(value, now: now),
                    'time': L10n.timeFormat().format(value),
                  }),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        past
                            ? tr('wheel.past')
                            : relativeDayLabel(value, now: now),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: past ? scheme.error : scheme.outline,
                        ),
                      ),
                    ),
                    // Agenda du mois pour choisir un jour lointain d'un coup.
                    IconButton(
                      icon: const Icon(Icons.calendar_month_outlined),
                      iconSize: 20,
                      visualDensity: VisualDensity.compact,
                      tooltip: tr('wheel.calendar'),
                      onPressed: pickDay,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
        ],
        WheelBand(
          visibleItems: widget.visibleItems,
          selectionOnTop: widget.selectionOnTop,
          // Heure déjà passée : bande grisée (elle ne peut être validée ;
          // avant le 02/12/2026 : rouge, devenu rose).
          bandColor: past ? scheme.outline : null,
          flex: const [3, 1, 1],
          wheels: [
            PickerWheel(
              controller: _days,
              count: _dayCount,
              looping: false,
              selected: _day,
              label: (i) => dayLabel(_dayAt(i), now: now),
              onChanged: (i) => _set(() => _day = i),
            ),
            PickerWheel(
              controller: _hours,
              count: 24,
              selected: _hour,
              label: L10n.hourLabel,
              onChanged: (i) => _set(() => _hour = i),
            ),
            PickerWheel(
              controller: _minutes,
              count: _minuteCount,
              selected: _minuteIndex,
              label: (i) => (i * _minuteStep).toString().padLeft(2, '0'),
              onChanged: (i) => _set(() => _minuteIndex = i),
            ),
          ],
        ),
      ],
    );
  }
}
