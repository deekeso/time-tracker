import 'dart:async';

import 'package:postgres/postgres.dart';

import 'db_config.dart';
import 'models.dart';

/// Postgres-backed timesheet repository.
///
/// Postgres has no built-in "watch query" primitive (Drift's strong suit), so
/// we publish updates ourselves via a broadcast [StreamController] that
/// replays after every write. Filtering happens server-side.
class TimesheetRepository {
  TimesheetRepository._(this._conn);

  final Connection _conn;
  final _entriesChanged = StreamController<void>.broadcast();

  static Future<TimesheetRepository> connect(DbConfig cfg) async {
    final conn = await Connection.open(
      cfg.endpoint,
      settings: const ConnectionSettings(sslMode: SslMode.disable),
    );
    await conn.execute('SET search_path TO "${cfg.schema}";');
    return TimesheetRepository._(conn);
  }

  Future<void> close() async {
    await _entriesChanged.close();
    await _conn.close();
  }

  // ---- Reads ----------------------------------------------------------------

  Future<List<Person>> people() async {
    final rows = await _conn
        .execute('SELECT id, full_name FROM people ORDER BY full_name;');
    return [
      for (final r in rows) Person(id: r[0] as int, fullName: r[1] as String),
    ];
  }

  Future<List<Task>> tasks() async {
    final rows = await _conn.execute(
      'SELECT id, name, description FROM tasks ORDER BY name;',
    );
    return [
      for (final r in rows)
        Task(id: r[0] as int, name: r[1] as String, description: r[2] as String),
    ];
  }

  /// Streams entries with optional filters. Re-fetches on every write.
  Stream<List<TimeEntry>> watchEntries({DateTime? date, int? personId}) async* {
    yield await _fetchEntries(date: date, personId: personId);
    await for (final _ in _entriesChanged.stream) {
      yield await _fetchEntries(date: date, personId: personId);
    }
  }

  Future<List<TimeEntry>> _fetchEntries({DateTime? date, int? personId}) async {
    final where = <String>[];
    final params = <String, Object?>{};
    if (date != null) {
      where.add('date = @d');
      params['d'] = DateTime(date.year, date.month, date.day);
    }
    if (personId != null) {
      where.add('person_id = @p');
      params['p'] = personId;
    }
    final clause = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    final rows = await _conn.execute(
      Sql.named('''
        SELECT id, person_id, task_id, date, start_minutes, end_minutes, notes
        FROM time_entries $clause
        ORDER BY date DESC, start_minutes ASC;
      '''),
      parameters: params,
    );
    return [
      for (final r in rows)
        TimeEntry(
          id: r[0] as int,
          personId: r[1] as int,
          taskId: r[2] as int,
          date: r[3] as DateTime,
          startMinutes: r[4] as int,
          endMinutes: r[5] as int,
          notes: r[6] as String?,
        ),
    ];
  }

  // ---- Writes ---------------------------------------------------------------

  Future<void> save({
    int? id,
    required int personId,
    required int taskId,
    required DateTime date,
    required int startMinutes,
    required int endMinutes,
    String? notes,
  }) async {
    final params = {
      'person_id': personId,
      'task_id': taskId,
      'date': DateTime(date.year, date.month, date.day),
      'start': startMinutes,
      'end': endMinutes,
      'notes': notes,
    };
    if (id == null) {
      await _conn.execute(
        Sql.named('''
          INSERT INTO time_entries
            (person_id, task_id, date, start_minutes, end_minutes, notes)
          VALUES (@person_id, @task_id, @date, @start, @end, @notes);
        '''),
        parameters: params,
      );
    } else {
      await _conn.execute(
        Sql.named('''
          UPDATE time_entries SET
            person_id = @person_id, task_id = @task_id, date = @date,
            start_minutes = @start, end_minutes = @end, notes = @notes
          WHERE id = @id;
        '''),
        parameters: {...params, 'id': id},
      );
    }
    _entriesChanged.add(null);
  }

  Future<void> delete(int id) async {
    await _conn.execute(
      Sql.named('DELETE FROM time_entries WHERE id = @id;'),
      parameters: {'id': id},
    );
    _entriesChanged.add(null);
  }
}
