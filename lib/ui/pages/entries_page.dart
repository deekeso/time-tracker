import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../blocs/entries_bloc.dart';
import '../../data/database.dart';
import '../../data/repository.dart';
import '../widgets/entry_tile.dart';
import 'entry_form_page.dart';

class EntriesPage extends StatelessWidget {
  const EntriesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const _FilterBar(),
        const Divider(height: 0),
        Expanded(
          child: BlocBuilder<EntriesBloc, EntriesState>(
            builder: (context, state) {
              if (state.loading) {
                return const Center(child: CircularProgressIndicator());
              }
              if (state.items.isEmpty) {
                return const Center(child: Text('No time entries yet.'));
              }
              return FutureBuilder<_LookupMaps>(
                future: _LookupMaps.load(context.read<TimesheetRepository>()),
                builder: (_, snap) {
                  if (!snap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return ListView.separated(
                    itemCount: state.items.length,
                    separatorBuilder: (_, _) => const Divider(height: 0),
                    itemBuilder: (_, i) {
                      final entry = state.items[i];
                      return EntryTile(
                        entry: entry,
                        personName: snap.data!.people[entry.personId] ?? '—',
                        taskName: snap.data!.tasks[entry.taskId] ?? '—',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => EntryFormPage(entry: entry),
                          ),
                        ),
                      );
                    },
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar();

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<EntriesBloc>();
    return BlocBuilder<EntriesBloc, EntriesState>(
      buildWhen: (a, b) => a.date != b.date || a.personId != b.personId,
      builder: (context, state) {
        return Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_today, size: 18),
                  label: Text(state.date == null
                      ? 'Any date'
                      : DateFormat.yMMMd().format(state.date!)),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: state.date ?? DateTime.now(),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) {
                      bloc.add(EntriesFilterChanged(
                        date: picked,
                        personId: state.personId,
                      ));
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: _PersonFilter(state: state)),
              IconButton(
                tooltip: 'Clear filters',
                icon: const Icon(Icons.clear),
                onPressed: () =>
                    bloc.add(const EntriesFilterChanged(clear: true)),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PersonFilter extends StatelessWidget {
  const _PersonFilter({required this.state});
  final EntriesState state;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Person>>(
      future: context.read<TimesheetRepository>().people(),
      builder: (_, snap) {
        return DropdownButtonFormField<int?>(
          isExpanded: true,
          initialValue: state.personId,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            isDense: true,
            labelText: 'Person',
          ),
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('Anyone')),
            for (final p in snap.data ?? const <Person>[])
              DropdownMenuItem<int?>(value: p.id, child: Text(p.fullName)),
          ],
          onChanged: (v) => context.read<EntriesBloc>().add(
                EntriesFilterChanged(date: state.date, personId: v),
              ),
        );
      },
    );
  }
}

class _LookupMaps {
  _LookupMaps(this.people, this.tasks);
  final Map<int, String> people;
  final Map<int, String> tasks;

  static Future<_LookupMaps> load(TimesheetRepository repo) async {
    final p = await repo.people();
    final t = await repo.tasks();
    return _LookupMaps(
      {for (final x in p) x.id: x.fullName},
      {for (final x in t) x.id: x.name},
    );
  }
}
