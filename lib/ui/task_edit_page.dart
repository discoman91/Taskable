import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app.dart' show largerTextBuilder;
import '../config/settings.dart';
import '../data/database.dart';
import '../data/recurrence.dart';
import '../data/task_extensions.dart';
import '../data/task_store.dart';
import '../l10n/l10n.dart';
import 'format.dart';
import 'list_avatar.dart';
import 'system_insets.dart';
import 'task_actions.dart';
import 'two_columns.dart';
import 'wheel_time_picker.dart';

/// Fin d'une répétition.
enum _RepeatEnd { never, date, count }

/// Fiche d'une tâche : tous les champs de Google Tasks (liste, titre,
/// détails, échéance, tâche parente, sous-tâches, achevée, liens), plus
/// l'heure, l'alerte, la répétition et l'étoile, propres à Taskable.
class TaskEditPage extends StatefulWidget {
  const TaskEditPage({super.key, this.task, this.initialDue});

  /// Null : nouvelle tâche.
  final Task? task;
  final DateTime? initialDue;

  @override
  State<TaskEditPage> createState() => _TaskEditPageState();
}

class _TaskEditPageState extends State<TaskEditPage> {
  late final TaskStore _store = context.read<TaskStore>();
  late final bool _isNew = widget.task == null;
  late final Task _initial =
      widget.task ?? _store.draft(dueAt: widget.initialDue);
  late Task _task = _initial;
  late final _title = TextEditingController(text: _initial.title);
  late final _notes = TextEditingController(text: _initial.notes);
  final _newSubtask = TextEditingController();
  late final List<SubtaskDraft> _subtasks = [
    for (final t in _store.subtasksOf(_initial.id))
      SubtaskDraft(id: t.id, title: t.title, done: t.done),
  ];
  var _subtasksChanged = false;
  var _leaving = false;

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    _newSubtask.dispose();
    super.dispose();
  }

  /// La tâche telle que saisie.
  Task get _edited =>
      _task.copyWith(title: _title.text.trim(), notes: _notes.text.trim());

  bool get _modified =>
      _edited != _initial ||
      _subtasksChanged ||
      _newSubtask.text.trim().isNotEmpty;

  void _set(Task task) => setState(() => _task = task);

  // --- Actions ----------------------------------------------------------------

  void _addSubtask() {
    final title = _newSubtask.text.trim();
    if (title.isEmpty) return;
    setState(() {
      _subtasks.add(SubtaskDraft(title: title));
      _subtasksChanged = true;
      _newSubtask.clear();
    });
  }

  /// Enregistre ; faux si le titre manque.
  Future<bool> _save() async {
    _addSubtask();
    if (_title.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr('edit.titleRequired'))));
      return false;
    }
    var task = _edited;
    // Échéance changée : la série d'une tâche répétée repart d'elle.
    if (task.dueAt != _initial.dueAt) {
      task = task.copyWith(seriesDueAt: const Value(null));
    }
    // Mensuel et annuel : jour du mois voulu gardé.
    if ((task.repeat == Repeat.monthly || task.repeat == Repeat.yearly) &&
        task.dueAt != null &&
        (task.dueAt != _initial.dueAt || task.repeat != _initial.repeat)) {
      task = task.copyWith(repeatDays: Value(task.dueAt!.day));
    }
    if (task.done != _initial.done) {
      task = task.copyWith(
        completedAt: Value(task.done ? DateTime.now() : null),
      );
    }
    await _store.save(task, _subtasks);
    return true;
  }

  void _close() {
    if (!mounted) return;
    setState(() => _leaving = true);
    Navigator.of(context).pop();
  }

  Future<void> _saveAndClose() async {
    if (await _save()) _close();
  }

  /// Sortie d'une fiche modifiée : proposer d'enregistrer.
  Future<void> _askSave() async {
    final save = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(tr('task.askSave')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(tr('common.no')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(tr('common.yes')),
          ),
        ],
      ),
    );
    if (save == null) return;
    if (save) {
      await _saveAndClose();
    } else {
      _close();
    }
  }

  Future<void> _delete() async {
    final ok = await confirm(
      context,
      title: tr('action.delete'),
      body: tr('task.deleteConfirm', {'title': _initial.displayTitle}),
      action: tr('action.delete'),
      style: pauseButtonStyle(),
    );
    if (!ok) return;
    await _store.delete(_initial);
    _close();
  }

  Future<void> _finish() async {
    if (!await _save() || !mounted) return;
    final current = _store.taskById(_initial.id) ?? _edited;
    if (await finishTask(context, current)) _close();
  }

  Future<void> _postpone() async {
    final value = await showPostponeDialog(
      context,
      subtitle: _title.text.trim(),
      task: _task,
    );
    if (value == null || !mounted) return;
    if (!await _save()) return;
    await _store.postpone(
      _store.taskById(_initial.id) ?? _edited,
      value.due,
      hasTime: value.hasTime,
    );
    _close();
  }

  Future<void> _restore() async {
    if (!await _save()) return;
    await _store.restore(_store.taskById(_initial.id) ?? _edited);
    _close();
  }

  Future<void> _openSubtask(SubtaskDraft sub) async {
    // La fiche est enregistrée d'abord, pour ne rien perdre.
    if (!await _save()) return;
    final task = _store.taskById(sub.id);
    if (task == null || !mounted) return;
    setState(() => _leaving = true);
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => TaskEditPage(task: task)),
    );
  }

  // --- Échéance ---------------------------------------------------------------

  void _setDay(DateTime? day) {
    if (day == null) {
      _set(
        _task.copyWith(
          dueAt: const Value(null),
          hasTime: false,
          repeat: Repeat.none,
          remindBeforeMinutes: const Value(null),
        ),
      );
      return;
    }
    final old = _task.dueAt;
    final keep = _task.hasTime && old != null;
    _set(
      _task.copyWith(
        dueAt: Value(
          DateTime(
            day.year,
            day.month,
            day.day,
            keep ? old.hour : 0,
            keep ? old.minute : 0,
          ),
        ),
        remindBeforeMinutes: Value(old == null ? 0 : _task.remindBeforeMinutes),
      ),
    );
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: _task.dueAt ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 20, 12, 31),
    );
    if (day != null && mounted) _setDay(day);
  }

  Future<void> _pickTime() async {
    final due = _task.dueAt!;
    final time = await showWheelTimePicker(
      context,
      initial: _task.hasTime
          ? TimeOfDay.fromDateTime(due)
          : TimeOfDay(hour: (DateTime.now().hour + 1) % 24, minute: 0),
      day: due,
    );
    if (time == null || !mounted) return;
    _set(
      _task.copyWith(
        dueAt: Value(
          DateTime(due.year, due.month, due.day, time.hour, time.minute),
        ),
        hasTime: true,
      ),
    );
  }

  void _removeTime() {
    final due = _task.dueAt!;
    _set(
      _task.copyWith(
        dueAt: Value(DateTime(due.year, due.month, due.day)),
        hasTime: false,
      ),
    );
  }

  // --- Interface --------------------------------------------------------------

  Widget _section(String label) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 16, 0, 6),
    child: Text(
      label,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );

  List<Widget> _mainFields(TaskStore store) {
    final lists = store.lists;
    final listId = lists.any((l) => l.id == _task.listId) ? _task.listId : null;
    return [
      DropdownButtonFormField<String>(
        initialValue: listId,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: tr('task.list'),
          border: const OutlineInputBorder(),
        ),
        items: [
          for (final l in lists)
            DropdownMenuItem(
              value: l.id,
              child: Row(
                children: [
                  ListAvatar.of(l, size: 22),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(l.label, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ),
        ],
        onChanged: (id) {
          if (id == null) return;
          // Changer de liste détache de la tâche parente.
          _set(_task.copyWith(listId: id, parentId: const Value(null)));
        },
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _title,
        autofocus: _isNew,
        maxLength: 1024,
        minLines: 1,
        maxLines: 4,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: tr('edit.title'),
          border: const OutlineInputBorder(),
          counterText: '',
        ),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _notes,
        maxLength: 8192,
        minLines: 3,
        maxLines: 10,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: tr('task.details'),
          alignLabelWithHint: true,
          border: const OutlineInputBorder(),
          counterText: '',
        ),
        onChanged: (_) => setState(() {}),
      ),
      if (_task.parentId == null) ..._subtaskFields(),
      ..._parentFields(store),
    ];
  }

  List<Widget> _subtaskFields() => [
    _section(tr('task.subtasks')),
    for (final sub in _subtasks)
      if (!sub.removed)
        Row(
          key: ObjectKey(sub),
          children: [
            Checkbox(
              value: sub.done,
              onChanged: (v) => setState(() {
                sub.done = v ?? false;
                _subtasksChanged = true;
              }),
            ),
            Expanded(
              child: TextFormField(
                initialValue: sub.title,
                maxLength: 1024,
                decoration: const InputDecoration(
                  isDense: true,
                  counterText: '',
                ),
                onChanged: (v) => setState(() {
                  sub.title = v;
                  _subtasksChanged = true;
                }),
              ),
            ),
            if (sub.id != null)
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: tr('task.openSubtask'),
                onPressed: () => _openSubtask(sub),
              ),
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: tr('action.delete'),
              onPressed: () => setState(() {
                sub.removed = true;
                _subtasksChanged = true;
              }),
            ),
          ],
        ),
    Row(
      children: [
        const SizedBox(width: 48),
        Expanded(
          child: TextField(
            controller: _newSubtask,
            maxLength: 1024,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              hintText: tr('task.addSubtask'),
              isDense: true,
              counterText: '',
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _addSubtask(),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.add),
          tooltip: tr('task.addSubtask'),
          onPressed: _addSubtask,
        ),
      ],
    ),
  ];

  /// Tâche parente (un seul niveau, comme Google Tasks) : proposée à une
  /// tâche sans sous-tâches.
  List<Widget> _parentFields(TaskStore store) {
    if (_subtasks.any((s) => !s.removed)) return const [];
    final candidates = [
      for (final t in store.tasks)
        if (t.id != _task.id &&
            t.listId == _task.listId &&
            t.parentId == null &&
            (!t.done || t.id == _task.parentId))
          t,
    ]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    if (candidates.isEmpty && _task.parentId == null) return const [];
    final value = candidates.any((t) => t.id == _task.parentId)
        ? _task.parentId
        : null;
    return [
      const SizedBox(height: 16),
      DropdownButtonFormField<String?>(
        key: ValueKey('parent-${_task.listId}'),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: tr('task.parent'),
          border: const OutlineInputBorder(),
        ),
        items: [
          DropdownMenuItem(value: null, child: Text(tr('task.noParent'))),
          for (final t in candidates)
            DropdownMenuItem(
              value: t.id,
              child: Text(t.displayTitle, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (id) => _set(_task.copyWith(parentId: Value(id))),
      ),
    ];
  }

  List<Widget> _dueFields() {
    final due = _task.dueAt;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    Widget chip(String label, DateTime day) => ChoiceChip(
      label: Text(label),
      selected: due != null && DateUtils.isSameDay(due, day),
      onSelected: (_) => _setDay(day),
    );
    return [
      _section(tr('task.due')),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          chip(tr('date.today'), today),
          chip(tr('date.tomorrow'), tomorrow),
          ActionChip(
            avatar: const Icon(Icons.calendar_month_outlined, size: 18),
            label: Text(
              due == null ? tr('task.addDue') : dayLabel(due, now: now),
            ),
            onPressed: _pickDay,
          ),
        ],
      ),
      if (due != null) ...[
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.schedule),
          title: Text(
            _task.hasTime ? L10n.timeFormat().format(due) : tr('task.allDay'),
          ),
          trailing: _task.hasTime
              ? IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: tr('task.removeTime'),
                  onPressed: _removeTime,
                )
              : const Icon(Icons.add),
          onTap: _pickTime,
        ),
        DropdownButtonFormField<int?>(
          initialValue: _task.remindBeforeMinutes,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: tr('edit.alert'),
            border: const OutlineInputBorder(),
          ),
          items: [
            for (final e in {
              ...reminderLabels,
              // Délai venu d'ailleurs (sauvegarde) : gardé.
              if (_task.remindBeforeMinutes case final m?
                  when !reminderLabels.containsKey(m))
                m: '$m min',
            }.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value)),
          ],
          onChanged: (v) => _set(_task.copyWith(remindBeforeMinutes: Value(v))),
        ),
        ..._repeatFields(due),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.event_busy_outlined),
            label: Text(tr('task.removeDue')),
            onPressed: () => _setDay(null),
          ),
        ),
      ],
    ];
  }

  List<Widget> _repeatFields(DateTime due) {
    final repeat = _task.repeat;
    final end = _task.repeatUntil != null
        ? _RepeatEnd.date
        : _task.repeatCount != null
        ? _RepeatEnd.count
        : _RepeatEnd.never;
    Widget stepper(String label, int value, ValueChanged<int> onChanged) => Row(
      children: [
        Expanded(child: Text(label)),
        IconButton(
          icon: const Icon(Icons.remove_circle_outline),
          onPressed: value > 1 ? () => onChanged(value - 1) : null,
        ),
        Text('$value', style: Theme.of(context).textTheme.titleMedium),
        IconButton(
          icon: const Icon(Icons.add_circle_outline),
          onPressed: value < 999 ? () => onChanged(value + 1) : null,
        ),
      ],
    );
    final mask = repeat == Repeat.weekly
        ? (_task.repeatDays ?? 1 << (due.weekday - 1))
        : 0;
    return [
      const SizedBox(height: 12),
      DropdownButtonFormField<Repeat>(
        initialValue: repeat,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: tr('edit.repeat'),
          border: const OutlineInputBorder(),
        ),
        items: [
          for (final e in repeatLabels.entries)
            DropdownMenuItem(value: e.key, child: Text(e.value)),
        ],
        onChanged: (r) {
          if (r == null || r == repeat) return;
          _set(
            _task.copyWith(
              repeat: r,
              repeatInterval: 1,
              repeatDays: Value(
                r == Repeat.weekly ? 1 << (due.weekday - 1) : null,
              ),
              repeatUntil: const Value(null),
              repeatCount: const Value(null),
            ),
          );
        },
      ),
      if (repeat != Repeat.none) ...[
        stepper(
          tr('repeat.interval.${repeat.name}'),
          _task.repeatInterval,
          (v) => _set(_task.copyWith(repeatInterval: v)),
        ),
        if (repeat == Repeat.weekly)
          Wrap(
            spacing: 4,
            children: [
              for (final i in weekDayOrder())
                FilterChip(
                  label: Text(weekDayAbbr[i]),
                  showCheckmark: false,
                  selected: effectiveDays(mask) & (1 << i) != 0,
                  onSelected: (on) {
                    final next = on ? mask | (1 << i) : mask & ~(1 << i);
                    // Au moins un jour.
                    if (next != 0) {
                      _set(_task.copyWith(repeatDays: Value(next)));
                    }
                  },
                ),
            ],
          ),
        const SizedBox(height: 8),
        DropdownButtonFormField<_RepeatEnd>(
          key: ValueKey(end),
          initialValue: end,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: tr('repeat.end'),
            border: const OutlineInputBorder(),
          ),
          items: [
            for (final e in _RepeatEnd.values)
              DropdownMenuItem(
                value: e,
                child: Text(
                  e == _RepeatEnd.date && _task.repeatUntil != null
                      ? shortDay(_task.repeatUntil!)
                      : tr('repeat.end.${e.name}'),
                ),
              ),
          ],
          onChanged: (e) async {
            switch (e) {
              case _RepeatEnd.never:
                _set(
                  _task.copyWith(
                    repeatUntil: const Value(null),
                    repeatCount: const Value(null),
                  ),
                );
              case _RepeatEnd.date:
                final until = await showDatePicker(
                  context: context,
                  initialDate: _task.repeatUntil ?? due,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(due.year + 20, 12, 31),
                );
                if (!mounted) return;
                // Annulé : la liste revient à la valeur en cours.
                _set(
                  until == null
                      ? _task
                      : _task.copyWith(
                          repeatUntil: Value(until),
                          repeatCount: const Value(null),
                        ),
                );
              case _RepeatEnd.count:
                _set(
                  _task.copyWith(
                    repeatUntil: const Value(null),
                    repeatCount: const Value(10),
                  ),
                );
              case null:
            }
          },
        ),
        if (_task.repeatCount case final count?)
          stepper(
            tr('repeat.count'),
            count,
            (v) => _set(_task.copyWith(repeatCount: Value(v))),
          ),
      ],
    ];
  }

  static Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !const {'https', 'http', 'mailto'}.contains(uri.scheme)) {
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static List<Map<String, dynamic>> _decodeLinks(String? json) {
    if (json == null) return const [];
    try {
      final value = jsonDecode(json);
      return [
        for (final e in value is List ? value : [value])
          if (e is Map<String, dynamic>) e,
      ];
    } on FormatException {
      return const [];
    }
  }

  /// Champs de Google Tasks en lecture seule : liens, attribution, page.
  List<Widget> _googleFields() {
    if (_task.googleId == null) return const [];
    final theme = Theme.of(context);
    Widget link(IconData icon, String title, String? url) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(title),
      subtitle: url == null
          ? null
          : Text(url, maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: url == null ? null : () => _openUrl(url),
    );
    return [
      _section(tr('google.info')),
      for (final l in _decodeLinks(_task.links))
        link(
          Icons.link,
          '${l['description'] ?? l['type'] ?? tr('google.links')}',
          l['link'] as String?,
        ),
      for (final a in _decodeLinks(_task.assignment))
        link(
          Icons.assignment_ind_outlined,
          tr('google.assigned', {'where': '${a['surface'] ?? ''}'}),
          a['link'] as String?,
        ),
      if (_task.webViewLink case final url?)
        link(Icons.open_in_new, tr('google.openTask'), url),
      Text(
        tr('google.apiLimits'),
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    ];
  }

  List<Widget> _endFields() {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return [
      if (!_isNew) ...[
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('task.completed')),
          subtitle: _initial.completedAt == null
              ? null
              : Text(
                  tr('task.completedAt', {
                    'date': formatDue(_initial.completedAt!),
                  }),
                ),
          value: _task.done,
          onChanged: (v) => _set(_task.copyWith(done: v)),
        ),
      ],
      ..._googleFields(),
      if (!_isNew) ...[
        const SizedBox(height: 16),
        Text(
          tr('task.createdAt', {'date': formatDue(_initial.createdAt)}),
          style: muted,
        ),
        Text(
          tr('task.updatedAt', {'date': formatDue(_initial.updatedAt)}),
          style: muted,
        ),
      ],
    ];
  }

  Widget? _actionBar() {
    if (_isNew) return null;
    final buttons = _initial.done
        ? [
            FilledButton.icon(
              icon: const Icon(Icons.settings_backup_restore),
              label: Text(tr('action.restore')),
              onPressed: _restore,
            ),
          ]
        : [
            FilledButton.icon(
              style: pauseButtonStyle(),
              icon: const Icon(Icons.update),
              label: Text(tr('action.pause')),
              onPressed: _postpone,
            ),
            FilledButton.icon(
              style: finishButtonStyle(),
              icon: const Icon(Icons.check),
              label: Text(tr('action.done')),
              onPressed: _finish,
            ),
          ];
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Wrap(
            alignment: WrapAlignment.spaceEvenly,
            spacing: 12,
            runSpacing: 4,
            children: buttons,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<TaskStore>();
    // Police de la fiche : plus petite que le reste de l'application.
    final points = context.watch<Settings>().fontSize.formPoints;
    return PopScope(
      canPop: _leaving || !_modified,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _askSave();
      },
      child: Builder(
        builder: (context) => largerTextBuilder(
          context,
          Scaffold(
            appBar: AppBar(
              title: Text(tr(_isNew ? 'tab.new' : 'task.editTitle')),
              actions: [
                IconButton(
                  icon: Icon(_task.starred ? Icons.star : Icons.star_border),
                  tooltip: tr('task.starred'),
                  onPressed: () =>
                      _set(_task.copyWith(starred: !_task.starred)),
                ),
                if (!_isNew)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: pauseRed,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.delete),
                      tooltip: tr('action.delete'),
                      onPressed: _delete,
                    ),
                  ),
              ],
            ),
            bottomNavigationBar: _actionBar(),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: _saveAndClose,
              icon: const Icon(Icons.save_outlined),
              label: Text(tr('common.save')),
            ),
            body: LayoutBuilder(
              builder: (context, constraints) {
                final left = _mainFields(store);
                final right = [..._dueFields(), ..._endFields()];
                final padding = withSystemInsets(
                  context,
                  const EdgeInsets.fromLTRB(16, 12, 16, 90),
                );
                Widget column(List<Widget> children) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                );
                return SingleChildScrollView(
                  padding: padding,
                  child: constraints.maxWidth < twoColumnMinWidth
                      ? column([...left, ...right])
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: column(left)),
                            const SizedBox(width: 24),
                            Expanded(child: column(right)),
                          ],
                        ),
                );
              },
            ),
          ),
          points: points,
        ),
      ),
    );
  }
}
