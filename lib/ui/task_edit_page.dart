import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app.dart' show smallTextSize, smallTextTheme;
import '../config/device_state.dart';
import '../config/settings.dart';
import '../data/database.dart';
import '../data/task_extensions.dart';
import '../data/task_store.dart';
import '../data/urls.dart';
import '../l10n/l10n.dart';
import 'format.dart';
import 'list_avatar.dart';
import 'open_url.dart';
import 'system_insets.dart';
import 'task_actions.dart';
import 'two_columns.dart';

/// Fiche d'une tâche : liste, titre, détails, étoile, terminée, et les liens
/// venus de Google Tasks.
class TaskEditPage extends StatefulWidget {
  const TaskEditPage({
    super.key,
    this.task,
    this.initialTitle,
    this.initialNotes,
  });

  /// Null : nouvelle tâche.
  final Task? task;

  /// Nouvelle tâche préremplie (partage), pas encore enregistrée.
  final String? initialTitle;
  final String? initialNotes;

  @override
  State<TaskEditPage> createState() => _TaskEditPageState();
}

class _TaskEditPageState extends State<TaskEditPage> {
  late final TaskStore _store = context.read<TaskStore>();
  late final bool _isNew = widget.task == null;
  late final Task _initial = widget.task ?? _store.draft();
  late Task _task = _initial;
  late final _title = TextEditingController(
    text: widget.initialTitle ?? _initial.title,
  );
  late final _notes = TextEditingController(
    text: widget.initialNotes ?? _initial.notes,
  );
  var _leaving = false;
  var _canDictate = false;

  @override
  void initState() {
    super.initState();
    DeviceState.canDictate().then((ok) {
      if (ok && mounted) setState(() => _canDictate = true);
    });
  }

  /// Ce qui est dit au micro s'ajoute au titre.
  Future<void> _dictateTitle() async {
    final text = await DeviceState.dictate(L10n.locale.replaceAll('_', '-'));
    if (text == null || !mounted) return;
    final current = _title.text.trimRight();
    final value = current.isEmpty
        ? text[0].toUpperCase() + text.substring(1)
        : '$current $text';
    setState(() {
      _title.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// La tâche telle que saisie.
  Task get _edited =>
      _task.copyWith(title: _title.text.trim(), notes: _notes.text.trim());

  /// Les blancs de début ou de fin déjà présents (tâches venues de Google
  /// Tasks) ne comptent pas : [_edited] les retire des deux côtés.
  bool get _modified =>
      _edited !=
      _initial.copyWith(
        title: _initial.title.trim(),
        notes: _initial.notes.trim(),
      );

  void _set(Task task) => setState(() => _task = task);

  // --- Actions ----------------------------------------------------------------

  /// Enregistre ; faux si le titre manque.
  Future<bool> _save() async {
    if (_title.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr('edit.titleRequired'))));
      return false;
    }
    var task = _edited;
    if (task.done != _initial.done) {
      task = task.copyWith(
        completedAt: Value(task.done ? DateTime.now() : null),
      );
    }
    await _store.save(task);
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
    // Toujours demander ; « Annuler » ne change et n'enregistre rien.
    if (!await confirmFinish(context, _edited) || !mounted) return;
    if (!await _save() || !mounted) return;
    final current = _store.taskById(_initial.id) ?? _edited;
    await finishTask(context, current);
    _close();
  }

  Future<void> _restore() async {
    if (!await _save()) return;
    await _store.restore(_store.taskById(_initial.id) ?? _edited);
    _close();
  }

  // --- Interface --------------------------------------------------------------

  Widget _section(String label) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 16, 0, 6),
    child: Text(
      label,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        color: Theme.of(context).colorScheme.primary,
        fontSize: smallTextSize,
      ),
    ),
  );

  Widget _listField(TaskStore store) {
    final lists = store.lists;
    final listId = lists.any((l) => l.id == _task.listId) ? _task.listId : null;
    return DropdownButtonFormField<String>(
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
                Flexible(child: Text(l.label, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
      ],
      onChanged: (id) {
        if (id != null) _set(_task.copyWith(listId: id));
      },
    );
  }

  /// [dictation] : bouton micro dans le champ (tablette).
  Widget _titleField({bool dictation = false}) {
    return TextField(
      controller: _title,
      autofocus: _isNew && widget.initialTitle == null,
      maxLength: 1024,
      minLines: 1,
      maxLines: 4,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        labelText: tr('edit.title'),
        border: const OutlineInputBorder(),
        counterText: '',
        // Adresse dans le titre : icône pour l'ouvrir ; micro sur tablette.
        suffixIcon: findUrls(_title.text).isEmpty && !(dictation && _canDictate)
            ? null
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TitleUrlButton(_title.text),
                  if (dictation && _canDictate)
                    IconButton(
                      icon: const Icon(Icons.mic_none),
                      tooltip: tr('edit.dictate'),
                      onPressed: _dictateTitle,
                    ),
                ],
              ),
      ),
      onChanged: (_) => setState(() {}),
    );
  }

  List<Widget> _detailFields() {
    return [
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
      // Adresses écrites dans les détails : ouvertes dans le navigateur.
      for (final url in findUrls(_notes.text))
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.open_in_browser),
          title: Text(tr('task.openUrl')),
          subtitle: Text(url, maxLines: 1, overflow: TextOverflow.ellipsis),
          onTap: () => openUrl(url),
        ),
    ];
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

  /// Champs de Google Tasks en lecture seule : liens et attribution.
  List<Widget> _googleFields() {
    final links = _decodeLinks(_task.links);
    final assignments = _decodeLinks(_task.assignment);
    if (links.isEmpty && assignments.isEmpty) return const [];
    Widget link(IconData icon, String title, String? url) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(title),
      subtitle: url == null
          ? null
          : Text(url, maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: url == null ? null : () => openUrl(url),
    );
    return [
      _section(tr('google.info')),
      for (final l in links)
        link(
          Icons.link,
          '${l['description'] ?? l['type'] ?? tr('google.links')}',
          l['link'] as String?,
        ),
      for (final a in assignments)
        link(
          Icons.assignment_ind_outlined,
          tr('google.assigned', {'where': '${a['surface'] ?? ''}'}),
          a['link'] as String?,
        ),
    ];
  }

  /// Synchro inter-applications (mode développeur) : ouvre Snoozable sur un
  /// nouveau rappel au titre de la tâche.
  Future<void> _createSnoozableReminder() async {
    final messenger = ScaffoldMessenger.of(context);
    final title = _title.text.trim();
    final String? problem;
    if (title.isEmpty) {
      problem = 'edit.titleRequired';
    } else {
      // Tâche nouvelle : enregistrée d'abord, pour que l'identifiant gardé par
      // le rappel désigne une tâche existante.
      if (_isNew) await _store.save(_edited);
      problem =
          await DeviceState.createSnoozableReminder(title, taskId: _initial.id)
          ? null
          : 'snoozable.missing';
    }
    if (problem != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(tr(problem))));
    }
  }

  List<Widget> _endFields() {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return [
      if (defaultTargetPlatform == TargetPlatform.android &&
          context.read<Settings>().interApp) ...[
        const SizedBox(height: 12),
        OutlinedButton.icon(
          icon: const Icon(Icons.add_alarm),
          label: Text(tr('snoozable.create')),
          onPressed: _createSnoozableReminder,
        ),
      ],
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
    return PopScope(
      canPop: _leaving || !_modified,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _askSave();
      },
      // Police de la fiche : la petite.
      child: Theme(
        data: smallTextTheme(Theme.of(context)),
        child: Builder(
          builder: (context) => Scaffold(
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
                final wide = constraints.maxWidth >= twoColumnMinWidth;
                final details = _detailFields();
                final end = _endFields();
                final padding = withSystemInsets(
                  context,
                  const EdgeInsets.fromLTRB(16, 12, 16, 90),
                );
                Widget column(List<Widget> children) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                );
                // Tablette : titre (avec dictée) et liste sur la première
                // ligne, puis les détails et le reste sur deux colonnes.
                Widget row(Widget left, Widget right) => Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: left),
                    const SizedBox(width: 24),
                    Expanded(child: right),
                  ],
                );
                const gap = SizedBox(height: 12);
                return SingleChildScrollView(
                  padding: padding,
                  child: column(
                    wide
                        ? [
                            row(
                              _titleField(dictation: true),
                              _listField(store),
                            ),
                            gap,
                            row(column(details), column(end)),
                          ]
                        : [
                            _listField(store),
                            gap,
                            _titleField(),
                            gap,
                            ...details,
                            ...end,
                          ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
