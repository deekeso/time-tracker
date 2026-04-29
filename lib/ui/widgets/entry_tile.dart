import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/models.dart';

/// Formats minutes-since-midnight as `HH:mm`.
String formatMinutes(int m) {
  final h = (m ~/ 60).toString().padLeft(2, '0');
  final mm = (m % 60).toString().padLeft(2, '0');
  return '$h:$mm';
}

class EntryTile extends StatelessWidget {
  const EntryTile({
    super.key,
    required this.entry,
    required this.personName,
    required this.taskName,
    required this.onTap,
  });

  final TimeEntry entry;
  final String personName;
  final String taskName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final duration = entry.endMinutes - entry.startMinutes;
    final hours = (duration / 60).toStringAsFixed(2);
    return ListTile(
      onTap: onTap,
      leading: Icon(
        entry.pendingSync ? Icons.cloud_off_outlined : Icons.access_time,
        color: entry.pendingSync ? Colors.orange : null,
      ),
      title: Text('$personName • $taskName'),
      subtitle: Text(
        '${DateFormat.yMMMd().format(entry.date)}  '
        '${formatMinutes(entry.startMinutes)}–${formatMinutes(entry.endMinutes)}'
        '${entry.notes?.isNotEmpty == true ? '\n${entry.notes}' : ''}',
      ),
      isThreeLine: entry.notes?.isNotEmpty == true,
      trailing: Text('${hours}h',
          style: Theme.of(context).textTheme.titleMedium),
    );
  }
}
