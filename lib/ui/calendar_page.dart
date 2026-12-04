import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app.dart' show appColor;
import '../data/database.dart';
import '../data/recurrence.dart';
import '../data/task_store.dart';
import '../l10n/l10n.dart';
import 'day_groups.dart';
import 'format.dart';
import 'system_insets.dart';
import 'task_actions.dart';
import 'task_list.dart';
import 'two_columns.dart';

/// Tâches à faire de chaque jour entre [first] et [last] (compris). Une tâche
/// répétée apparaît à chacune de ses échéances.
Map<DateTime, List<Task>> occurrencesByDay(
  List<Task> tasks,
  DateTime first,
  DateTime last,
) {
  final result = <DateTime, List<Task>>{};
  final end = DateTime(last.year, last.month, last.day + 1);
  void add(DateTime at, Task task) {
    if (!at.isBefore(first) && at.isBefore(end)) {
      (result[DateTime(at.year, at.month, at.day)] ??= []).add(task);
    }
  }

  for (final t in tasks) {
    final due = t.dueAt;
    if (t.done || due == null) continue;
    add(due, t);
    if (t.repeat == Repeat.none) continue;
    var at = t.seriesDueAt ?? due;
    var count = t.repeatCount;
    final until = t.repeatUntil;
    for (var i = 0; i < 5000; i++) {
      if (count != null && --count <= 0) break;
      final next = nextOccurrence(
        at,
        repeat: t.repeat,
        interval: t.repeatInterval,
        days: t.repeatDays,
      );
      if (next == null || !next.isBefore(end)) break;
      if (until != null &&
          next.isAfter(
            DateTime(until.year, until.month, until.day, 23, 59, 59),
          )) {
        break;
      }
      at = next;
      if (at.isAfter(due)) add(at, t);
    }
  }
  for (final list in result.values) {
    list.sort(taskComparator(TaskSort.due));
  }
  return result;
}

/// Calendrier des tâches à faire (onglet du bas), comme celui de Snoozable :
/// mode Mois ou Semaine, un point par tâche, puis les tâches du jour choisi.
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key, this.bottomBar, this.onDayChanged});

  final Widget? bottomBar;

  /// Jour choisi (le « + » du menu du bas le reprend).
  final ValueChanged<DateTime>? onDayChanged;

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  static const _weekKey = 'calendar_week';

  bool _week = false;
  final DateTime _today = DateUtils.dateOnly(DateTime.now());
  late DateTime _selected = _today;
  final Set<String> _checked = {};

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _week = p.getBool(_weekKey) ?? false);
    });
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => widget.onDayChanged?.call(_selected),
    );
  }

  void _select(DateTime day) {
    setState(() => _selected = day);
    widget.onDayChanged?.call(day);
  }

  Future<void> _setWeekMode(bool week) async {
    setState(() => _week = week);
    (await SharedPreferences.getInstance()).setBool(_weekKey, week);
  }

  /// Période précédente (-1) ou suivante (+1) : une semaine ou un mois.
  void _move(int delta) {
    if (_week) {
      _select(
        DateTime(_selected.year, _selected.month, _selected.day + 7 * delta),
      );
    } else {
      final month = DateTime(_selected.year, _selected.month + delta);
      _select(
        month.year == _today.year && month.month == _today.month
            ? _today
            : month,
      );
    }
  }

  void _toggle(String id) => setState(() {
    if (!_checked.remove(id)) _checked.add(id);
  });

  @override
  Widget build(BuildContext context) {
    final store = context.watch<TaskStore>();
    final month = DateTime(_selected.year, _selected.month);
    final offset = (month.weekday - WeekStart.first) % 7;
    // Grille : semaines complètes à partir du premier jour de la semaine ;
    // mode semaine : la seule semaine du jour choisi.
    final gridStart = _week
        ? DateTime(
            _selected.year,
            _selected.month,
            _selected.day - (_selected.weekday - WeekStart.first) % 7,
          )
        : DateTime(month.year, month.month, 1 - offset);
    final weeks = _week
        ? 1
        : ((offset + DateUtils.getDaysInMonth(month.year, month.month)) / 7)
              .ceil();
    final gridEnd = DateTime(
      gridStart.year,
      gridStart.month,
      gridStart.day + weeks * 7 - 1,
    );
    final byDay = occurrencesByDay(store.tasks, gridStart, gridEnd);
    final selectedTasks = byDay[_selected] ?? const <Task>[];
    final theme = Theme.of(context);

    final grid = Column(
      children: [
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: false, label: Text(tr('calendar.month'))),
            ButtonSegment(value: true, label: Text(tr('calendar.week'))),
          ],
          selected: {_week},
          showSelectedIcon: false,
          onSelectionChanged: (s) => _setWeekMode(s.first),
        ),
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              onPressed: () => _move(-1),
            ),
            Expanded(
              child: Text(
                _week ? _weekLabel(gridStart) : _monthLabel(month),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: () => _move(1),
            ),
          ],
        ),
        Row(
          children: [
            for (final i in weekDayOrder())
              Expanded(
                child: Text(
                  weekDayAbbr[i],
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v.abs() > 100) _move(v < 0 ? 1 : -1);
          },
          child: Column(
            children: [
              for (var w = 0; w < weeks; w++)
                Row(
                  children: [
                    for (var d = 0; d < 7; d++)
                      Expanded(
                        child: _dayCell(
                          DateTime(
                            gridStart.year,
                            gridStart.month,
                            gridStart.day + w * 7 + d,
                          ),
                          byDay,
                          store,
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );

    final dayTitle = dayGroupLabel(_selected, DateTime.now());
    final day = Padding(
      padding: const EdgeInsets.only(top: 8),
      child: selectedTasks.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                '$dayTitle\n${tr('calendar.empty')}',
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.outline),
              ),
            )
          : TaskCard(
              group: (
                title: dayTitle,
                overdue: false,
                lines: [for (final t in selectedTasks) (task: t, child: false)],
              ),
              selectedIds: _checked,
              onToggle: _toggle,
            ),
    );

    final checked = [
      for (final t in store.tasks)
        if (_checked.contains(t.id) && !t.done) t,
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('calendar.title')),
        actions: [
          IconButton(
            icon: const Icon(Icons.today_outlined),
            tooltip: tr('date.today'),
            onPressed: () => _select(_today),
          ),
        ],
      ),
      bottomNavigationBar: checked.isEmpty
          ? widget.bottomBar
          : TaskActionBar(
              tasks: checked,
              onClose: () => setState(_checked.clear),
            ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final padding = withSystemInsets(
            context,
            const EdgeInsets.fromLTRB(8, 4, 8, 16),
          );
          if (constraints.maxWidth < twoColumnMinWidth) {
            return ListView(padding: padding, children: [grid, day]);
          }
          return Padding(
            padding: padding,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: SingleChildScrollView(child: grid)),
                const SizedBox(width: 16),
                Expanded(child: SingleChildScrollView(child: day)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _dayCell(
    DateTime day,
    Map<DateTime, List<Task>> byDay,
    TaskStore store,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final inMonth = _week || day.month == _selected.month;
    final isToday = day == _today;
    final isSelected = day == _selected;
    final colors = [
      for (final t in byDay[day] ?? const <Task>[])
        switch (store.listById(t.listId)) {
          final list? => Color(list.color),
          null => appColor,
        },
    ];
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => _select(day),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? appColor : null,
                border: isToday && !isSelected
                    ? Border.all(color: appColor, width: 1.5)
                    : null,
              ),
              child: FittedBox(
                child: Text(
                  '${day.day}',
                  style: TextStyle(
                    color: isSelected
                        ? Theme.of(context).colorScheme.onPrimary
                        : inMonth
                        ? scheme.onSurface
                        : scheme.outline,
                    fontWeight: isToday || isSelected ? FontWeight.bold : null,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            _Dots(colors: colors, faded: !inMonth),
          ],
        ),
      ),
    );
  }

  static String _weekLabel(DateTime start) {
    final end = DateTime(start.year, start.month, start.day + 6);
    final short = DateFormat('${L10n.dayPattern} MMM', L10n.locale);
    return '${short.format(start)} – ${short.format(end)} ${end.year}';
  }

  static String _monthLabel(DateTime month) {
    final text = DateFormat('MMMM y', L10n.locale).format(month);
    return text[0].toUpperCase() + text.substring(1);
  }
}

/// Un point par tâche, à la couleur de sa liste ; au-delà de trois, leur
/// nombre.
class _Dots extends StatelessWidget {
  const _Dots({required this.colors, required this.faded});

  final List<Color> colors;
  final bool faded;

  Color _shade(Color c) => faded ? c.withValues(alpha: 0.4) : c;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 12,
    child: colors.length > 3
        ? FittedBox(
            child: Text(
              '${colors.length}',
              style: TextStyle(
                color: _shade(appColor),
                fontWeight: FontWeight.bold,
              ),
            ),
          )
        : Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final c in colors)
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  decoration: BoxDecoration(
                    color: _shade(c),
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
  );
}
