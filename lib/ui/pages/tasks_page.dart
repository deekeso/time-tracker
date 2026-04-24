import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/database.dart';
import '../../data/repository.dart';

class TasksPage extends StatelessWidget {
  const TasksPage({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Task>>(
      future: context.read<TimesheetRepository>().tasks(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListView.separated(
          itemCount: snap.data!.length,
          separatorBuilder: (_, _) => const Divider(height: 0),
          itemBuilder: (_, i) {
            final t = snap.data![i];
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
