// Mirrors the SQLite schema into a local Postgres instance and seeds the
// reference data, so reviewers can browse the database with any SQL client.
//
// Connection defaults match the brief (host: admin, password: postgresql) but
// are overridable via env vars:
//
//   PGHOST     (default: localhost)
//   PGPORT     (default: 5432)
//   PGUSER     (default: admin)
//   PGPASSWORD (default: postgresql)
//   PGDATABASE (default: time_tracker_db — auto-created if missing & allowed)
//   PGSCHEMA   (default: time_tracker — created if missing)
//
// Usage:
//   dart run tool/db_sync_postgres.dart           # idempotent sync + seed
//   dart run tool/db_sync_postgres.dart --reset   # drop & recreate tables

import 'dart:io';

import 'package:postgres/postgres.dart';

const _people = [
  'Alice Johnson',
  'Bob Martinez',
  'Carla Singh',
  'Daniel Park',
];

const _tasks = [
  ('Development', 'Writing application code & unit tests.'),
  ('Code Review', 'Reviewing pull requests for the team.'),
  ('Meeting', 'Stand-ups, planning, retros, etc.'),
  ('Documentation', 'Authoring specs, READMEs and ADRs.'),
];

Future<void> main(List<String> args) async {
  final reset = args.contains('--reset');

  final host = Platform.environment['PGHOST'] ?? 'localhost';
  final port = int.parse(Platform.environment['PGPORT'] ?? '5432');
  final user = Platform.environment['PGUSER'] ?? 'admin';
  final password = Platform.environment['PGPASSWORD'] ?? 'postgresql';
  final dbName = Platform.environment['PGDATABASE'] ?? 'time_tracker_db';
  final schema = Platform.environment['PGSCHEMA'] ?? 'time_tracker';

  await _ensureDatabaseExists(host, port, user, password, dbName);

  final conn = await Connection.open(
    Endpoint(
      host: host,
      port: port,
      database: dbName,
      username: user,
      password: password,
    ),
    settings: const ConnectionSettings(sslMode: SslMode.disable),
  );

  try {
    final qSchema = '"${schema.replaceAll('"', '""')}"';
    await conn.execute('CREATE SCHEMA IF NOT EXISTS $qSchema;');
    await conn.execute('SET search_path TO $qSchema;');

    if (reset) {
      await conn.execute('DROP TABLE IF EXISTS time_entries CASCADE;');
      await conn.execute('DROP TABLE IF EXISTS tasks CASCADE;');
      await conn.execute('DROP TABLE IF EXISTS people CASCADE;');
      stdout.writeln('• dropped existing tables in $qSchema');
    }

    await _createSchema(conn);
    await _seed(conn);

    final p = await conn.execute('SELECT count(*) FROM people;');
    final t = await conn.execute('SELECT count(*) FROM tasks;');
    final e = await conn.execute('SELECT count(*) FROM time_entries;');
    stdout
      ..writeln('✓ synced $dbName.$schema @ $host:$port as $user')
      ..writeln('  people: ${p.first.first}, tasks: ${t.first.first}, '
          'time_entries: ${e.first.first}');
  } finally {
    await conn.close();
  }
}

/// Connects to the maintenance `postgres` DB and creates [dbName] if missing.
Future<void> _ensureDatabaseExists(String host, int port, String user,
    String password, String dbName) async {
  final admin = await Connection.open(
    Endpoint(
      host: host,
      port: port,
      database: 'postgres',
      username: user,
      password: password,
    ),
    settings: const ConnectionSettings(sslMode: SslMode.disable),
  );
  try {
    final exists = await admin.execute(
      Sql.named('SELECT 1 FROM pg_database WHERE datname = @n'),
      parameters: {'n': dbName},
    );
    if (exists.isEmpty) {
      try {
        // Identifiers can't be parameterised; quote and escape manually.
        await admin
            .execute('CREATE DATABASE "${dbName.replaceAll('"', '""')}"');
        stdout.writeln('• created database $dbName');
      } on ServerException catch (e) {
        stderr.writeln(
            '✗ cannot create database "$dbName" ($user lacks CREATEDB): ${e.message}');
        stderr.writeln(
            '  → create it manually or set PGDATABASE to an existing one.');
        exit(1);
      }
    }
  } finally {
    await admin.close();
  }
}

Future<void> _createSchema(Connection c) async {
  await c.execute('''
    CREATE TABLE IF NOT EXISTS people (
      id        SERIAL PRIMARY KEY,
      full_name TEXT NOT NULL
    );
  ''');
  await c.execute('''
    CREATE TABLE IF NOT EXISTS tasks (
      id          SERIAL PRIMARY KEY,
      name        TEXT NOT NULL,
      description TEXT NOT NULL
    );
  ''');
  await c.execute('''
    CREATE TABLE IF NOT EXISTS time_entries (
      id             SERIAL PRIMARY KEY,
      person_id      INTEGER NOT NULL REFERENCES people(id) ON DELETE RESTRICT,
      task_id        INTEGER NOT NULL REFERENCES tasks(id)  ON DELETE RESTRICT,
      date           DATE    NOT NULL,
      start_minutes  INTEGER NOT NULL CHECK (start_minutes BETWEEN 0 AND 1440),
      end_minutes    INTEGER NOT NULL CHECK (end_minutes   BETWEEN 0 AND 1440),
      notes          TEXT,
      CHECK (end_minutes > start_minutes)
    );
  ''');
}

Future<void> _seed(Connection c) async {
  for (final name in _people) {
    await c.execute(
      Sql.named('''
        INSERT INTO people (full_name)
        SELECT @n
        WHERE NOT EXISTS (SELECT 1 FROM people WHERE full_name = @n);
      '''),
      parameters: {'n': name},
    );
  }
  for (final (name, desc) in _tasks) {
    await c.execute(
      Sql.named('''
        INSERT INTO tasks (name, description)
        SELECT @n, @d
        WHERE NOT EXISTS (SELECT 1 FROM tasks WHERE name = @n);
      '''),
      parameters: {'n': name, 'd': desc},
    );
  }
}
