import 'package:flutter/material.dart';

import '../models.dart';
import '../store.dart';
import '../widgets/day_schedule.dart';
import 'task_editor.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _month; // first day of the shown month
  late DateTime _selected;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month, 1);
    _selected = dayOnly(now);
  }

  void _shiftMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta, 1));
  }

  void _goToday() {
    final now = DateTime.now();
    setState(() {
      _month = DateTime(now.year, now.month, 1);
      _selected = dayOnly(now);
    });
  }

  void _select(DateTime d) {
    setState(() {
      _selected = d;
      if (d.month != _month.month || d.year != _month.year) {
        _month = DateTime(d.year, d.month, 1);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendar', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          TextButton.icon(
            onPressed: _goToday,
            icon: const Icon(Icons.today, size: 18),
            label: const Text('Today'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final count = store.countOn(_selected);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: scheme.outlineVariant.withAlpha(140)),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Previous month',
                          onPressed: () => _shiftMonth(-1),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Expanded(
                          child: Text(
                            '${kMonthNames[_month.month - 1]} ${_month.year}',
                            textAlign: TextAlign.center,
                            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Next month',
                          onPressed: () => _shiftMonth(1),
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        for (final w in const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'])
                          Expanded(
                            child: Text(
                              w,
                              textAlign: TextAlign.center,
                              style: text.labelSmall?.copyWith(
                                color: w == 'Sun' ? scheme.error : scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    GestureDetector(
                      onHorizontalDragEnd: (d) {
                        final v = d.primaryVelocity ?? 0;
                        if (v < -200) _shiftMonth(1);
                        if (v > 200) _shiftMonth(-1);
                      },
                      child: _MonthGrid(month: _month, selected: _selected, onSelect: _select),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Text(
                      sameDay(_selected, DateTime.now()) ? "Today's Schedule" : 'Schedule',
                      style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(count == 1 ? '1 item' : '$count items',
                      style: text.labelLarge?.copyWith(color: scheme.primary)),
                ],
              ),
              const SizedBox(height: 2),
              Text(formatLongDate(_selected),
                  style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 8),
              DaySchedule(day: _selected),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_calendar',
        onPressed: () => openTaskEditor(context, day: _selected),
        icon: const Icon(Icons.add),
        label: Text('Add on ${formatShortDate(_selected)}'),
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  final DateTime month;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;
  const _MonthGrid({required this.month, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final leading = month.weekday % 7; // Sunday = 0
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final rows = ((leading + daysInMonth) / 7).ceil();
    final today = dayOnly(DateTime.now());

    return Column(
      children: [
        for (var r = 0; r < rows; r++)
          Row(
            children: [
              for (var c = 0; c < 7; c++)
                Expanded(
                  child: _DayCell(
                    day: DateTime(month.year, month.month, 1 - leading + r * 7 + c),
                    inMonth: DateTime(month.year, month.month, 1 - leading + r * 7 + c).month == month.month,
                    isToday: sameDay(DateTime(month.year, month.month, 1 - leading + r * 7 + c), today),
                    isSelected: sameDay(DateTime(month.year, month.month, 1 - leading + r * 7 + c), selected),
                    onTap: onSelect,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  final DateTime day;
  final bool inMonth;
  final bool isToday;
  final bool isSelected;
  final ValueChanged<DateTime> onTap;
  const _DayCell({
    required this.day,
    required this.inMonth,
    required this.isToday,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tasks = store.tasksOn(day);
    final allDone = tasks.isNotEmpty && tasks.every((t) => t.isDoneOn(day));
    final dots = tasks.length > 3 ? 3 : tasks.length;

    Color fg;
    if (isSelected) {
      fg = scheme.onPrimary;
    } else if (!inMonth) {
      fg = scheme.onSurfaceVariant.withAlpha(90);
    } else if (day.weekday == DateTime.sunday) {
      fg = scheme.error;
    } else {
      fg = scheme.onSurface;
    }
    final dotColor = isSelected ? scheme.onPrimary : (allDone ? scheme.outline : scheme.primary);

    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: isSelected ? scheme.primary : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: isToday && !isSelected ? BorderSide(color: scheme.primary, width: 1.6) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onTap(dayOnly(day)),
          child: SizedBox(
            height: 46,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${day.day}',
                  style: TextStyle(
                    color: fg,
                    fontWeight: isToday || isSelected ? FontWeight.w800 : FontWeight.w500,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 3),
                SizedBox(
                  height: 5,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < dots; i++)
                        Container(
                          width: 5,
                          height: 5,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
