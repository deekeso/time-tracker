import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../blocs/sync_cubit.dart';
import 'pages/entries_page.dart';
import 'pages/people_page.dart';
import 'pages/tasks_page.dart';
import 'pages/entry_form_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;

  static const _pages = <Widget>[EntriesPage(), PeoplePage(), TasksPage()];
  static const _titles = ['Time Entries', 'People', 'Tasks'];

  @override
  Widget build(BuildContext context) {
    return BlocListener<SyncCubit, SyncState>(
      listenWhen: (a, b) => a.busy && !b.busy,
      listener: (context, s) {
        final messenger = ScaffoldMessenger.of(context);
        if (s.error != null) {
          messenger.showSnackBar(SnackBar(content: Text('Sync failed: ${s.error}')));
        } else {
          final n = s.lastPushed ?? 0;
          messenger.showSnackBar(
            SnackBar(
              content: Text(n == 0 ? 'Nothing to sync.' : 'Synced $n entr${n == 1 ? 'y' : 'ies'} to Postgres.'),
            ),
          );
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_titles[_index]),
          actions: [
            if (_index == 0)
              BlocBuilder<SyncCubit, SyncState>(
                buildWhen: (a, b) => a.busy != b.busy,
                builder: (context, s) {
                  if (s.busy) {
                    return const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    );
                  }
                  return IconButton(
                    tooltip: 'Sync to Postgres',
                    icon: const Icon(Icons.cloud_upload_outlined),
                    onPressed: () => context.read<SyncCubit>().pushToPostgres(),
                  );
                },
              ),
          ],
        ),
        body: IndexedStack(index: _index, children: _pages),
        floatingActionButton: _index == 0
          ? FloatingActionButton.extended(
              icon: const Icon(Icons.add),
              label: const Text('New entry'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const EntryFormPage()),
              ),
            )
          : null,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.timer_outlined), label: 'Entries'),
            NavigationDestination(icon: Icon(Icons.people_outline), label: 'People'),
            NavigationDestination(icon: Icon(Icons.checklist), label: 'Tasks'),
          ],
        ),
      ),
    );
  }
}
