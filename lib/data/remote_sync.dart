import 'package:drift/drift.dart';
import 'package:postgres/postgres.dart';

import 'db_config.dart';
import 'local/database.dart';
import 'sync_models.dart';

/// Pushes dirty local rows to Postgres. Flow: **open TCP** → **verify DB +
/// `time_entries` in schema** → **upload pending SQLite rows** → close.
class RemoteSync {
  /// Connects to Postgres, validates [cfg.schema], then uploads pending rows.
  static Future<SyncToRemoteResult> syncPending(
    AppDatabase db,
    DbConfig cfg, {
    void Function(SyncProgressPhase phase)? onProgress,
  }) async {
    onProgress?.call(SyncProgressPhase.connecting);
    final endpoint = await cfg.resolveEndpoint();
    final conn = await Connection.open(
      endpoint,
      settings: cfg.connectionSettings,
    );
    try {
      await _verifyRemoteReady(conn, cfg);

      final rows = await (db.select(db.timeEntries)
            ..where((t) => t.pendingSync.equals(true)))
          .get();
      if (rows.isEmpty) {
        return SyncToRemoteResult(
          entriesPushed: 0,
          message: 'Connected to ${hostSummary(cfg)}. '
              'No pending entries to upload.',
        );
      }

      onProgress?.call(SyncProgressPhase.syncing);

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

      return SyncToRemoteResult(
        entriesPushed: done,
        message: 'Connected to ${hostSummary(cfg)}. '
            'Uploaded $done entr${done == 1 ? 'y' : 'ies'} to Postgres.',
      );
    } finally {
      await conn.close();
    }
  }

  static String hostSummary(DbConfig cfg) =>
      '${cfg.host}:${cfg.port}/${cfg.database} (${cfg.schema})';

  /// Confirms the server accepts the session and expected tables exist.
  static Future<void> _verifyRemoteReady(Connection conn, DbConfig cfg) async {
    await conn.execute('SET search_path TO ${cfg.quotedSchemaSql};');
    await conn.execute('SELECT 1');

    final reg = await conn.execute(
      "SELECT to_regclass('time_entries') IS NOT NULL AS ok",
    );
    final ok = reg.first.first;
    final hasTable = ok is bool
        ? ok
        : (ok is int ? ok != 0 : ok.toString().toLowerCase() == 'true');
    if (!hasTable) {
      throw StateError(
        'Postgres responded but `time_entries` is missing in schema '
        '"${cfg.schema}". On the machine that hosts Postgres run:\n'
        'dart run tool/db_sync_postgres.dart',
      );
    }
  }
}
