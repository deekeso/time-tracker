import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../data/repository.dart';

class TasksPage extends StatefulWidget {
  const TasksPage({super.key});

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  Future<List<Task>>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= context.read<TimesheetRepository>().tasks();
  }

  @override
  Widget build(BuildContext context) {
    final f = _future;
    if (f == null) return const Center(child: CircularProgressIndicator());
    return FutureBuilder<List<Task>>(
      future: f,
      builder: (_, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) return Center(child: Text('${snap.error}'));
        final rows = snap.data;
        if (rows == null || rows.isEmpty) {
          return const Center(child: Text('No tasks.'));
        }
        return ListView.separated(
          itemCount: rows.length,
          separatorBuilder: (_, _) => const Divider(height: 0),
          itemBuilder: (_, i) {
            final t = rows[i];
            return ListTile(
              leading: const Icon(Icons.task_alt),
              title: Text(t.name),
              subtitle: Text(t.description),
            );
          },
        );
      },
    );
  }
}
