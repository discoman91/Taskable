import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

/// Périodicité d'une tâche répétée.
enum Repeat { none, daily, weekly, monthly, yearly }

/// Id fixe de la liste créée d'office (« Mes tâches »).
const defaultListId = 'default';

/// Listes de tâches (celles de Google Tasks après import). Elles jouent le
/// rôle des catégories de Snoozable : icône et couleur.
@DataClassName('TaskList')
class TaskLists extends Table {
  TextColumn get id => text()();

  /// Vide : liste d'origine jamais renommée (nom dans la langue de l'appli).
  TextColumn get name => text()();
  TextColumn get icon => text().withDefault(const Constant('checklist'))();
  IntColumn get color => integer()();
  TextColumn get googleId => text().nullable()();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Tâches. Suppressions logiques (`deleted`) pour la synchro.
class Tasks extends Table {
  TextColumn get id => text()();
  TextColumn get listId => text()();

  /// Tâche parente (sous-tâche) ; un seul niveau, comme Google Tasks.
  TextColumn get parentId => text().nullable()();
  TextColumn get title => text()();
  TextColumn get notes => text().withDefault(const Constant(''))();

  /// Date d'échéance ; l'heure ne compte que si [hasTime].
  DateTimeColumn get dueAt => dateTime().nullable()();
  BoolColumn get hasTime => boolean().withDefault(const Constant(false))();
  BoolColumn get done => boolean().withDefault(const Constant(false))();
  DateTimeColumn get completedAt => dateTime().nullable()();
  BoolColumn get starred => boolean().withDefault(const Constant(false))();

  TextColumn get repeat =>
      textEnum<Repeat>().withDefault(const Constant('none'))();
  IntColumn get repeatInterval => integer().withDefault(const Constant(1))();

  /// Hebdomadaire : masque des jours (bit 0 = lundi). Mensuel et annuel :
  /// jour du mois voulu.
  IntColumn get repeatDays => integer().nullable()();

  /// Fin de la répétition : date, ou nombre d'occurrences restantes
  /// (celle-ci comprise). Les deux null : sans fin.
  DateTimeColumn get repeatUntil => dateTime().nullable()();
  IntColumn get repeatCount => integer().nullable()();

  /// Échéance de la série d'une tâche répétée reportée.
  DateTimeColumn get seriesDueAt => dateTime().nullable()();

  /// Alerte en minutes avant l'échéance (null : aucune).
  IntColumn get remindBeforeMinutes => integer().nullable()();

  // --- Google Tasks ---------------------------------------------------------
  /// Rang chez Google (ordre manuel).
  TextColumn get position => text().nullable()();
  TextColumn get googleId => text().nullable()();

  /// Valeur « updated » de Google au dernier import.
  TextColumn get googleUpdated => text().nullable()();

  /// JSON `[{"type":…,"description":…,"link":…}]`.
  TextColumn get links => text().nullable()();
  TextColumn get webViewLink => text().nullable()();

  /// Tâche attribuée (Docs, Chat) : JSON `{"surface":…,"link":…}`.
  TextColumn get assignment => text().nullable()();

  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [TaskLists, Tasks])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'taskable'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await into(taskLists).insert(initialList());
    },
  );

  /// Liste d'origine. Date ancienne : une liste renommée ailleurs l'emporte à
  /// la synchro.
  static TaskList initialList() {
    final old = DateTime(2000);
    return TaskList(
      id: defaultListId,
      name: '',
      icon: 'checklist',
      color: 0xFFE8670D,
      deleted: false,
      createdAt: old,
      updatedAt: old,
    );
  }

  Stream<List<Task>> watchTasks() =>
      (select(tasks)..where((t) => t.deleted.equals(false))).watch();

  Stream<List<TaskList>> watchLists() =>
      (select(taskLists)
            ..where((l) => l.deleted.equals(false))
            ..orderBy([(l) => OrderingTerm(expression: l.createdAt)]))
          .watch();

  Future<List<Task>> allTasks() => select(tasks).get();
  Future<List<TaskList>> allLists() => select(taskLists).get();

  Future<Task?> findTask(String id) =>
      (select(tasks)..where((t) => t.id.equals(id))).getSingleOrNull();

  // `toCompanion(false)` : les valeurs vidées (échéance…) sont écrites.
  Future<void> upsertTask(Task task) =>
      into(tasks).insertOnConflictUpdate(task.toCompanion(false));

  Future<void> upsertList(TaskList list) =>
      into(taskLists).insertOnConflictUpdate(list.toCompanion(false));

  Future<void> upsertAll(List<TaskList> lists, List<Task> all) => batch((b) {
    b.insertAllOnConflictUpdate(taskLists, [
      for (final l in lists) l.toCompanion(false),
    ]);
    b.insertAllOnConflictUpdate(tasks, [
      for (final t in all) t.toCompanion(false),
    ]);
  });

  /// Restauration d'une sauvegarde : tout est remplacé.
  Future<void> replaceAll(List<TaskList> lists, List<Task> all) =>
      transaction(() async {
        await delete(tasks).go();
        await delete(taskLists).go();
        await upsertAll(lists.isEmpty ? [initialList()] : lists, all);
      });

  /// Efface les suppressions plus anciennes que [retention].
  Future<void> purgeTombstones(Duration retention) async {
    final limit = DateTime.now().subtract(retention);
    await (delete(tasks)..where(
          (t) => t.deleted.equals(true) & t.updatedAt.isSmallerThanValue(limit),
        ))
        .go();
    await (delete(taskLists)..where(
          (l) => l.deleted.equals(true) & l.updatedAt.isSmallerThanValue(limit),
        ))
        .go();
  }
}
