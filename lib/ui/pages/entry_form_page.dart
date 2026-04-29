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

  bool get _isEditing => widget.entry != null;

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
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  int _toMinutes(TimeOfDay t) => t.hour * 60 + t.minute;

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _start : _end,
    );
    if (picked != null) {
      setState(() => isStart ? _start = picked : _end = picked);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_toMinutes(_end) <= _toMinutes(_start)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('End time must be after start time.')),
      );
      return;
    }

    final navigator = Navigator.of(context);
    await context.read<TimesheetRepository>().save(
          id: widget.entry?.id,
          personId: _personId!,
          taskId: _taskId!,
          date: _date,
          startMinutes: _toMinutes(_start),
          endMinutes: _toMinutes(_end),
          notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
          remoteId: widget.entry?.remoteId,
        );
    navigator.pop();
  }

  Future<void> _delete() async {
    if (widget.entry == null) return;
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
    final navigator = Navigator.of(context);
    await context.read<TimesheetRepository>().delete(widget.entry!.id);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<TimesheetRepository>();
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit entry' : 'New entry'),
        actions: [
          if (_isEditing)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: FutureBuilder<({List<Person> people, List<Task> tasks})>(
        future: (() async =>
            (people: await repo.people(), tasks: await repo.tasks()))(),
        builder: (_, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final people = snap.data!.people;
          final tasks = snap.data!.tasks;
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                DropdownButtonFormField<int>(
                  initialValue: _personId,
                  decoration: const InputDecoration(
                    labelText: 'Person',
                    border: OutlineInputBorder(),
                  ),
                  items: people
                      .map((p) =>
                          DropdownMenuItem(value: p.id, child: Text(p.fullName)))
                      .toList(),
                  validator: (v) => v == null ? 'Required' : null,
                  onChanged: (v) => setState(() => _personId = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _taskId,
                  decoration: const InputDecoration(
                    labelText: 'Task',
                    border: OutlineInputBorder(),
                  ),
                  items: tasks
                      .map((t) =>
                          DropdownMenuItem(value: t.id, child: Text(t.name)))
                      .toList(),
                  validator: (v) => v == null ? 'Required' : null,
                  onChanged: (v) => setState(() => _taskId = v),
                ),
                const SizedBox(height: 12),
                _PickerTile(
                  label: 'Date',
                  value: DateFormat.yMMMd().format(_date),
                  icon: Icons.calendar_today,
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) setState(() => _date = picked);
                  },
                ),
                Row(
                  children: [
                    Expanded(
                      child: _PickerTile(
                        label: 'Start',
                        value: _start.format(context),
                        icon: Icons.play_arrow,
                        onTap: () => _pickTime(isStart: true),
                      ),
                    ),
                    Expanded(
                      child: _PickerTile(
                        label: 'End',
                        value: _end.format(context),
                        icon: Icons.stop,
                        onTap: () => _pickTime(isStart: false),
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
                  label: Text(_isEditing ? 'Update entry' : 'Save entry'),
                  onPressed: _save,
                ),
              ],
            ),
          );
        },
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
