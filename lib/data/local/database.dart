import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

@DataClassName('PersonRow')
class People extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get fullName => text().withLength(min: 1, max: 100)();
}

@DataClassName('TaskRow')
class Tasks extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  TextColumn get description => text().withLength(max: 280)();
}

@DataClassName('TimeEntryRow')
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
  BoolColumn get pendingSync =>
      boolean().withDefault(const Constant(true))();
  IntColumn get remoteId => integer().nullable()();
}

@DriftDatabase(tables: [People, Tasks, TimeEntries])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  factory AppDatabase.open() => AppDatabase(driftDatabase(name: 'time_tracker'));

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _seed();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(timeEntries, timeEntries.pendingSync);
            await m.addColumn(timeEntries, timeEntries.remoteId);
          }
        },
      );

  Future<void> _seed() async {
    await batch((b) {
      b.insertAll(people, const [
        PeopleCompanion(fullName: Value('Alice Johnson')),
        PeopleCompanion(fullName: Value('Bob Martinez')),
        PeopleCompanion(fullName: Value('Carla Singh')),
        PeopleCompanion(fullName: Value('Daniel Park')),
      ]);
      b.insertAll(tasks, const [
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
      ]);
    });
  }
}
