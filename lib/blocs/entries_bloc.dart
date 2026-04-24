import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/database.dart';
import '../data/repository.dart';

// ---- Events ----------------------------------------------------------------

abstract class EntriesEvent extends Equatable {
  const EntriesEvent();
  @override
  List<Object?> get props => const [];
}

class EntriesStarted extends EntriesEvent {
  const EntriesStarted();
}

class EntriesFilterChanged extends EntriesEvent {
  const EntriesFilterChanged({this.date, this.personId, this.clear = false});
  final DateTime? date;
  final int? personId;
  final bool clear;

  @override
  List<Object?> get props => [date, personId, clear];
}

class _EntriesUpdated extends EntriesEvent {
  const _EntriesUpdated(this.items);
  final List<TimeEntry> items;
  @override
  List<Object?> get props => [items];
}

// ---- State -----------------------------------------------------------------

class EntriesState extends Equatable {
  const EntriesState({
    this.items = const [],
    this.date,
    this.personId,
    this.loading = true,
  });

  final List<TimeEntry> items;
  final DateTime? date;
  final int? personId;
  final bool loading;

  EntriesState copyWith({
    List<TimeEntry>? items,
    DateTime? date,
    int? personId,
    bool? loading,
    bool clearFilters = false,
  }) {
    return EntriesState(
      items: items ?? this.items,
      date: clearFilters ? null : (date ?? this.date),
      personId: clearFilters ? null : (personId ?? this.personId),
      loading: loading ?? this.loading,
    );
  }

  @override
  List<Object?> get props => [items, date, personId, loading];
}

// ---- BLoC ------------------------------------------------------------------

class EntriesBloc extends Bloc<EntriesEvent, EntriesState> {
  EntriesBloc(this._repo) : super(const EntriesState()) {
    on<EntriesStarted>((_, emit) => _subscribe(emit));
    on<EntriesFilterChanged>((e, emit) async {
      emit(state.copyWith(
        date: e.date,
        personId: e.personId,
        clearFilters: e.clear,
        loading: true,
      ));
      await _subscribe(emit);
    });
    on<_EntriesUpdated>(
      (e, emit) => emit(state.copyWith(items: e.items, loading: false)),
    );
  }

  final TimesheetRepository _repo;
  StreamSubscription<List<TimeEntry>>? _sub;

  Future<void> _subscribe(Emitter<EntriesState> emit) async {
    await _sub?.cancel();
    _sub = _repo
        .watchEntries(date: state.date, personId: state.personId)
        .listen((items) => add(_EntriesUpdated(items)));
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
