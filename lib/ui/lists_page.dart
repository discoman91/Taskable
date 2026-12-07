import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config/settings.dart';
import '../data/database.dart';
import '../data/lists.dart';
import '../data/task_extensions.dart';
import '../data/task_store.dart';
import '../l10n/l10n.dart';
import 'list_avatar.dart';
import 'settings_style.dart';
import 'system_insets.dart';
import 'task_actions.dart';

/// Réglages › Listes : nom, icône, couleur, liste par défaut, suppression.
class ListsPage extends StatelessWidget {
  const ListsPage({super.key, this.bottomBar});

  /// Menu du bas quand la page est une vue de l'accueil.
  final Widget? bottomBar;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<TaskStore>();
    return Scaffold(
      appBar: AppBar(title: Text(tr('settings.lists'))),
      bottomNavigationBar: bottomBar,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        icon: const Icon(Icons.add),
        label: Text(tr('lists.new')),
        onPressed: () => Navigator.of(context).push(
          scaledRoute(
            context,
            (_) => _ListEditPage(list: store.draftList(), isNew: true),
          ),
        ),
      ),
      body: ListView(
        padding: withSystemInsets(context, const EdgeInsets.only(bottom: 90)),
        children: [
          for (final list in store.lists)
            ListTile(
              leading: ListAvatar.of(list, size: 36),
              title: Text(list.label),
              subtitle: Text(
                [
                  trPlural(
                    'lists.openCount',
                    store.tasks
                        .where((t) => t.listId == list.id && !t.done)
                        .length,
                  ),
                  if (list.id == store.newTaskListId) tr('common.default'),
                  if (list.googleId != null) 'Google Tasks',
                ].join(' · '),
              ),
              trailing: const SettingsTrailing(Icons.edit_outlined),
              onTap: () => Navigator.of(
                context,
              ).push(scaledRoute(context, (_) => _ListEditPage(list: list))),
            ),
        ],
      ),
    );
  }
}

class _ListEditPage extends StatefulWidget {
  const _ListEditPage({required this.list, this.isNew = false});

  final TaskList list;
  final bool isNew;

  @override
  State<_ListEditPage> createState() => _ListEditPageState();
}

class _ListEditPageState extends State<_ListEditPage> {
  late TaskList _list = widget.list;
  late final _name = TextEditingController(
    text: widget.isNew ? '' : widget.list.label,
  );
  late bool _default =
      !widget.isNew &&
      context.read<TaskStore>().newTaskListId == widget.list.id;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr('edit.titleRequired'))));
      return;
    }
    final store = context.read<TaskStore>();
    final settings = context.read<Settings>();
    // Liste d'origine jamais renommée : le nom reste vide (suit la langue).
    final unchanged = _list.name.isEmpty && name == tr('list.default');
    await store.saveList(_list.copyWith(name: unchanged ? '' : name));
    if (_default) await settings.setDefaultListId(_list.id);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final store = context.read<TaskStore>();
    final ok = await confirm(
      context,
      title: tr('action.delete'),
      body: tr('lists.deleteConfirm', {'title': _list.label}),
      action: tr('action.delete'),
      style: pauseButtonStyle(),
    );
    if (!ok) return;
    await store.deleteList(_list);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final canDelete =
        !widget.isNew && context.watch<TaskStore>().lists.length > 1;
    Widget section(String label) => Padding(
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
      child: Text(label, style: TextStyle(color: scheme.primary)),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(widget.isNew ? 'lists.new' : 'lists.edit')),
        actions: [
          if (canDelete)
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _save,
        icon: const Icon(Icons.save_outlined),
        label: Text(tr('common.save')),
      ),
      body: ListView(
        padding: withSystemInsets(
          context,
          const EdgeInsets.fromLTRB(16, 12, 16, 90),
        ),
        children: [
          Row(
            children: [
              ListAvatar.of(_list, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _name,
                  autofocus: widget.isNew,
                  maxLength: 1024,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: tr('lists.name'),
                    border: const OutlineInputBorder(),
                    counterText: '',
                  ),
                ),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('lists.default')),
            value: _default,
            onChanged: (v) => setState(() => _default = v),
          ),
          section(tr('lists.color')),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final color in listColors)
                InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () =>
                      setState(() => _list = _list.copyWith(color: color)),
                  child: CircleAvatar(
                    radius: 18,
                    backgroundColor: Color(color),
                    child: _list.color == color
                        ? const Icon(Icons.check, color: Colors.white)
                        : null,
                  ),
                ),
            ],
          ),
          section(tr('lists.icon')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final key in listIcons.keys)
                InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () =>
                      setState(() => _list = _list.copyWith(icon: key)),
                  child: ListAvatar(
                    icon: key,
                    color: _list.icon == key
                        ? _list.color
                        : scheme.outline.toARGB32(),
                    size: 40,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
