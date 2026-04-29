import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/db_config.dart';
import '../data/repository.dart';

class SyncState extends Equatable {
  const SyncState({this.busy = false, this.error, this.lastPushed});

  final bool busy;
  final Object? error;
  final int? lastPushed;

  @override
  List<Object?> get props => [busy, error, lastPushed];
}

class SyncCubit extends Cubit<SyncState> {
  SyncCubit(this._repo) : super(const SyncState());

  final TimesheetRepository _repo;

  Future<void> pushToPostgres() async {
    emit(const SyncState(busy: true, error: null, lastPushed: null));
    try {
      final n = await _repo.syncToRemote(DbConfig.fromEnvironment());
      emit(SyncState(busy: false, lastPushed: n));
    } catch (e) {
      emit(SyncState(busy: false, error: e));
    }
  }
}
