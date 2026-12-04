import 'package:material_ui/material_ui.dart';

import 'format.dart';
import '../l10n/l10n.dart';
import 'settings_style.dart';

const _itemExtent = 44.0;
const _visibleItems = 7;

/// Sélecteur d'heure à roues (heures et minutes qui défilent en boucle,
/// bande de sélection au milieu, ✕ / ✓ en bas), au format 24 h.
/// [day] : jour concerné, affiché en haut avec son nom (« Lundi 24 nov. »).
/// [minuteStep] : pas de la roue des minutes (réglage « Pas des minutes »).
/// Retourne l'heure choisie, ou null si l'utilisateur annule.
Future<TimeOfDay?> showWheelTimePicker(
  BuildContext context, {
  required TimeOfDay initial,
  DateTime? day,
  int minuteStep = 5,
}) {
  return showScaledDialog<TimeOfDay>(
    context: context,
    builder: (_) =>
        _WheelTimePicker(initial: initial, day: day, minuteStep: minuteStep),
  );
}

class _WheelTimePicker extends StatefulWidget {
  const _WheelTimePicker({
    required this.initial,
    this.day,
    required this.minuteStep,
  });
  final TimeOfDay initial;
  final DateTime? day;
  final int minuteStep;

  @override
  State<_WheelTimePicker> createState() => _WheelTimePickerState();
}

class _WheelTimePickerState extends State<_WheelTimePicker> {
  late final int minuteStep = widget.minuteStep;
  late final int minuteCount = 60 ~/ minuteStep;
  late int _hour = widget.initial.hour;
  // Minute arrondie au pas le plus proche, sans passer à l'heure suivante
  // (14:58 donne 14:55).
  late int _minuteIndex = ((widget.initial.minute / minuteStep).round()).clamp(
    0,
    minuteCount - 1,
  );

  // Position de départ loin du début pour pouvoir défiler dans les deux sens.
  late final _hours = FixedExtentScrollController(
    initialItem: 24 * 100 + _hour,
  );
  late final _minutes = FixedExtentScrollController(
    initialItem: minuteCount * 100 + _minuteIndex,
  );

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final day = widget.day;
    return WheelPickerDialog(
      header: day == null
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Text(
                dayLabel(day, now: DateTime.now()),
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
      wheels: [
        PickerWheel(
          controller: _hours,
          count: 24,
          selected: _hour,
          label: L10n.hourLabel,
          onChanged: (i) => setState(() => _hour = i),
        ),
        PickerWheel(
          controller: _minutes,
          count: minuteCount,
          selected: _minuteIndex,
          label: (i) => (i * minuteStep).toString().padLeft(2, '0'),
          onChanged: (i) => setState(() => _minuteIndex = i),
        ),
      ],
      onConfirm: () => Navigator.of(
        context,
      ).pop(TimeOfDay(hour: _hour, minute: _minuteIndex * minuteStep)),
    );
  }
}

/// Cadre commun des sélecteurs à roues : [header] éventuel, roues côte à
/// côte (largeurs relatives [flex], 1 par défaut), bande de sélection au
/// milieu, ✕ / ✓ en bas. [onConfirm] null : ✓ désactivé.
class WheelPickerDialog extends StatelessWidget {
  const WheelPickerDialog({
    super.key,
    this.header,
    required this.wheels,
    this.flex,
    required this.onConfirm,
    this.width = 240,
  });

  final Widget? header;
  final List<Widget> wheels;
  final List<int>? flex;
  final VoidCallback? onConfirm;
  final double width;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Dialog(
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (header case final header?) ...[
              header,
              Divider(height: 1, color: scheme.outlineVariant),
            ],
            WheelBand(wheels: wheels, flex: flex),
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
                    onPressed: onConfirm,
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

/// Roues côte à côte, bande de sélection derrière la valeur choisie.
/// [visibleItems] : nombre de valeurs visibles (7 dans les fenêtres, moins
/// dans la fiche du rappel).
/// [selectionOnTop] : bande sur la première ligne, suivie des valeurs
/// suivantes ; celles d'avant sont masquées (fiche d'un nouveau rappel : pas
/// de lignes vides au-dessus d'« Aujourd'hui »).
/// [bandColor] : couleur de la bande (par défaut la couleur principale).
class WheelBand extends StatelessWidget {
  const WheelBand({
    super.key,
    required this.wheels,
    this.flex,
    this.visibleItems = _visibleItems,
    this.selectionOnTop = false,
    this.bandColor,
  });

  final List<Widget> wheels;
  final List<int>? flex;
  final int visibleItems;
  final bool selectionOnTop;
  final Color? bandColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Bande en haut : roues deux fois plus hautes (sélection toujours au
    // milieu), dont seule la moitié basse est montrée.
    final rows = selectionOnTop ? 2 * visibleItems - 1 : visibleItems;
    final band = SizedBox(
      height: _itemExtent * rows,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Bande de sélection, derrière les roues.
          Container(
            height: _itemExtent,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: bandColor ?? scheme.primary,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          Row(
            children: [
              for (final (i, wheel) in wheels.indexed) ...[
                if (i > 0)
                  VerticalDivider(width: 1, color: scheme.outlineVariant),
                Expanded(flex: flex?[i] ?? 1, child: wheel),
              ],
            ],
          ),
        ],
      ),
    );
    if (!selectionOnTop) return band;
    return SizedBox(
      height: _itemExtent * visibleItems,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.bottomCenter,
          minHeight: _itemExtent * rows,
          maxHeight: _itemExtent * rows,
          child: band,
        ),
      ),
    );
  }
}

/// Roue d'un sélecteur : [count] valeurs, qui défilent en boucle si
/// [looping] (la position du contrôleur est alors prise modulo [count]).
/// Un appui sur une valeur la sélectionne.
class PickerWheel extends StatelessWidget {
  const PickerWheel({
    super.key,
    required this.controller,
    required this.count,
    required this.selected,
    required this.label,
    required this.onChanged,
    this.looping = true,
  });

  final FixedExtentScrollController controller;
  final int count;
  final int selected;
  final String Function(int) label;
  final ValueChanged<int> onChanged;
  final bool looping;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.titleMedium;

    Widget item(int i) => GestureDetector(
      onTap: () => controller.animateToItem(
        looping
            ? controller.selectedItem - (controller.selectedItem % count) + i
            : i,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          // Libellé long (jour de la semaine) : réduit plutôt que coupé.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label(i),
              style: style?.copyWith(
                color: i == selected ? scheme.onPrimary : scheme.onSurface,
                fontWeight: i == selected ? FontWeight.w600 : null,
              ),
            ),
          ),
        ),
      ),
    );

    return ListWheelScrollView.useDelegate(
      controller: controller,
      itemExtent: _itemExtent,
      physics: const FixedExtentScrollPhysics(),
      // Roue « plate », comme une liste qui défile.
      diameterRatio: 100,
      overAndUnderCenterOpacity: 0.85,
      onSelectedItemChanged: (i) => onChanged(looping ? i % count : i),
      childDelegate: looping
          ? ListWheelChildLoopingListDelegate(
              children: [for (var i = 0; i < count; i++) item(i)],
            )
          : ListWheelChildBuilderDelegate(
              childCount: count,
              builder: (_, i) => item(i),
            ),
    );
  }
}
