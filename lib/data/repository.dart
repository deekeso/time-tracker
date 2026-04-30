import 'package:drift/drift.dart';

import 'db_config.dart';
import 'local/database.dart';
import 'models.dart';
import 'remote_sync.dart';
import 'sync_models.dart';

class TimesheetRepository {
  TimesheetRepository(this._db);

  final AppDatabase _db;

  Future<SyncToRemoteResult> syncToRemote(
    DbConfig cfg, {
    void Function(SyncProgressPhase phase)? onProgress,
  }) =>
      RemoteSync.syncPending(_db, cfg, onProgress: onProgress);

  Future<List<Person>> people() async {
    final rows = await (_db.select(_db.people)
          ..orderBy([(p) => OrderingTerm(expression: p.fullName)]))
        .get();
    return [for (final r in rows) Person(id: r.id, fullName: r.fullName)];
  }

  Future<List<Task>> tasks() async {
    final rows = await (_db.select(_db.tasks)
          ..orderBy([(t) => OrderingTerm(expression: t.name)]))
        .get();
    return [
      for (final r in rows)
        Task(id: r.id, name: r.name, description: r.description),
    ];
  }

  Stream<List<TimeEntry>> watchEntries({DateTime? date, int? personId}) {
    final q = _db.select(_db.timeEntries)
      ..orderBy([
        (e) => OrderingTerm(expression: e.date, mode: OrderingMode.desc),
        (e) => OrderingTerm(expression: e.startMinutes),
      ]);
    if (date != null) {
      final d = DateTime(date.year, date.month, date.day);
      q.where((e) => e.date.equals(d));
    }
    if (personId != null) q.where((e) => e.personId.equals(personId));
    return q.watch().map((rows) => [for (final r in rows) _map(r)]);
  }

  TimeEntry _map(TimeEntryRow r) => TimeEntry(
        id: r.id,
        personId: r.personId,
        taskId: r.taskId,
        date: r.date,
        startMinutes: r.startMinutes,
        endMinutes: r.endMinutes,
        notes: r.notes,
        pendingSync: r.pendingSync,
        remoteId: r.remoteId,
      );

  Future<void> save({
    int? id,
    required int personId,
    required int taskId,
    required DateTime date,
    required int startMinutes,
    required int endMinutes,
    String? notes,
    int? remoteId,
  }) {
    final day = DateTime(date.year, date.month, date.day);
    return _db.into(_db.timeEntries).insertOnConflictUpdate(TimeEntriesCompanion(
      id: id == null ? const Value.absent() : Value(id),
      personId: Value(personId),
      taskId: Value(taskId),
      date: Value(day),
      startMinutes: Value(startMinutes),
      endMinutes: Value(endMinutes),
      notes: Value(notes),
      pendingSync: const Value(true),
      remoteId: remoteId == null ? const Value.absent() : Value(remoteId),
    ));
  }

  Future<void> delete(int id) =>
      (_db.delete(_db.timeEntries)..where((e) => e.id.equals(id))).go();
}
