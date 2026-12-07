import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app.dart' show appColor;
import '../config/app_config.dart';
import '../config/app_flags.dart';
import '../config/device_state.dart';
import '../config/settings.dart';
import '../data/database.dart';
import '../data/shared_text.dart';
import '../data/task_extensions.dart';
import '../data/task_store.dart';
import '../l10n/l10n.dart';
import 'bottom_menu.dart';
import 'lists_page.dart';
import 'day_groups.dart';
import 'done_tasks_page.dart';
import 'settings_page.dart';
import 'task_actions.dart';
import 'task_board.dart';
import 'task_edit_page.dart';
import 'task_list.dart';
import 'two_columns.dart';

/// Message d'un écran vide.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.text, required this.icon});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.outline;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: color),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(color: color),
            ),
          ],
        ),
      ),
    );
  }
}

/// Accueil : les quatre vues du menu du bas et le « + » central.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _byListKey = 'view_by_list';
  static const _sortKey = 'list_sort';

  var _view = HomeView.tasks;

  var _byList = false;
  var _sort = TaskSort.created;
  var _starredOnly = false;
  var _searching = false;
  final _search = TextEditingController();
  final Set<String> _selected = {};

  late final AppLifecycleListener _lifecycle;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        _byList = p.getBool(_byListKey) ?? false;
        _sort = TaskSort.values.asNameMap()[p.getString(_sortKey)] ?? _sort;
      });
    });
    // Retour dans l'application : région relue et synchro relancée.
    _lifecycle = AppLifecycleListener(
      onResume: () async {
        _openShared();
        final settings = context.read<Settings>();
        final store = context.read<TaskStore>();
        await settings.refreshRegion();
        await store.mergeDuplicateLists();
        await store.syncNow();
        if (mounted) setState(() {});
      },
    );
    // « Partager › Taskable » : au lancement, au retour et en direct.
    DeviceState.onShared(_openShared);
    WidgetsBinding.instance.addPostFrameCallback((_) => _openShared());
    // Horloge du mode développeur tenue à jour.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && (AppFlags.developer || DateTime.now().second == 0)) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    DeviceState.onShared(null);
    _lifecycle.dispose();
    _tick?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _select(HomeView view) => setState(() {
    _view = view;
    _selected.clear();
  });

  void _add() => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const TaskEditPage()));

  /// Partage reçu : fiche d'une nouvelle tâche préremplie, à enregistrer.
  Future<void> _openShared() async {
    final shared = await DeviceState.takeShared();
    if (shared == null || !mounted) return;
    final task = sharedTask(shared.subject, shared.text);
    if (task == null) return;
    await context.read<TaskStore>().ready;
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            TaskEditPage(initialTitle: task.title, initialNotes: task.notes),
      ),
    );
  }

  void _toggle(String id) => setState(() {
    if (!_selected.remove(id)) _selected.add(id);
  });

  Future<void> _setByList(bool value) async {
    setState(() => _byList = value);
    (await SharedPreferences.getInstance()).setBool(_byListKey, value);
  }

  Future<void> _setSort(TaskSort sort) async {
    setState(() => _sort = sort);
    (await SharedPreferences.getInstance()).setString(_sortKey, sort.name);
  }

  @override
  Widget build(BuildContext context) {
    final menu = BottomMenu(current: _view, onSelect: _select, onAdd: _add);
    final page = switch (_view) {
      HomeView.tasks => _tasksPage(context, menu),
      HomeView.lists => ListsPage(bottomBar: menu),
      HomeView.done => DoneTasksPage(bottomBar: menu),
      // Réglages : menu du bas conservé.
      HomeView.settings => Scaffold(
        bottomNavigationBar: menu,
        body: const SettingsPage(),
      ),
    };
    // Retour depuis une autre vue : la liste des tâches.
    return PopScope(
      canPop: _view == HomeView.tasks && _selected.isEmpty && !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        setState(() {
          if (_selected.isNotEmpty) {
            _selected.clear();
          } else if (_searching) {
            _searching = false;
            _search.clear();
          } else {
            _view = HomeView.tasks;
          }
        });
      },
      child: page,
    );
  }

  /// Tâches à faire retenues par la recherche et le filtre des favoris.
  List<Task> _openTasks(TaskStore store) {
    final query = _searching ? _search.text : '';
    return [
      for (final t in store.tasks)
        if (!t.done &&
            (!_starredOnly || t.starred) &&
            matchesQuery(t, query, store.listById(t.listId)?.label))
          t,
    ];
  }

  List<TaskGroup> _groups(TaskStore store) {
    final open = _openTasks(store);
    if (_byList) {
      return [
        for (final list in store.lists)
          if (open.any((t) => t.listId == list.id))
            (
              title: list.label,
              tasks: sortTasks([
                for (final t in open)
                  if (t.listId == list.id) t,
              ], _sort),
            ),
      ];
    }
    return open.isEmpty
        ? const []
        : [(title: null, tasks: sortTasks(open, _sort))];
  }

  Widget _tasksPage(BuildContext context, Widget menu) {
    final store = context.watch<TaskStore>();
    // Tablette (ou fenêtre large) : les listes en colonnes.
    final board = MediaQuery.sizeOf(context).width >= twoColumnMinWidth;
    final groups = board ? const <TaskGroup>[] : _groups(store);
    final checked = <Task>[
      if (!board)
        for (final t in store.tasks)
          if (_selected.contains(t.id) && !t.done) t,
    ];
    final developer = AppFlags.developer;
    final seconds = context.watch<Settings>().clockSeconds;

    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                controller: _search,
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: tr('list.search'),
                  border: InputBorder.none,
                ),
                onChanged: (_) => setState(() {}),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Mode développeur : heure en cours à gauche du titre.
                  if (developer) ...[
                    Text(
                      L10n.timeFormat(seconds: seconds).format(DateTime.now()),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(width: 10),
                  ],
                  const Flexible(
                    child: Text(
                      AppConfig.appName,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
        actions: [
          IconButton(
            icon: Icon(_searching ? Icons.close : Icons.search),
            tooltip: tr('list.search'),
            onPressed: () => setState(() {
              _searching = !_searching;
              _search.clear();
            }),
          ),
          if (store.account != null)
            IconButton(
              icon: store.busy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      store.error == null
                          ? Icons.cloud_done_outlined
                          : Icons.cloud_off_outlined,
                    ),
              tooltip: tr('google.syncNow'),
              onPressed: store.busy ? null : store.syncNow,
            ),
          PopupMenuButton<TaskSort>(
            icon: const Icon(Icons.sort),
            tooltip: tr('list.sort'),
            initialValue: _sort,
            onSelected: _setSort,
            itemBuilder: (_) => [
              for (final s in TaskSort.values)
                CheckedPopupMenuItem(
                  value: s,
                  checked: s == _sort,
                  child: Text(tr('list.sort.${s.name}')),
                ),
            ],
          ),
          IconButton(
            icon: Icon(_starredOnly ? Icons.star : Icons.star_border),
            color: _starredOnly ? appColor : null,
            tooltip: tr('list.starred'),
            onPressed: () => setState(() => _starredOnly = !_starredOnly),
          ),
        ],
      ),
      bottomNavigationBar: checked.isEmpty
          ? menu
          : TaskActionBar(
              tasks: checked,
              onClose: () => setState(_selected.clear),
            ),
      body: board
          ? TaskBoard(
              lists: store.lists,
              tasks: sortTasks(_openTasks(store), _sort),
              sort: _sort,
              onManualOrder: () {
                if (_sort != TaskSort.google) _setSort(TaskSort.google);
              },
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                  child: SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(
                        value: false,
                        label: Text(tr('list.modeAll')),
                      ),
                      ButtonSegment(
                        value: true,
                        label: Text(tr('list.modeList')),
                      ),
                    ],
                    selected: {_byList},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) => _setByList(s.first),
                  ),
                ),
                Expanded(
                  child: groups.isEmpty
                      ? EmptyState(
                          text: tr(
                            _searching && _search.text.isNotEmpty
                                ? 'list.search.none'
                                : 'home.empty',
                          ),
                          icon: Icons.task_alt,
                        )
                      : TaskGroupList(
                          groups: groups,
                          selectedIds: _selected,
                          onToggle: _toggle,
                          showListIcon: !_byList,
                        ),
                ),
              ],
            ),
    );
  }
}
