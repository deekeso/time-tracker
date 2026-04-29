import 'package:equatable/equatable.dart';

class Person extends Equatable {
  const Person({required this.id, required this.fullName});
  final int id;
  final String fullName;

  @override
  List<Object?> get props => [id, fullName];
}

class Task extends Equatable {
  const Task({required this.id, required this.name, required this.description});
  final int id;
  final String name;
  final String description;

  @override
  List<Object?> get props => [id, name, description];
}

class TimeEntry extends Equatable {
  const TimeEntry({
    required this.id,
    required this.personId,
    required this.taskId,
    required this.date,
    required this.startMinutes,
    required this.endMinutes,
    this.notes,
    this.pendingSync = true,
    this.remoteId,
  });

  final int id;
  final int personId;
  final int taskId;
  final DateTime date;
  final int startMinutes;
  final int endMinutes;
  final String? notes;
  /// `true` until successfully pushed to Postgres (or updated there).
  final bool pendingSync;
  /// Server-side `time_entries.id` after first successful push.
  final int? remoteId;

  @override
  List<Object?> get props =>
      [id, personId, taskId, date, startMinutes, endMinutes, notes, pendingSync, remoteId];
}
