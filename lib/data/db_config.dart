import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:postgres/postgres.dart';

/// Centralised connection settings. Defaults match the project brief and can
/// be overridden at build time with `--dart-define=PG_HOST=… PG_USER=…`.
///
/// Platform notes (handled automatically by [defaultHost]):
/// - **Android emulator** sees the host machine at `10.0.2.2`, not `localhost`.
/// - **iOS simulator / desktop** use `127.0.0.1` when Postgres listens on IPv4
///   only (`localhost` can resolve to `::1` first).
/// - **Web** is unsupported (the postgres package needs raw TCP sockets).
///
/// Managed Postgres often requires TLS: `--dart-define=PG_SSL=require`.
class DbConfig {
  const DbConfig({
    required this.host,
    required this.port,
    required this.database,
    required this.username,
    required this.password,
    required this.schema,
    required this.sslMode,
    required this.connectTimeout,
  });

  final String host;
  final int port;
  final String database;
  final String username;
  final String password;
  final String schema;
  final SslMode sslMode;
  final Duration connectTimeout;

  static const _envHost = String.fromEnvironment('PG_HOST');
  static const _envPort = int.fromEnvironment('PG_PORT', defaultValue: 5432);
  static const _envDb = String.fromEnvironment('PG_DB', defaultValue: 'time_tracker_db');
  static const _envUser = String.fromEnvironment('PG_USER', defaultValue: 'admin');
  static const _envPass = String.fromEnvironment('PG_PASS', defaultValue: 'postgresql');
  static const _envSchema = String.fromEnvironment('PG_SCHEMA', defaultValue: 'time_tracker');
  static const _envSsl = String.fromEnvironment('PG_SSL', defaultValue: 'disable');
  static const _envConnectTimeoutSec =
      int.fromEnvironment('PG_CONNECT_TIMEOUT_SEC', defaultValue: 60);

  factory DbConfig.fromEnvironment() => DbConfig(
        host: _envHost.isNotEmpty ? _envHost : defaultHost(),
        port: _envPort,
        database: _envDb,
        username: _envUser,
        password: _envPass,
        schema: _envSchema,
        sslMode: _parseSslMode(_envSsl),
        connectTimeout: Duration(seconds: _envConnectTimeoutSec.clamp(5, 120)),
      );

  static String defaultHost() {
    if (kIsWeb) return '127.0.0.1';
    return Platform.isAndroid ? '10.0.2.2' : '127.0.0.1';
  }

  static SslMode _parseSslMode(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'require':
      case 'prefer':
        return SslMode.require;
      case 'verify':
      case 'verifyfull':
      case 'verify_full':
        return SslMode.verifyFull;
      case 'disable':
      case '':
      default:
        return SslMode.disable;
    }
  }

  /// Double-quoted identifier for `SET search_path TO …`.
  String get quotedSchemaSql {
    final escaped = schema.replaceAll('"', '""');
    return '"$escaped"';
  }

  Endpoint get endpoint => Endpoint(
        host: host,
        port: port,
        database: database,
        username: username,
        password: password,
      );

  /// TCP endpoint with [host] resolved to an IPv4 literal when possible.
  ///
  /// `package:postgres` calls `Socket.connect(host, …)` with a string host.
  /// On some Android stacks that prefers IPv6, a hostname that also has an AAAA
  /// record (or wrong ordering) can sit until TCP timeout while Postgres only
  /// listens on IPv4 — this avoids that path.
  Future<Endpoint> resolveEndpoint() async {
    final resolvedHost = await _resolveHostPreferIpv4(host);
    return Endpoint(
      host: resolvedHost,
      port: port,
      database: database,
      username: username,
      password: password,
    );
  }

  Duration get _dnsLookupTimeout => Duration(
        seconds: (connectTimeout.inSeconds * 0.5).ceil().clamp(3, 20),
      );

  Future<String> _resolveHostPreferIpv4(String host) async {
    final parsed = InternetAddress.tryParse(host);
    if (parsed != null) {
      return parsed.address;
    }
    try {
      final v4 = await InternetAddress.lookup(
        host,
        type: InternetAddressType.IPv4,
      ).timeout(_dnsLookupTimeout);
      if (v4.isNotEmpty) return v4.first.address;
    } on SocketException {
      // No usable A record; try AAAA / dual-stack below.
    }
    final list = await InternetAddress.lookup(
      host,
      type: InternetAddressType.any,
    ).timeout(_dnsLookupTimeout);
    if (list.isEmpty) {
      throw SocketException('DNS returned no addresses for host: $host');
    }
    return list.first.address;
  }

  ConnectionSettings get connectionSettings => ConnectionSettings(
        sslMode: sslMode,
        connectTimeout: connectTimeout,
      );
}
