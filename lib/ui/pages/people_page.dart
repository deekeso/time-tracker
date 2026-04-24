import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/database.dart';
import '../../data/repository.dart';

class PeoplePage extends StatelessWidget {
  const PeoplePage({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Person>>(
      future: context.read<TimesheetRepository>().people(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListView.separated(
          itemCount: snap.data!.length,
          separatorBuilder: (_, _) => const Divider(height: 0),
          itemBuilder: (_, i) => ListTile(
            leading: CircleAvatar(child: Text(snap.data![i].fullName[0])),
            title: Text(snap.data![i].fullName),
          ),
        );
      },
    );
  }
}
