import 'package:flutter/material.dart';

import '../models.dart';
import '../screens/task_editor.dart';
import '../store.dart';

/// The separate schedule of one day: that day's work in time order.
class DaySchedule extends StatelessWidget {
  final DateTime day;
  const DaySchedule({super.key, required this.day});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final list = store.tasksOn(day);
        if (list.isEmpty) return EmptyDay(day: day);
        return Column(
          children: [for (final t in list) TaskTile(task: t, day: day)],
        );
      },
    );
  }
}

class EmptyDay extends StatelessWidget {
  final DateTime day;
  const EmptyDay({super.key, required this.day});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isToday = sameDay(day, DateTime.now());
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(Icons.event_available_outlined, size: 40, color: scheme.primary),
          const SizedBox(height: 10),
          Text(
            isToday ? 'Nothing scheduled for today' : 'No work scheduled for this day',
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            'Add work with a time and the app will ring an alarm.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          FilledButton.tonalIcon(
            onPressed: () => openTaskEditor(context, day: day),
            icon: const Icon(Icons.add),
            label: const Text('Add work'),
          ),
        ],
      ),
    );
  }
}

class TaskTile extends StatelessWidget {
  final Task task;
  final DateTime day;
  final bool showDate;
  const TaskTile({super.key, required this.task, required this.day, this.showDate = false});

  Future<bool> _confirmDelete(BuildContext context) async {
    final repeating = task.repeat != 'none';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this work?'),
        content: Text(repeating
            ? '"${task.title}" repeats ${repeatLabel(task.repeat).toLowerCase()}. Deleting removes it from every day.'
            : '"${task.title}" and its alarm will be removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final done = task.isDoneOn(day);
    final when = task.timeOn(day);
    final overdue = !done && when.isBefore(DateTime.now());
    final timeText = formatMinutes(task.minutes, h24: store.use24h).split(' ');
    final accent = done ? scheme.outline : (overdue ? scheme.error : scheme.primary);

    return Dismissible(
      key: ValueKey('task_${task.id}_${dateKey(day)}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _confirmDelete(context),
      onDismissed: (_) => store.deleteTask(task.id),
      background: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.only(right: 22),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(color: scheme.errorContainer, borderRadius: BorderRadius.circular(18)),
        child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
      ),
      child: Card(
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 5),
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.outlineVariant.withAlpha(140)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openTaskEditor(context, task: task),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 62,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(timeText.first,
                          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: accent)),
                      if (timeText.length > 1)
                        Text(timeText[1], style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
                      if (showDate)
                        Text(formatShortDate(day),
                            style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                Container(
                  width: 4,
                  height: 44,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(4)),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          decoration: done ? TextDecoration.lineThrough : null,
                          color: done ? scheme.onSurfaceVariant : null,
                        ),
                      ),
                      if (task.note.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            task.note.trim(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        children: [
                          _Meta(
                            icon: task.alarmOn ? Icons.alarm : Icons.alarm_off,
                            label: task.alarmOn ? toneLabel(task.tone) : 'No alarm',
                          ),
                          if (task.repeat != 'none')
                            _Meta(icon: Icons.repeat, label: repeatLabel(task.repeat)),
                          if (overdue)
                            _Meta(icon: Icons.error_outline, label: 'Missed', color: scheme.error),
                          if (done) _Meta(icon: Icons.check_circle_outline, label: 'Done', color: scheme.primary),
                        ],
                      ),
                    ],
                  ),
                ),
                Checkbox(
                  value: done,
                  shape: const CircleBorder(),
                  onChanged: (v) => store.setDone(task, day, v ?? false),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  const _Meta({required this.icon, required this.label, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: c),
        const SizedBox(width: 3),
        Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: c)),
      ],
    );
  }
}
