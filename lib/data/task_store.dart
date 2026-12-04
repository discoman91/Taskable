import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../config/app_config.dart';
import '../config/settings.dart';
import '../l10n/l10n.dart';
import '../notifications/notification_service.dart';
import '../sync/drive_sync.dart';
import '../sync/google_auth.dart';
import '../sync/google_tasks_import.dart';
import '../sync/merge.dart';
import 'database.dart';
import 'recurrence.dart';

/// Sous-tâche saisie dans la fiche ([id] null : nouvelle).
class SubtaskDraft {
  SubtaskDraft({this.id, required this.title, this.done = false});
  final String? id;
  String title;
  bool done;
  bool removed = false;
}

/// État central : tâches, listes, Google.
class TaskStore extends ChangeNotifier {
  TaskStore(this._db, this.notifications, this._auth, this._settings) {
    _tasksSub = _db.watchTasks().listen((list) {
      _tasks = list;
      _reschedule();
      notifyListeners();
    });
    _listsSub = _db.watchLists().listen((list) {
      _lists = list;
      notifyListeners();
    });
    _settings.addListener(_reschedule);
    _periodic = Timer.periodic(const Duration(minutes: 5), (_) => syncNow());
    _auth.account().then((a) {
      account = a;
      notifyListeners();
      if (a != null) syncNow();
    });
  }

  final AppDatabase _db;
  final NotificationService notifications;
  final GoogleAuth _auth;
  final Settings _settings;
  static const _uuid = Uuid();
  static const _ignoredKey = 'google_ignored';

  late final StreamSubscription<List<Task>> _tasksSub;
  late final StreamSubscription<List<TaskList>> _listsSub;
  late final Timer _periodic;
  Timer? _debounce;

  List<Task> _tasks = [];
  List<TaskList> _lists = [];
  List<Task> get tasks => _tasks;
  List<TaskList> get lists => _lists;

  /// Compte Google (null : non connecté), activité et dernière erreur.
  String? account;
  bool busy = false;
  String? error;
  DateTime? lastSync;

  TaskList? listById(String? id) {
    for (final l in _lists) {
      if (l.id == id) return l;
    }
    return null;
  }

  Task? taskById(String? id) {
    for (final t in _tasks) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// Liste des nouvelles tâches : celle des Réglages, à défaut la première.
  String get newTaskListId =>
      listById(_settings.defaultListId)?.id ??
      (_lists.isEmpty ? defaultListId : _lists.first.id);

  static String _rank(Task t) =>
      t.position ?? '~${t.createdAt.toIso8601String()}';

  List<Task> subtasksOf(String id) => [
    for (final t in _tasks)
      if (t.parentId == id) t,
  ]..sort((a, b) => _rank(a).compareTo(_rank(b)));

  void _reschedule() =>
      unawaited(notifications.reschedule(_tasks, _settings.allDayMinute));

  void rescheduleAlerts() => _reschedule();

  // --- Tâches ---------------------------------------------------------------

  /// Tâche vierge (non enregistrée).
  Task draft({DateTime? dueAt, String? listId, String? parentId}) {
    final now = DateTime.now();
    return Task(
      id: _uuid.v4(),
      listId: listId ?? newTaskListId,
      parentId: parentId,
      title: '',
      notes: '',
      dueAt: dueAt,
      hasTime: false,
      done: false,
      starred: false,
      repeat: Repeat.none,
      repeatInterval: 1,
      remindBeforeMinutes: dueAt == null ? null : 0,
      deleted: false,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> _write(Task task) =>
      _db.upsertTask(task.copyWith(updatedAt: DateTime.now()));

  /// Enregistre la fiche d'une tâche et ses sous-tâches.
  Future<void> save(Task task, [List<SubtaskDraft> subtasks = const []]) async {
    await _write(task);
    for (final sub in subtasks) {
      final old = sub.id == null ? null : await _db.findTask(sub.id!);
      if (sub.removed) {
        if (old != null) await _delete(old);
        continue;
      }
      if (sub.title.trim().isEmpty) continue;
      final base = old ?? draft(listId: task.listId, parentId: task.id);
      final next = base.copyWith(
        title: sub.title.trim(),
        listId: task.listId,
        done: sub.done,
        completedAt: Value(
          sub.done ? base.completedAt ?? DateTime.now() : null,
        ),
      );
      if (old == null || next != old) await _write(next);
    }
    // Les autres sous-tâches suivent la liste de leur parente.
    for (final child in subtasksOf(task.id)) {
      if (child.listId != task.listId &&
          !subtasks.any((s) => s.id == child.id)) {
        await _write(child.copyWith(listId: task.listId));
      }
    }
    scheduleSync();
  }

  Future<void> toggleStar(Task task) async {
    await _write(task.copyWith(starred: !task.starred));
    scheduleSync();
  }

  /// ACHEVER. Tâche répétée : l'occurrence est gardée dans les terminées et la
  /// tâche passe à la suivante ([whole] : la répétition s'arrête). Les
  /// sous-tâches d'une tâche achevée le sont aussi.
  Future<void> finish(Task task, {bool whole = false}) async {
    final now = DateTime.now();
    final next = whole ? null : rollForward(task, now);
    if (next != null) {
      await _write(
        task.copyWith(
          id: _uuid.v4(),
          done: true,
          completedAt: Value(now),
          repeat: Repeat.none,
          parentId: const Value(null),
          googleId: const Value(null),
          googleUpdated: const Value(null),
        ),
      );
      final count = task.repeatCount;
      await _write(
        task.copyWith(
          dueAt: Value(next.due),
          seriesDueAt: const Value(null),
          repeatCount: Value(count == null ? null : count - next.consumed),
        ),
      );
      for (final child in subtasksOf(task.id)) {
        if (child.done) {
          await _write(
            child.copyWith(done: false, completedAt: const Value(null)),
          );
        }
      }
    } else {
      for (final t in [task, ...subtasksOf(task.id).where((c) => !c.done)]) {
        await _write(
          t.copyWith(done: true, completedAt: Value(now), repeat: Repeat.none),
        );
      }
    }
    scheduleSync();
  }

  Future<void> restore(Task task) async {
    await _write(task.copyWith(done: false, completedAt: const Value(null)));
    final parent = taskById(task.parentId);
    if (parent != null && parent.done) await restore(parent);
    scheduleSync();
  }

  /// REPORTER : nouvelle échéance. La série d'une tâche répétée ne bouge pas.
  Future<void> postpone(
    Task task,
    DateTime due, {
    required bool hasTime,
  }) async {
    await _write(
      task.copyWith(
        dueAt: Value(due),
        hasTime: hasTime,
        seriesDueAt: Value(
          task.repeat == Repeat.none ? null : task.seriesDueAt ?? task.dueAt,
        ),
        remindBeforeMinutes: Value(task.remindBeforeMinutes ?? 0),
      ),
    );
    scheduleSync();
  }

  Future<void> _delete(Task task) async {
    await _write(task.copyWith(deleted: true));
    final google = task.googleId;
    if (google != null) await _setIgnored({...await ignoredGoogle(), google});
  }

  /// Supprime une tâche et ses sous-tâches.
  Future<void> delete(Task task) async {
    for (final t in [...subtasksOf(task.id), task]) {
      await _delete(t);
    }
    scheduleSync();
  }

  // --- Listes ---------------------------------------------------------------

  TaskList draftList() {
    final now = DateTime.now();
    return TaskList(
      id: _uuid.v4(),
      name: '',
      icon: 'checklist',
      color: 0xFF1E63D6,
      deleted: false,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> saveList(TaskList list) async {
    await _db.upsertList(list.copyWith(updatedAt: DateTime.now()));
    scheduleSync();
  }

  /// Supprime une liste et ses tâches (jamais la dernière).
  Future<void> deleteList(TaskList list) async {
    if (_lists.length <= 1) return;
    for (final t in [..._tasks]) {
      if (t.listId == list.id) await _delete(t);
    }
    await saveList(list.copyWith(deleted: true));
  }

  // --- Sauvegarde -----------------------------------------------------------

  /// Tout ce qui est sauvegardé (sans les suppressions).
  Future<SyncData> exportData() async => SyncData(
    lists: [
      for (final l in await _db.allLists())
        if (!l.deleted) l,
    ],
    tasks: [
      for (final t in await _db.allTasks())
        if (!t.deleted) t,
    ],
    ignoredGoogle: await ignoredGoogle(),
  );

  /// Restauration : tout est remplacé, et daté de maintenant pour que la
  /// synchro ne le remplace pas par le contenu de Drive.
  Future<void> restoreData(SyncData data) async {
    final now = DateTime.now();
    final restoredLists = [
      for (final l in data.lists) l.copyWith(updatedAt: now),
    ];
    final restoredTasks = [
      for (final t in data.tasks) t.copyWith(updatedAt: now),
    ];
    final keptLists = {for (final l in restoredLists) l.id};
    final keptTasks = {for (final t in restoredTasks) t.id};
    // Éléments absents de la sauvegarde : marqués supprimés (synchro).
    final goneLists = [
      for (final l in await _db.allLists())
        if (!keptLists.contains(l.id))
          l.copyWith(deleted: true, updatedAt: now),
    ];
    final goneTasks = [
      for (final t in await _db.allTasks())
        if (!keptTasks.contains(t.id))
          t.copyWith(deleted: true, updatedAt: now),
    ];
    await _db.replaceAll(
      [...restoredLists, ...goneLists],
      [...restoredTasks, ...goneTasks],
    );
    await _setIgnored(data.ignoredGoogle);
    scheduleSync();
  }

  // --- Google ---------------------------------------------------------------

  Future<Set<String>> ignoredGoogle() async =>
      (await SharedPreferences.getInstance())
          .getStringList(_ignoredKey)
          ?.toSet() ??
      {};

  Future<void> _setIgnored(Set<String> ids) async =>
      (await SharedPreferences.getInstance()).setStringList(
        _ignoredKey,
        ids.toList(),
      );

  /// Une seule opération Google à la fois ; l'erreur est gardée.
  Future<bool> _google(Future<void> Function() action) async {
    if (busy) return false;
    busy = true;
    error = null;
    notifyListeners();
    try {
      await action();
      return true;
    } catch (e) {
      debugPrint('Google : $e');
      error = '$e';
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<bool> connect() async {
    final ok = await _google(() async {
      await _auth.connect();
      account = await _auth.account();
    });
    if (ok) await syncNow();
    return ok;
  }

  Future<void> disconnect() async {
    await _auth.disconnect();
    account = null;
    error = null;
    notifyListeners();
  }

  void scheduleSync() {
    if (account == null) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 3), syncNow);
  }

  Future<void> syncNow() async {
    if (account == null) return;
    await _google(() async {
      final client = await _auth.client();
      if (client == null) throw tr('google.reconnect');
      try {
        await _db.purgeTombstones(AppConfig.tombstoneRetention);
        final merged = await DriveSync(client).sync(
          SyncData(
            lists: await _db.allLists(),
            tasks: await _db.allTasks(),
            ignoredGoogle: await ignoredGoogle(),
          ),
        );
        // Fusion refaite avec la base : modifications faites entre-temps.
        final fresh = SyncData(
          lists: await _db.allLists(),
          tasks: await _db.allTasks(),
        ).merge(merged);
        await _db.upsertAll(fresh.lists, fresh.tasks);
        await _setIgnored(fresh.ignoredGoogle);
        lastSync = DateTime.now();
      } finally {
        client.close();
      }
    });
  }

  /// Importe toutes les listes et tâches de Google Tasks. Null : échec.
  Future<ImportResult?> importGoogleTasks() async {
    ImportResult? result;
    await _google(() async {
      final client = await _auth.client();
      if (client == null) throw tr('google.reconnect');
      try {
        final remote = await fetchGoogleTasks(client);
        final plan = planImport(
          remote,
          lists: await _db.allLists(),
          tasks: await _db.allTasks(),
          ignored: await ignoredGoogle(),
          now: DateTime.now(),
        );
        await _db.upsertAll(plan.lists, plan.tasks);
        result = plan;
      } finally {
        client.close();
      }
    });
    if (result != null) scheduleSync();
    return result;
  }

  @override
  void dispose() {
    _tasksSub.cancel();
    _listsSub.cancel();
    _periodic.cancel();
    _debounce?.cancel();
    _settings.removeListener(_reschedule);
    super.dispose();
  }
}
