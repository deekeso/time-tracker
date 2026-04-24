import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

/// Returns a platform-appropriate Drift executor:
/// - Native (Android/iOS/desktop): SQLite file under app support dir.
/// - Web: IndexedDB-backed sqlite3 wasm worker.
///
/// Kept in a separate file so the pure-Dart [`tool/db_sync.dart`] script can
/// import [`database.dart`] without dragging in Flutter SDK code.
QueryExecutor appDbExecutor() => driftDatabase(name: 'time_tracker');
