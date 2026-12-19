import 'dart:convert';

import 'package:flutter/material.dart';

import 'models.dart';
import 'native.dart';

/// Single app-wide store. Everything is saved on the phone.
final AppStore store = AppStore();

class AppStore extends ChangeNotifier {
  List<Task> tasks = [];
  List<Note> notes = [];
  int _nextId = 1;

  String themeMode = 'system'; // system | light | dark
  String defaultTone = 'chime';
  int snoozeMinutes = 5;
  bool use24h = false;
  bool loaded = false;

  ThemeMode get flutterThemeMode {
    switch (themeMode) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> load() async {
    final raw = await Native.loadData();
    if (raw != null && raw.isNotEmpty) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        tasks = ((j['tasks'] ?? <dynamic>[]) as List)
            .map((e) => Task.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        notes = ((j['notes'] ?? <dynamic>[]) as List)
            .map((e) => Note.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _nextId = ((j['nextId'] ?? 1) as num).toInt();
        final s = Map<String, dynamic>.from((j['settings'] ?? <String, dynamic>{}) as Map);
        themeMode = (s['themeMode'] ?? 'system') as String;
        defaultTone = (s['defaultTone'] ?? 'chime') as String;
        snoozeMinutes = ((s['snoozeMinutes'] ?? 5) as num).toInt();
        use24h = (s['use24h'] ?? false) as bool;
      } catch (e) {
        debugPrint('Could not read saved data: $e');
      }
    }
    for (final t in tasks) {
      if (t.id >= _nextId) _nextId = t.id + 1;
    }
    for (final n in notes) {
      if (n.id >= _nextId) _nextId = n.id + 1;
    }
    loaded = true;
    notifyListeners();
    await syncAlarms();
  }

  Map<String, dynamic> _toJson() => {
        'version': 1,
        'nextId': _nextId,
        'tasks': tasks.map((t) => t.toJson()).toList(),
        'notes': notes.map((n) => n.toJson()).toList(),
        'settings': {
          'themeMode': themeMode,
          'defaultTone': defaultTone,
          'snoozeMinutes': snoozeMinutes,
          'use24h': use24h,
        },
      };

  Future<void> _commit({bool alarms = true}) async {
    notifyListeners();
    await Native.saveData(jsonEncode(_toJson()));
    if (alarms) await syncAlarms();
  }

  int newId() => _nextId++;

  // ---------- Tasks ----------

  Task? taskById(int id) {
    for (final t in tasks) {
      if (t.id == id) return t;
    }
    return null;
  }

  List<Task> tasksOn(DateTime day) {
    final list = tasks.where((t) => t.occursOn(day)).toList();
    list.sort((a, b) {
      final c = a.minutes.compareTo(b.minutes);
      return c != 0 ? c : a.id.compareTo(b.id);
    });
    return list;
  }

  int countOn(DateTime day) => tasks.where((t) => t.occursOn(day)).length;

  /// One-time work from earlier days that was never marked done.
  List<Occurrence> missed(DateTime now) {
    final today = dayOnly(now);
    final list = <Occurrence>[];
    for (final t in tasks) {
      if (t.repeat == 'none' && t.date.isBefore(today) && !t.isDoneOn(t.date)) {
        list.add(Occurrence(t, t.date));
      }
    }
    list.sort((a, b) => b.task.timeOn(b.day).compareTo(a.task.timeOn(a.day)));
    return list;
  }

  Future<void> addTask(Task t) async {
    tasks.add(t);
    await _commit();
  }

  Future<void> updateTask(Task t) async {
    final i = tasks.indexWhere((x) => x.id == t.id);
    if (i >= 0) tasks[i] = t;
    await _commit();
  }

  Future<void> deleteTask(int id) async {
    tasks.removeWhere((t) => t.id == id);
    await _commit();
  }

  Future<void> setDone(Task t, DateTime day, bool done) async {
    final k = dateKey(day);
    if (done) {
      t.doneDates.add(k);
    } else {
      t.doneDates.remove(k);
    }
    await _commit();
  }

  Future<void> markDoneById(int taskId, String day) async {
    final t = taskById(taskId);
    if (t == null) return;
    t.doneDates.add(day);
    await _commit();
  }

  Future<void> syncAlarms() async {
    final now = DateTime.now();
    final alarms = <Map<String, dynamic>>[];
    for (final t in tasks) {
      final next = t.nextAlarm(now);
      if (next == null) continue;
      alarms.add(alarmPayload(t, next));
    }
    await Native.syncAlarms(alarms, snoozeMinutes);
  }

  Map<String, dynamic> alarmPayload(Task t, DateTime when) => {
        'id': t.id,
        'taskId': t.id,
        'time': when.millisecondsSinceEpoch,
        'day': dateKey(when),
        'title': t.title,
        'body': t.note.trim().isEmpty
            ? 'Scheduled for ${formatMinutes(t.minutes, h24: use24h)}'
            : t.note.trim(),
        'tone': t.tone,
        'repeat': t.repeat,
      };

  // ---------- Notes ----------

  List<Note> sortedNotes() {
    final list = [...notes];
    list.sort((a, b) => b.updated.compareTo(a.updated));
    return list;
  }

  Future<void> saveNote(Note n) async {
    n.updated = DateTime.now().millisecondsSinceEpoch;
    final i = notes.indexWhere((x) => x.id == n.id);
    if (n.isEmpty) {
      if (i >= 0) notes.removeAt(i);
    } else if (i >= 0) {
      notes[i] = n;
    } else {
      notes.add(n);
    }
    await _commit(alarms: false);
  }

  Future<void> deleteNote(int id) async {
    notes.removeWhere((n) => n.id == id);
    await _commit(alarms: false);
  }

  // ---------- Settings ----------

  Future<void> setThemeMode(String v) async {
    themeMode = v;
    await _commit(alarms: false);
  }

  Future<void> setDefaultTone(String v) async {
    defaultTone = v;
    await _commit(alarms: false);
  }

  Future<void> setSnoozeMinutes(int v) async {
    snoozeMinutes = v;
    await _commit();
  }

  Future<void> setUse24h(bool v) async {
    use24h = v;
    await _commit();
  }
}
