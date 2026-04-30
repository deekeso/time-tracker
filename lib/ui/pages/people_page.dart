import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../data/repository.dart';

class PeoplePage extends StatefulWidget {
  const PeoplePage({super.key});

  @override
  State<PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends State<PeoplePage> {
  Future<List<Person>>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= context.read<TimesheetRepository>().people();
  }

  @override
  Widget build(BuildContext context) {
    final f = _future;
    if (f == null) return const Center(child: CircularProgressIndicator());
    return FutureBuilder<List<Person>>(
      future: f,
      builder: (_, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) return Center(child: Text('${snap.error}'));
        final rows = snap.data;
        if (rows == null || rows.isEmpty) {
          return const Center(child: Text('No people.'));
        }
        return ListView.separated(
          itemCount: rows.length,
          separatorBuilder: (_, _) => const Divider(height: 0),
          itemBuilder: (_, i) {
            final p = rows[i];
            final letter = p.fullName.isEmpty ? '?' : p.fullName[0];
            return ListTile(
              leading: CircleAvatar(child: Text(letter)),
              title: Text(p.fullName.isEmpty ? '—' : p.fullName),
            );
          },
        );
      },
    );
  }
}
