// Data models and date helpers for My Reminder.

const List<String> kMonthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

const List<String> kWeekdayNames = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
];

/// Ringtones bundled with the app. The key must match the Android raw resource name.
class Tone {
  final String key;
  final String label;
  const Tone(this.key, this.label);
}

const List<Tone> kTones = [
  Tone('chime', 'Chime'),
  Tone('classic', 'Classic Beep'),
  Tone('digital', 'Digital'),
  Tone('bell', 'Temple Bell'),
  Tone('rise', 'Rising'),
  Tone('gentle', 'Gentle Marimba'),
];

String toneLabel(String key) {
  for (final t in kTones) {
    if (t.key == key) return t.label;
  }
  return kTones.first.label;
}

const List<String> kRepeatKeys = ['none', 'daily', 'weekly'];

String repeatLabel(String key) {
  switch (key) {
    case 'daily':
      return 'Every day';
    case 'weekly':
      return 'Every week';
    default:
      return 'Once';
  }
}

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _two(int n) => n.toString().padLeft(2, '0');

String dateKey(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

DateTime parseDateKey(String k) {
  final p = k.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

/// "Saturday, 19 December 2026"
String formatLongDate(DateTime d) =>
    '${kWeekdayNames[d.weekday - 1]}, ${d.day} ${kMonthNames[d.month - 1]} ${d.year}';

/// "Sat, 19 Dec"
String formatShortDate(DateTime d) =>
    '${kWeekdayNames[d.weekday - 1].substring(0, 3)}, ${d.day} ${kMonthNames[d.month - 1].substring(0, 3)}';

/// Formats minutes-after-midnight as "2:30 PM" or "14:30".
String formatMinutes(int minutes, {bool h24 = false}) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h24) return '${_two(h)}:${_two(m)}';
  final suffix = h < 12 ? 'AM' : 'PM';
  var h12 = h % 12;
  if (h12 == 0) h12 = 12;
  return '$h12:${_two(m)} $suffix';
}

String formatDateTime(DateTime t, {bool h24 = false}) =>
    '${formatShortDate(t)}, ${formatMinutes(t.hour * 60 + t.minute, h24: h24)}';

class Task {
  final int id;
  String title;
  String note;
  DateTime date; // first (or only) day
  int minutes; // time of day, minutes after midnight
  String repeat; // none | daily | weekly
  String tone;
  bool alarmOn;
  Set<String> doneDates;
  int created;

  Task({
    required this.id,
    required this.title,
    this.note = '',
    required DateTime date,
    required this.minutes,
    this.repeat = 'none',
    this.tone = 'chime',
    this.alarmOn = true,
    Set<String>? doneDates,
    int? created,
  })  : date = dayOnly(date),
        doneDates = doneDates ?? <String>{},
        created = created ?? DateTime.now().millisecondsSinceEpoch;

  bool occursOn(DateTime day) {
    final d = dayOnly(day);
    if (d.isBefore(date)) return false;
    switch (repeat) {
      case 'daily':
        return true;
      case 'weekly':
        return d.weekday == date.weekday;
      default:
        return sameDay(d, date);
    }
  }

  bool isDoneOn(DateTime day) => doneDates.contains(dateKey(day));

  DateTime timeOn(DateTime day) =>
      DateTime(day.year, day.month, day.day, minutes ~/ 60, minutes % 60);

  /// Next moment this task should ring, or null when nothing is left to ring.
  DateTime? nextAlarm(DateTime now) {
    if (!alarmOn) return null;
    var start = dayOnly(now);
    if (start.isBefore(date)) start = date;
    for (var i = 0; i < 16; i++) {
      final day = DateTime(start.year, start.month, start.day + i);
      if (occursOn(day) && !isDoneOn(day)) {
        final t = timeOn(day);
        if (t.isAfter(now)) return t;
      }
      if (repeat == 'none' && day.isAfter(date)) break;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'note': note,
        'date': dateKey(date),
        'minutes': minutes,
        'repeat': repeat,
        'tone': tone,
        'alarmOn': alarmOn,
        'doneDates': doneDates.toList(),
        'created': created,
      };

  factory Task.fromJson(Map<String, dynamic> j) => Task(
        id: (j['id'] as num).toInt(),
        title: (j['title'] ?? '') as String,
        note: (j['note'] ?? '') as String,
        date: parseDateKey(j['date'] as String),
        minutes: (j['minutes'] as num).toInt(),
        repeat: (j['repeat'] ?? 'none') as String,
        tone: (j['tone'] ?? 'chime') as String,
        alarmOn: (j['alarmOn'] ?? true) as bool,
        doneDates: ((j['doneDates'] ?? <dynamic>[]) as List)
            .map((e) => e.toString())
            .toSet(),
        created: (j['created'] as num?)?.toInt(),
      );
}

class Note {
  final int id;
  String title;
  String body;
  int updated;

  Note({required this.id, this.title = '', this.body = '', int? updated})
      : updated = updated ?? DateTime.now().millisecondsSinceEpoch;

  bool get isEmpty => title.trim().isEmpty && body.trim().isEmpty;

  Map<String, dynamic> toJson() =>
      {'id': id, 'title': title, 'body': body, 'updated': updated};

  factory Note.fromJson(Map<String, dynamic> j) => Note(
        id: (j['id'] as num).toInt(),
        title: (j['title'] ?? '') as String,
        body: (j['body'] ?? '') as String,
        updated: (j['updated'] as num?)?.toInt(),
      );
}

/// One task on one day (used for lists such as "Missed").
class Occurrence {
  final Task task;
  final DateTime day;
  const Occurrence(this.task, this.day);
}
