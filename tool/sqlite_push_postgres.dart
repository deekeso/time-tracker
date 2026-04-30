// Pushes pending `time_entries` from a Drift SQLite file into Postgres.
//
// Runs on the **Dart VM** (your PC) with PG* env vars — same network as
// `db_sync_postgres.dart`. Use this when the Flutter app cannot open TCP to
// Postgres from the phone/emulator (firewall, listen_addresses, wrong host).
//
// Drift stores `date` as Unix **seconds** (integer). `pending_sync` is 0/1.
//
// Typical flow:
//   1. Copy the app DB from the device (Device File Explorer or adb).
//   2. `dart run tool/db_sync_postgres.dart` on the Postgres host.
//   3. `dart run tool/sqlite_push_postgres.dart /path/to/time_tracker.sqlite`
//
// Env: PGHOST, PGPORT, PGUSER, PGPASSWORD, PGDATABASE, PGSCHEMA,
// optional PG_SSL (disable|require|verifyFull), PG_CONNECT_TIMEOUT_SEC.

import 'dart:io';

import 'package:postgres/postgres.dart';
import 'package:sqlite3/sqlite3.dart';

Future<void> main(List<String> args) async {
  if (args.isEmpty || args.contains('-h') || args.contains('--help')) {
    stderr
      ..writeln('Usage: dart run tool/sqlite_push_postgres.dart <sqlite-file>')
      ..writeln('')
      ..writeln('Uploads rows where pending_sync = 1 to Postgres (PG* env).')
      ..writeln('Does not modify the SQLite file.');
    exit(args.isEmpty ? 64 : 0);
  }

  final sqlitePath = args.firstWhere((a) => !a.startsWith('-'), orElse: () => '');
  if (sqlitePath.isEmpty) {
    stderr.writeln('Missing path to SQLite file.');
    exit(64);
  }

  final file = File(sqlitePath);
  if (!file.existsSync()) {
    stderr.writeln('File not found: ${file.absolute.path}');
    exit(1);
  }

  final host = Platform.environment['PGHOST'] ?? 'localhost';
  final port = int.parse(Platform.environment['PGPORT'] ?? '5432');
  final user = Platform.environment['PGUSER'] ?? 'admin';
  final password = Platform.environment['PGPASSWORD'] ?? 'postgresql';
  final dbName = Platform.environment['PGDATABASE'] ?? 'time_tracker_db';
  final schema = Platform.environment['PGSCHEMA'] ?? 'time_tracker';
  final sslMode = _sslFromEnv(Platform.environment['PG_SSL']);
  final timeoutSec = int.tryParse(
        Platform.environment['PG_CONNECT_TIMEOUT_SEC'] ?? '60',
      ) ??
      60;
  final connectTimeout = Duration(seconds: timeoutSec.clamp(5, 120));

  final sqlite = sqlite3.open(file.path, mode: OpenMode.readOnly);
  try {
    final rows = sqlite.select(
      'SELECT id, person_id, task_id, date, start_minutes, end_minutes, notes, '
      'pending_sync, remote_id FROM time_entries WHERE pending_sync = 1 '
      'ORDER BY id',
    );
    if (rows.isEmpty) {
      stdout.writeln('No rows with pending_sync = 1 in ${file.path}');
      return;
    }

    final conn = await Connection.open(
      Endpoint(
        host: host,
        port: port,
        database: dbName,
        username: user,
        password: password,
      ),
      settings: ConnectionSettings(
        sslMode: sslMode,
        connectTimeout: connectTimeout,
      ),
    );
    try {
      await _verifyPostgresReady(conn, schema);

      var done = 0;
      for (final r in rows) {
        final day = _readDriftDate(r['date']);
        final notes = r['notes'] as String?;
        final remoteId = r['remote_id'] as int?;

        if (remoteId == null) {
          await conn.execute(
            Sql.named('''
              INSERT INTO time_entries
                (person_id, task_id, date, start_minutes, end_minutes, notes)
              VALUES (@p, @t, @d, @s, @e, @n);
            '''),
            parameters: {
              'p': r['person_id'] as int,
              't': r['task_id'] as int,
              'd': day,
              's': r['start_minutes'] as int,
              'e': r['end_minutes'] as int,
              'n': notes,
            },
          );
        } else {
          await conn.execute(
            Sql.named('''
              UPDATE time_entries SET
                person_id = @p, task_id = @t, date = @d,
                start_minutes = @s, end_minutes = @e, notes = @n
              WHERE id = @rid;
            '''),
            parameters: {
              'p': r['person_id'] as int,
              't': r['task_id'] as int,
              'd': day,
              's': r['start_minutes'] as int,
              'e': r['end_minutes'] as int,
              'n': notes,
              'rid': remoteId,
            },
          );
        }
        done++;
      }

      stdout.writeln(
        '✓ Pushed $done pending entr${done == 1 ? 'y' : 'ies'} from SQLite to '
        '$host:$port/$dbName ($schema). SQLite file was not modified.',
      );
    } finally {
      await conn.close();
    }
  } finally {
    sqlite.dispose();
  }
}

SslMode _sslFromEnv(String? raw) {
  final s = (raw ?? 'disable').toLowerCase();
  if (s == 'require') return SslMode.require;
  if (s == 'verify' || s == 'verifyfull' || s == 'verify_full') {
    return SslMode.verifyFull;
  }
  return SslMode.disable;
}

DateTime _readDriftDate(Object? sqlValue) {
  final unixSeconds = switch (sqlValue) {
    int() => sqlValue,
    BigInt() => sqlValue.toInt(),
    _ => int.parse(sqlValue.toString()),
  };
  return DateTime.fromMillisecondsSinceEpoch(unixSeconds * 1000, isUtc: true)
      .toLocal();
}

Future<void> _verifyPostgresReady(Connection conn, String schema) async {
  final q = '"${schema.replaceAll('"', '""')}"';
  await conn.execute('SET search_path TO $q;');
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
      'Postgres responded but `time_entries` is missing in schema "$schema". '
      'Run: dart run tool/db_sync_postgres.dart',
    );
  }
}
