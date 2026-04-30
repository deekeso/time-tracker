import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/models.dart';
import '../data/repository.dart';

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

class _ItemsUpdated extends EntriesEvent {
  const _ItemsUpdated(this.items);
  final List<TimeEntry> items;
  @override
  List<Object?> get props => [items];
}

class _WatchFailed extends EntriesEvent {
  const _WatchFailed(this.message);
  final String message;
  @override
  List<Object?> get props => [message];
}

class EntriesState extends Equatable {
  const EntriesState({
    this.items = const [],
    this.people = const [],
    this.tasks = const [],
    this.date,
    this.personId,
    this.loading = true,
    this.error,
  });

  final List<TimeEntry> items;
  final List<Person> people;
  final List<Task> tasks;
  final DateTime? date;
  final int? personId;
  final bool loading;
  final String? error;

  int? get personIdForDropdown {
    final id = personId;
    if (id == null) return null;
    return people.any((p) => p.id == id) ? id : null;
  }

  EntriesState copyWith({
    List<TimeEntry>? items,
    List<Person>? people,
    List<Task>? tasks,
    DateTime? date,
    int? personId,
    bool? loading,
    String? error,
    bool clearFilters = false,
    bool clearError = false,
  }) {
    return EntriesState(
      items: items ?? this.items,
      people: people ?? this.people,
      tasks: tasks ?? this.tasks,
      date: clearFilters ? null : (date ?? this.date),
      personId: clearFilters ? null : (personId ?? this.personId),
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
    );
  }

  @override
  List<Object?> get props => [items, people, tasks, date, personId, loading, error];
}

class EntriesBloc extends Bloc<EntriesEvent, EntriesState> {
  EntriesBloc(this._repo) : super(const EntriesState()) {
    on<EntriesStarted>((_, emit) async => _subscribe(emit));
    on<EntriesFilterChanged>((e, emit) async {
      emit(state.copyWith(
        date: e.date,
        personId: e.personId,
        clearFilters: e.clear,
        loading: true,
        clearError: true,
      ));
      await _subscribe(emit);
    });
    on<_ItemsUpdated>(
      (e, emit) => emit(state.copyWith(items: e.items, loading: false, clearError: true)),
    );
    on<_WatchFailed>(
      (e, emit) => emit(state.copyWith(loading: false, error: e.message)),
    );
  }

  final TimesheetRepository _repo;
  StreamSubscription<List<TimeEntry>>? _sub;

  Future<void> _subscribe(Emitter<EntriesState> emit) async {
    await _sub?.cancel();
    try {
      final people = await _repo.people();
      final tasks = await _repo.tasks();
      var pid = state.personId;
      if (pid != null && !people.any((p) => p.id == pid)) pid = null;
      emit(EntriesState(
        items: state.items,
        people: people,
        tasks: tasks,
        date: state.date,
        personId: pid,
        loading: true,
      ));
    } catch (e) {
      emit(state.copyWith(loading: false, error: '$e'));
      return;
    }

    _sub = _repo
        .watchEntries(date: state.date, personId: state.personId)
        .listen(
          (items) => add(_ItemsUpdated(items)),
          onError: (e, _) => add(_WatchFailed('$e')),
        );
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
