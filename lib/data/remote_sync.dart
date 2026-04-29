import 'package:drift/drift.dart';
import 'package:postgres/postgres.dart';

import 'db_config.dart';
import 'local/database.dart';

/// Pushes dirty local rows to Postgres. Opens a short-lived TCP connection
/// only while syncing — the app stays usable offline the rest of the time.
class RemoteSync {
  static Future<int> pushPending(AppDatabase db, DbConfig cfg) async {
    final rows = await (db.select(db.timeEntries)
          ..where((t) => t.pendingSync.equals(true)))
        .get();
    if (rows.isEmpty) return 0;

    final conn = await Connection.open(
      cfg.endpoint,
      settings: const ConnectionSettings(sslMode: SslMode.disable),
    );
    try {
      await conn.execute('SET search_path TO "${cfg.schema}";');
      var done = 0;
      for (final r in rows) {
        final day = DateTime(r.date.year, r.date.month, r.date.day);
        if (r.remoteId == null) {
          final ins = await conn.execute(
            Sql.named('''
              INSERT INTO time_entries
                (person_id, task_id, date, start_minutes, end_minutes, notes)
              VALUES (@p, @t, @d, @s, @e, @n)
              RETURNING id;
            '''),
            parameters: {
              'p': r.personId,
              't': r.taskId,
              'd': day,
              's': r.startMinutes,
              'e': r.endMinutes,
              'n': r.notes,
            },
          );
          final raw = ins.first.first!;
          final serverId = raw is int ? raw : int.parse(raw.toString());
          await (db.update(db.timeEntries)..where((t) => t.id.equals(r.id)))
              .write(TimeEntriesCompanion(
            remoteId: Value(serverId),
            pendingSync: const Value(false),
          ));
        } else {
          await conn.execute(
            Sql.named('''
              UPDATE time_entries SET
                person_id = @p, task_id = @t, date = @d,
                start_minutes = @s, end_minutes = @e, notes = @n
              WHERE id = @rid;
            '''),
            parameters: {
              'p': r.personId,
              't': r.taskId,
              'd': day,
              's': r.startMinutes,
              'e': r.endMinutes,
              'n': r.notes,
              'rid': r.remoteId,
            },
          );
          await (db.update(db.timeEntries)..where((t) => t.id.equals(r.id)))
              .write(const TimeEntriesCompanion(pendingSync: Value(false)));
        }
        done++;
      }
      return done;
    } finally {
      await conn.close();
    }
  }
}
