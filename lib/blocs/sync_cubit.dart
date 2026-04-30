import 'dart:async';
import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/db_config.dart';
import '../data/repository.dart';
import '../data/sync_models.dart';

class SyncState extends Equatable {
  const SyncState({
    this.busy = false,
    this.phase = SyncProgressPhase.idle,
    this.error,
    this.lastPushed,
    this.successMessage,
  });

  final bool busy;
  final SyncProgressPhase phase;
  final Object? error;
  final int? lastPushed;
  final String? successMessage;

  @override
  List<Object?> get props => [busy, phase, error, lastPushed, successMessage];
}

class SyncCubit extends Cubit<SyncState> {
  SyncCubit(this._repo) : super(const SyncState());

  final TimesheetRepository _repo;

  Future<void> pushToPostgres() async {
    emit(const SyncState(
      busy: true,
      phase: SyncProgressPhase.connecting,
      error: null,
      successMessage: null,
      lastPushed: null,
    ));
    final cfg = DbConfig.fromEnvironment();
    try {
      final r = await _repo.syncToRemote(
        cfg,
        onProgress: (p) => emit(SyncState(
          busy: true,
          phase: p,
          error: null,
          successMessage: null,
          lastPushed: null,
        )),
      );
      emit(SyncState(
        busy: false,
        phase: SyncProgressPhase.idle,
        lastPushed: r.entriesPushed,
        successMessage: r.message,
      ));
    } catch (e) {
      emit(SyncState(
        busy: false,
        phase: SyncProgressPhase.idle,
        error: _formatSyncError(e, cfg),
      ));
    }
  }

  static String _formatSyncError(Object e, DbConfig cfg) {
    if (e is TimeoutException) {
      return 'Connection timed out to Postgres at ${cfg.host}:${cfg.port}. '
          'Check PG_HOST (phone: PC LAN IP, or adb reverse tcp:5432 tcp:5432 + '
          'PG_HOST=127.0.0.1), firewall, PG_SSL for cloud, listen_addresses/pg_hba. '
          'Ignore unrelated Android "userfaultfd" log noise.';
    }
    if (e is SocketException) {
      return 'Cannot reach Postgres (${e.message}). '
          'Verify host/port and that Postgres accepts TCP from this device.';
    }
    if (e is StateError) {
      return e.message;
    }
    return e.toString();
  }
}
