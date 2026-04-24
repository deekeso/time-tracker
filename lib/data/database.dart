import 'package:drift/drift.dart';

part 'database.g.dart';

/// People are read-only reference data populated on first launch.
@DataClassName('Person')
class People extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get fullName => text().withLength(min: 1, max: 100)();
}

/// Tasks are read-only reference data populated on first launch.
class Tasks extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  TextColumn get description => text().withLength(max: 280)();
}

/// A single timesheet record.
///
/// Start/end are stored as integer minutes since midnight (0–1440) to avoid
/// timezone ambiguity; [date] holds the calendar date.
class TimeEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get personId =>
      integer().references(People, #id, onDelete: KeyAction.restrict)();
  IntColumn get taskId =>
      integer().references(Tasks, #id, onDelete: KeyAction.restrict)();
  DateTimeColumn get date => dateTime()();
  IntColumn get startMinutes => integer()();
  IntColumn get endMinutes => integer()();
  TextColumn get notes => text().nullable()();
}

@DriftDatabase(tables: [People, Tasks, TimeEntries])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _seedReferenceData();
        },
      );

  /// Inserts demo People & Tasks. Safe to call repeatedly — it no-ops when
  /// rows already exist (used by the [`tool/db_sync.dart`] script too).
  Future<void> _seedReferenceData() async {
    final hasPeople = (await select(people).get()).isNotEmpty;
    if (!hasPeople) {
      await batch((b) => b.insertAll(people, const [
            PeopleCompanion(fullName: Value('Alice Johnson')),
            PeopleCompanion(fullName: Value('Bob Martinez')),
            PeopleCompanion(fullName: Value('Carla Singh')),
            PeopleCompanion(fullName: Value('Daniel Park')),
          ]));
    }
    final hasTasks = (await select(tasks).get()).isNotEmpty;
    if (!hasTasks) {
      await batch((b) => b.insertAll(tasks, const [
            TasksCompanion(
              name: Value('Development'),
              description: Value('Writing application code & unit tests.'),
            ),
            TasksCompanion(
              name: Value('Code Review'),
              description: Value('Reviewing pull requests for the team.'),
            ),
            TasksCompanion(
              name: Value('Meeting'),
              description: Value('Stand-ups, planning, retros, etc.'),
            ),
            TasksCompanion(
              name: Value('Documentation'),
              description: Value('Authoring specs, READMEs and ADRs.'),
            ),
          ]));
    }
  }

  /// Public hook used by the db-sync script to (re)seed reference data.
  Future<void> ensureSeeded() => _seedReferenceData();

  // ---- Reads ----------------------------------------------------------------

  Future<List<Person>> allPeople() => (select(people)
        ..orderBy([(p) => OrderingTerm(expression: p.fullName)]))
      .get();

  Future<List<Task>> allTasks() => (select(tasks)
        ..orderBy([(t) => OrderingTerm(expression: t.name)]))
      .get();

  /// Streams entries with optional filters; UI rebuilds reactively.
  Stream<List<TimeEntry>> watchEntries({DateTime? date, int? personId}) {
    final q = select(timeEntries)
      ..orderBy([
        (e) => OrderingTerm(expression: e.date, mode: OrderingMode.desc),
        (e) => OrderingTerm(expression: e.startMinutes),
      ]);
    if (date != null) {
      final day = DateTime(date.year, date.month, date.day);
      q.where((e) => e.date.equals(day));
    }
    if (personId != null) {
      q.where((e) => e.personId.equals(personId));
    }
    return q.watch();
  }

  // ---- Writes ---------------------------------------------------------------

  Future<int> upsertEntry(TimeEntriesCompanion entry) =>
      into(timeEntries).insertOnConflictUpdate(entry);

  Future<int> deleteEntry(int id) =>
      (delete(timeEntries)..where((e) => e.id.equals(id))).go();
}
