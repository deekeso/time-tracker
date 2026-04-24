import 'package:drift/drift.dart';

import 'database.dart';

/// Thin abstraction over [AppDatabase] so widgets/BLoCs never touch SQL
/// directly (clean architecture: data -> domain -> presentation).
class TimesheetRepository {
  TimesheetRepository(this._db);

  final AppDatabase _db;

  Future<List<Person>> people() => _db.allPeople();
  Future<List<Task>> tasks() => _db.allTasks();

  Stream<List<TimeEntry>> watchEntries({DateTime? date, int? personId}) =>
      _db.watchEntries(date: date, personId: personId);

  Future<void> save({
    int? id,
    required int personId,
    required int taskId,
    required DateTime date,
    required int startMinutes,
    required int endMinutes,
    String? notes,
  }) {
    return _db.upsertEntry(TimeEntriesCompanion(
      id: id == null ? const Value.absent() : Value(id),
      personId: Value(personId),
      taskId: Value(taskId),
      date: Value(DateTime(date.year, date.month, date.day)),
      startMinutes: Value(startMinutes),
      endMinutes: Value(endMinutes),
      notes: Value(notes),
    ));
  }

  Future<void> delete(int id) => _db.deleteEntry(id);
}
