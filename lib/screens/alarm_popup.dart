import 'dart:async';

import 'package:flutter/material.dart';

import '../models.dart';
import '../native.dart';
import '../store.dart';

/// Full-screen pop-up shown when an alarm rings.
class AlarmPopup extends StatefulWidget {
  final Map<String, dynamic> alarm;
  const AlarmPopup({super.key, required this.alarm});

  @override
  State<AlarmPopup> createState() => _AlarmPopupState();
}

class _AlarmPopupState extends State<AlarmPopup> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  Timer? _clock;
  DateTime _now = DateTime.now();

  int get _id => (widget.alarm['id'] as num?)?.toInt() ?? 0;
  int get _taskId => (widget.alarm['taskId'] as num?)?.toInt() ?? -1;
  String get _title => (widget.alarm['title'] ?? 'Reminder').toString();
  String get _body => (widget.alarm['body'] ?? '').toString();
  String get _day => (widget.alarm['day'] ?? dateKey(DateTime.now())).toString();
  bool get _hasTask => store.taskById(_taskId) != null;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _pulse.dispose();
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _stop() async {
    await Native.stopAlarm(_id);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _snooze() async {
    final minutes = store.snoozeMinutes;
    final messenger = ScaffoldMessenger.of(context);
    await Native.snoozeAlarm(widget.alarm, minutes);
    if (mounted) Navigator.of(context).pop();
    messenger.showSnackBar(SnackBar(content: Text('Snoozed. It will ring again in $minutes minutes.')));
  }

  Future<void> _done() async {
    final messenger = ScaffoldMessenger.of(context);
    await Native.stopAlarm(_id);
    await store.markDoneById(_taskId, _day);
    if (mounted) Navigator.of(context).pop();
    messenger.showSnackBar(SnackBar(content: Text('"$_title" marked as done')));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final timeText = formatMinutes(_now.hour * 60 + _now.minute, h24: store.use24h);
    const white = Colors.white;

    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [scheme.primary, Color.lerp(scheme.primary, const Color(0xFF1E1B4B), 0.6)!],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
            child: Column(
              children: [
                Text(formatLongDate(_now),
                    style: TextStyle(color: white.withAlpha(220), fontSize: 16, fontWeight: FontWeight.w500)),
                const SizedBox(height: 6),
                Text(timeText,
                    style: const TextStyle(color: white, fontSize: 52, fontWeight: FontWeight.w700)),
                const Spacer(),
                ScaleTransition(
                  scale: Tween<double>(begin: 0.9, end: 1.08)
                      .animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut)),
                  child: Container(
                    width: 128,
                    height: 128,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: white.withAlpha(40),
                      border: Border.all(color: white.withAlpha(120), width: 2),
                    ),
                    child: const Icon(Icons.alarm, color: white, size: 64),
                  ),
                ),
                const SizedBox(height: 28),
                Text('REMINDER',
                    style: TextStyle(
                        color: white.withAlpha(200), letterSpacing: 3, fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Text(
                  _title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: white, fontSize: 28, fontWeight: FontWeight.w700, height: 1.2),
                ),
                if (_body.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    _body,
                    textAlign: TextAlign.center,
                    maxLines: 5,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: white.withAlpha(225), fontSize: 16, height: 1.4),
                  ),
                ],
                const Spacer(),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: white,
                          side: BorderSide(color: white.withAlpha(160)),
                          minimumSize: const Size.fromHeight(56),
                        ),
                        onPressed: _snooze,
                        icon: const Icon(Icons.snooze),
                        label: Text('Snooze ${store.snoozeMinutes} min'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: white,
                          foregroundColor: scheme.primary,
                          minimumSize: const Size.fromHeight(56),
                        ),
                        onPressed: _stop,
                        icon: const Icon(Icons.alarm_off),
                        label: const Text('Stop'),
                      ),
                    ),
                  ],
                ),
                if (_hasTask) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: white,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: _done,
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('Stop and mark work as done'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
