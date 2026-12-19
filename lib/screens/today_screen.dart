import 'dart:async';

import 'package:flutter/material.dart';

import '../models.dart';
import '../store.dart';
import '../widgets/day_schedule.dart';
import '../widgets/live_clock.dart';
import 'task_editor.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Refresh every 30 s so "Missed" labels and the date roll over at midnight.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final now = DateTime.now();
    final today = dayOnly(now);
    final tomorrow = DateTime(today.year, today.month, today.day + 1);

    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final todays = store.tasksOn(today);
            final doneCount = todays.where((t) => t.isDoneOn(today)).length;
            final missed = store.missed(now);
            final tomorrows = store.tasksOn(tomorrow);

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                const LiveClockCard(),
                const SizedBox(height: 22),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text("Today's Schedule",
                          style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                    ),
                    if (todays.isNotEmpty)
                      Text('$doneCount of ${todays.length} done',
                          style: text.labelLarge?.copyWith(color: scheme.primary)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(formatLongDate(today),
                    style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                if (todays.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: doneCount / todays.length,
                      minHeight: 8,
                      backgroundColor: scheme.surfaceContainerHighest,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                DaySchedule(day: today),
                if (missed.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Icon(Icons.error_outline, color: scheme.error, size: 20),
                      const SizedBox(width: 6),
                      Text('Missed work (${missed.length})',
                          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: scheme.error)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text('Tick it when finished, or swipe left to delete.',
                      style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  for (final o in missed) TaskTile(task: o.task, day: o.day, showDate: true),
                ],
                if (tomorrows.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  Text('Tomorrow · ${formatShortDate(tomorrow)}',
                      style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  for (final t in tomorrows) TaskTile(task: t, day: tomorrow),
                ],
              ],
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_today',
        onPressed: () => openTaskEditor(context, day: DateTime.now()),
        icon: const Icon(Icons.add_alarm),
        label: const Text('Add work'),
      ),
    );
  }
}
