// Database sync / seed script.
//
// Usage:
//   dart run tool/db_sync.dart            # seed reference data (idempotent)
//   dart run tool/db_sync.dart --reset    # drop the local DB and re-create it
//
// Native target: writes the SQLite file under the application support
// directory (same path the app uses).
//
// Web target: open the running web app and visit `/#/sync` (handled by the
// app on first launch — Drift on the web seeds reference data automatically
// the first time the IndexedDB-backed database is opened, so re-seeding only
// needs to happen if you wipe browser storage).

import 'dart:io';

import 'package:drift/native.dart';
import 'package:path/path.dart' as p;

import 'package:time_tracker/data/database.dart';

Future<void> main(List<String> args) async {
  final reset = args.contains('--reset');
  final dbPath = p.join(Directory.current.path, '.local', 'time_tracker.sqlite');
  await Directory(p.dirname(dbPath)).create(recursive: true);

  if (reset && File(dbPath).existsSync()) {
    File(dbPath).deleteSync();
    stdout.writeln('• removed $dbPath');
  }

  final db = AppDatabase(NativeDatabase(File(dbPath)));
  await db.ensureSeeded();
  final people = await db.allPeople();
  final tasks = await db.allTasks();
  await db.close();

  stdout
    ..writeln('✓ db ready at $dbPath')
    ..writeln('  people: ${people.length}, tasks: ${tasks.length}');
}
