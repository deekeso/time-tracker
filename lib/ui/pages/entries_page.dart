import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../blocs/entries_bloc.dart';
import '../widgets/entry_tile.dart';
import 'entry_form_page.dart';

class EntriesPage extends StatelessWidget {
  const EntriesPage({super.key});

  static String _person(EntriesState s, int id) {
    for (final p in s.people) {
      if (p.id == id) return p.fullName;
    }
    return '—';
  }

  static String _task(EntriesState s, int id) {
    for (final t in s.tasks) {
      if (t.id == id) return t.name;
    }
    return '—';
  }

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
              final err = state.error;
              if (err != null) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(err, textAlign: TextAlign.center),
                  ),
                );
              }
              if (state.items.isEmpty) {
                return const Center(child: Text('No data entries.'));
              }
              return ListView.separated(
                itemCount: state.items.length,
                separatorBuilder: (_, _) => const Divider(height: 0),
                itemBuilder: (_, i) {
                  final e = state.items[i];
                  return EntryTile(
                    entry: e,
                    personName: _person(state, e.personId),
                    taskName: _task(state, e.taskId),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => EntryFormPage(entry: e)),
                    ),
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
      buildWhen: (a, b) =>
          a.date != b.date ||
          a.personId != b.personId ||
          a.people.length != b.people.length,
      builder: (context, state) {
        return Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_today, size: 18),
                  label: Text(switch (state.date) {
                    null => 'Any date',
                    final d => DateFormat.yMMMd().format(d),
                  }),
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
                onPressed: () => bloc.add(const EntriesFilterChanged(clear: true)),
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
    if (state.people.isEmpty) {
      return const InputDecorator(
        decoration: InputDecoration(
          border: OutlineInputBorder(),
          isDense: true,
          labelText: 'Person',
        ),
        child: Text('No people loaded'),
      );
    }
    return DropdownButtonFormField<int?>(
      isExpanded: true,
      value: state.personIdForDropdown, // ignore: deprecated_member_use
      decoration: const InputDecoration(
        border: OutlineInputBorder(),
        isDense: true,
        labelText: 'Person',
      ),
      items: [
        const DropdownMenuItem<int?>(value: null, child: Text('Anyone')),
        for (final p in state.people)
          DropdownMenuItem<int?>(value: p.id, child: Text(p.fullName)),
      ],
      onChanged: (v) => context.read<EntriesBloc>().add(
            EntriesFilterChanged(date: state.date, personId: v),
          ),
    );
  }
}
