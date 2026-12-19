import 'package:flutter/material.dart';

import '../models.dart';
import '../store.dart';
import '../widgets/tone_picker.dart';

Future<void> openTaskEditor(BuildContext context, {Task? task, DateTime? day}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => TaskEditor(task: task, day: day)),
  );
}

class TaskEditor extends StatefulWidget {
  final Task? task;
  final DateTime? day;
  const TaskEditor({super.key, this.task, this.day});

  @override
  State<TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends State<TaskEditor> {
  late final TextEditingController _title;
  late final TextEditingController _note;
  late DateTime _date;
  late int _minutes;
  late String _repeat;
  late String _tone;
  late bool _alarm;

  bool get _isNew => widget.task == null;

  @override
  void initState() {
    super.initState();
    final t = widget.task;
    final now = DateTime.now();
    if (t != null) {
      _title = TextEditingController(text: t.title);
      _note = TextEditingController(text: t.note);
      _date = t.date;
      _minutes = t.minutes;
      _repeat = t.repeat;
      _tone = t.tone;
      _alarm = t.alarmOn;
    } else {
      _title = TextEditingController();
      _note = TextEditingController();
      _date = dayOnly(widget.day ?? now);
      if (sameDay(_date, now)) {
        var m = now.hour * 60 + now.minute + 15;
        m = ((m + 4) ~/ 5) * 5;
        if (m > 23 * 60 + 55) m = 23 * 60 + 55;
        _minutes = m;
      } else {
        _minutes = 9 * 60;
      }
      _repeat = 'none';
      _tone = store.defaultTone;
      _alarm = true;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _date = dayOnly(d));
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _minutes ~/ 60, minute: _minutes % 60),
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: store.use24h),
        child: child!,
      ),
    );
    if (t != null) setState(() => _minutes = t.hour * 60 + t.minute);
  }

  Future<void> _pickTone() async {
    final t = await pickTone(context, _tone);
    if (t != null) setState(() => _tone = t);
  }

  Task _buildTask() {
    final old = widget.task;
    return Task(
      id: old?.id ?? store.newId(),
      title: _title.text.trim(),
      note: _note.text.trim(),
      date: _date,
      minutes: _minutes,
      repeat: _repeat,
      tone: _tone,
      alarmOn: _alarm,
      doneDates: old?.doneDates,
      created: old?.created,
    );
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please write what the work is.')),
      );
      return;
    }
    final task = _buildTask();
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    if (_isNew) {
      await store.addTask(task);
    } else {
      await store.updateTask(task);
    }
    final next = task.nextAlarm(DateTime.now());
    messenger.showSnackBar(SnackBar(
      content: Text(!task.alarmOn
          ? 'Saved without an alarm'
          : next == null
              ? 'Saved. That time has already passed, so no alarm will ring.'
              : 'Saved. Alarm set for ${formatDateTime(next, h24: store.use24h)}'),
    ));
    nav.pop();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this work?'),
        content: const Text('The work and its alarm will be removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true && mounted) {
      final nav = Navigator.of(context);
      await store.deleteTask(widget.task!.id);
      nav.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final preview = _buildPreviewText();

    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Add work' : 'Edit work'),
        actions: [
          if (!_isNew)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          TextField(
            controller: _title,
            autofocus: _isNew,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'What work?',
              hintText: 'e.g. Call the client about the quotation',
              prefixIcon: Icon(Icons.edit_note),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _note,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Notes (optional)',
              alignLabelWithHint: true,
              prefixIcon: Icon(Icons.notes),
            ),
          ),
          const SizedBox(height: 22),
          Text('When', style: text.titleSmall?.copyWith(color: scheme.primary)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _PickBox(
                  icon: Icons.event,
                  label: 'Date',
                  value: formatShortDate(_date),
                  onTap: _pickDate,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _PickBox(
                  icon: Icons.schedule,
                  label: 'Time',
                  value: formatMinutes(_minutes, h24: store.use24h),
                  onTap: _pickTime,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text('Repeat', style: text.titleSmall?.copyWith(color: scheme.primary)),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'none', label: Text('Once')),
                ButtonSegment(value: 'daily', label: Text('Daily')),
                ButtonSegment(value: 'weekly', label: Text('Weekly')),
              ],
              selected: {_repeat},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _repeat = s.first),
            ),
          ),
          if (_repeat == 'weekly')
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text('Every ${kWeekdayNames[_date.weekday - 1]}',
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
            ),
          const SizedBox(height: 18),
          Text('Alarm', style: text.titleSmall?.copyWith(color: scheme.primary)),
          const SizedBox(height: 4),
          Card(
            elevation: 0,
            color: scheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: scheme.outlineVariant),
            ),
            child: Column(
              children: [
                SwitchListTile(
                  value: _alarm,
                  onChanged: (v) => setState(() => _alarm = v),
                  secondary: Icon(_alarm ? Icons.alarm_on : Icons.alarm_off),
                  title: const Text('Ring an alarm'),
                  subtitle: const Text('Pop-up reminder with sound'),
                ),
                const Divider(height: 1),
                ListTile(
                  enabled: _alarm,
                  leading: const Icon(Icons.music_note_outlined),
                  title: const Text('Ringtone'),
                  subtitle: Text(toneLabel(_tone)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _pickTone,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: scheme.primaryContainer.withAlpha(120),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: scheme.onPrimaryContainer),
                const SizedBox(width: 10),
                Expanded(child: Text(preview, style: text.bodyMedium)),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _save,
            icon: const Icon(Icons.check),
            label: Text(_isNew ? 'Save work' : 'Save changes'),
          ),
        ),
      ),
    );
  }

  String _buildPreviewText() {
    if (!_alarm) return 'No alarm. The work will still show in the day\'s schedule.';
    final t = Task(
      id: 0,
      title: '',
      date: _date,
      minutes: _minutes,
      repeat: _repeat,
      doneDates: widget.task?.doneDates,
    );
    final next = t.nextAlarm(DateTime.now());
    if (next == null) return 'This time has already passed. Pick a later time to get an alarm.';
    return 'Alarm will ring on ${formatDateTime(next, h24: store.use24h)}';
  }
}

class _PickBox extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  const _PickBox({required this.icon, required this.label, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, color: scheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: Theme.of(context).textTheme.labelSmall),
                    Text(value,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
