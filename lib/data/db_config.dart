import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:postgres/postgres.dart';

/// Centralised connection settings. Defaults match the project brief and can
/// be overridden at build time with `--dart-define=PG_HOST=… PG_USER=…`.
///
/// Platform notes (handled automatically by [defaultHost]):
/// - **Android emulator** sees the host machine at `10.0.2.2`, not `localhost`.
/// - **iOS simulator / desktop** uses `localhost` directly.
/// - **Web** is unsupported (the postgres package needs raw TCP sockets).
class DbConfig {
  const DbConfig({
    required this.host,
    required this.port,
    required this.database,
    required this.username,
    required this.password,
    required this.schema,
  });

  final String host;
  final int port;
  final String database;
  final String username;
  final String password;
  final String schema;

  static const _envHost = String.fromEnvironment('PG_HOST');
  static const _envPort = int.fromEnvironment('PG_PORT', defaultValue: 5432);
  static const _envDb = String.fromEnvironment('PG_DB', defaultValue: 'time_tracker_db');
  static const _envUser = String.fromEnvironment('PG_USER', defaultValue: 'admin');
  static const _envPass = String.fromEnvironment('PG_PASS', defaultValue: 'postgresql');
  static const _envSchema = String.fromEnvironment('PG_SCHEMA', defaultValue: 'time_tracker');

  factory DbConfig.fromEnvironment() => DbConfig(
        host: _envHost.isNotEmpty ? _envHost : defaultHost(),
        port: _envPort,
        database: _envDb,
        username: _envUser,
        password: _envPass,
        schema: _envSchema,
      );

  static String defaultHost() {
    if (kIsWeb) return 'localhost';
    return Platform.isAndroid ? '10.0.2.2' : 'localhost';
  }

  Endpoint get endpoint => Endpoint(
        host: host,
        port: port,
        database: database,
        username: username,
        password: password,
      );
}
