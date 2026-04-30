import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../data/repository.dart';

class EntryFormPage extends StatefulWidget {
  const EntryFormPage({super.key, this.entry});

  final TimeEntry? entry;

  @override
  State<EntryFormPage> createState() => _EntryFormPageState();
}

class _EntryFormPageState extends State<EntryFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _notesCtrl = TextEditingController();

  int? _personId;
  int? _taskId;
  late DateTime _date;
  late TimeOfDay _start;
  late TimeOfDay _end;

  ({List<Person> people, List<Task> tasks})? _catalog;
  Object? _loadError;

  bool get _editing => widget.entry != null;

  static int? _align(int? id, Iterable<int> ids) {
    if (id == null) return null;
    return ids.contains(id) ? id : null;
  }

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    _personId = e?.personId;
    _taskId = e?.taskId;
    _date = e?.date ?? DateTime.now();
    _start = e == null
        ? const TimeOfDay(hour: 9, minute: 0)
        : TimeOfDay(hour: e.startMinutes ~/ 60, minute: e.startMinutes % 60);
    _end = e == null
        ? const TimeOfDay(hour: 17, minute: 0)
        : TimeOfDay(hour: e.endMinutes ~/ 60, minute: e.endMinutes % 60);
    _notesCtrl.text = e?.notes ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    final repo = context.read<TimesheetRepository>();
    try {
      final people = await repo.people();
      final tasks = await repo.tasks();
      if (!mounted) return;
      setState(() {
        _catalog = (people: people, tasks: tasks);
        _personId = _align(_personId, people.map((p) => p.id));
        _taskId = _align(_taskId, tasks.map((t) => t.id));
      });
    } catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  int _toMin(TimeOfDay t) => t.hour * 60 + t.minute;

  Future<void> _pickTime({required bool start}) async {
    final t = await showTimePicker(
      context: context,
      initialTime: start ? _start : _end,
    );
    if (t != null) setState(() => start ? _start = t : _end = t);
  }

  Future<void> _save() async {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;
    if (_toMin(_end) <= _toMin(_start)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('End time must be after start time.')),
      );
      return;
    }
    final pid = _personId;
    final tid = _taskId;
    if (pid == null || tid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a person and a task.')),
      );
      return;
    }
    final nav = Navigator.of(context);
    try {
      await context.read<TimesheetRepository>().save(
            id: widget.entry?.id,
            personId: pid,
            taskId: tid,
            date: _date,
            startMinutes: _toMin(_start),
            endMinutes: _toMin(_end),
            notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
            remoteId: widget.entry?.remoteId,
          );
      if (mounted) nav.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Save failed: $e')),
        );
      }
    }
  }

  Future<void> _delete() async {
    final id = widget.entry?.id;
    if (id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete entry?'),
        content: const Text('This action cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final nav = Navigator.of(context);
    try {
      await context.read<TimesheetRepository>().delete(id);
      if (mounted) nav.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final err = _loadError;
    if (err != null) {
      return Scaffold(
        appBar: AppBar(title: Text(_editing ? 'Edit entry' : 'New entry')),
        body: Center(child: Text('$err')),
      );
    }
    final cat = _catalog;
    if (cat == null) {
      return Scaffold(
        appBar: AppBar(title: Text(_editing ? 'Edit entry' : 'New entry')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final people = cat.people;
    final tasks = cat.tasks;

    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Edit entry' : 'New entry'),
        actions: [
          if (_editing)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (people.isEmpty)
              const InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Person',
                  border: OutlineInputBorder(),
                ),
                child: Text('No people in database.'),
              )
            else
              DropdownButtonFormField<int>(
                value: _personId, // ignore: deprecated_member_use
                hint: const Text('Select person'),
                decoration: const InputDecoration(
                  labelText: 'Person',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final p in people)
                    DropdownMenuItem(value: p.id, child: Text(p.fullName)),
                ],
                validator: (v) => v == null ? 'Required' : null,
                onChanged: (v) => setState(() => _personId = v),
              ),
            const SizedBox(height: 12),
            if (tasks.isEmpty)
              const InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Task',
                  border: OutlineInputBorder(),
                ),
                child: Text('No tasks in database.'),
              )
            else
              DropdownButtonFormField<int>(
                value: _taskId, // ignore: deprecated_member_use
                hint: const Text('Select task'),
                decoration: const InputDecoration(
                  labelText: 'Task',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final t in tasks)
                    DropdownMenuItem(value: t.id, child: Text(t.name)),
                ],
                validator: (v) => v == null ? 'Required' : null,
                onChanged: (v) => setState(() => _taskId = v),
              ),
            const SizedBox(height: 12),
            _PickerTile(
              label: 'Date',
              value: DateFormat.yMMMd().format(_date),
              icon: Icons.calendar_today,
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (d != null) setState(() => _date = d);
              },
            ),
            Row(
              children: [
                Expanded(
                  child: _PickerTile(
                    label: 'Start',
                    value: _start.format(context),
                    icon: Icons.play_arrow,
                    onTap: () => _pickTime(start: true),
                  ),
                ),
                Expanded(
                  child: _PickerTile(
                    label: 'End',
                    value: _end.format(context),
                    icon: Icons.stop,
                    onTap: () => _pickTime(start: false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              icon: const Icon(Icons.save),
              label: Text(_editing ? 'Update entry' : 'Save entry'),
              onPressed: (people.isEmpty || tasks.isEmpty) ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            prefixIcon: Icon(icon),
          ),
          child: Text(value),
        ),
      ),
    );
  }
}
