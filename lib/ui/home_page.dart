import 'package:flutter/material.dart';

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
    return Scaffold(
      appBar: AppBar(title: Text(_titles[_index])),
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
    );
  }
}
