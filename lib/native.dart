import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Bridge to the Android alarm engine (android/app/src/main/kotlin/...).
/// On platforms without the native side, calls quietly do nothing.
class Native {
  static const MethodChannel _ch = MethodChannel('my_reminder/native');
  static String? _memoryData;

  static Future<T?> _call<T>(String method, [Map<String, dynamic>? args]) async {
    try {
      return await _ch.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      debugPrint('Native $method failed: ${e.message}');
      return null;
    }
  }

  static void setAlarmHandler(void Function(Map<String, dynamic> alarm) onAlarm) {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'alarmFired' && call.arguments is String) {
        final decoded = _decode(call.arguments as String);
        if (decoded != null) onAlarm(decoded);
      }
      return null;
    });
  }

  static Map<String, dynamic>? _decode(String? s) {
    if (s == null || s.isEmpty) return null;
    try {
      final v = jsonDecode(s);
      if (v is Map<String, dynamic>) return v;
    } catch (_) {}
    return null;
  }

  static Future<String?> loadData() async {
    final s = await _call<String>('loadData');
    return s ?? _memoryData;
  }

  static Future<void> saveData(String data) async {
    _memoryData = data;
    await _call<bool>('saveData', {'data': data});
  }

  static Future<void> syncAlarms(List<Map<String, dynamic>> alarms, int snoozeMinutes) =>
      _call<bool>('syncAlarms', {
        'payload': jsonEncode({'snooze': snoozeMinutes, 'alarms': alarms}),
      });

  static Future<void> scheduleOnce(Map<String, dynamic> alarm) =>
      _call<bool>('scheduleOnce', {'alarm': jsonEncode(alarm)});

  static Future<void> previewTone(String tone) => _call<bool>('previewTone', {'tone': tone});

  static Future<void> stopPreview() => _call<bool>('stopPreview');

  static Future<Map<String, dynamic>?> getLaunchAlarm() async =>
      _decode(await _call<String>('getLaunchAlarm'));

  static Future<void> alarmClosed() => _call<bool>('alarmClosed');

  static Future<void> stopAlarm(int id) => _call<bool>('stopAlarm', {'id': id});

  static Future<void> snoozeAlarm(Map<String, dynamic> alarm, int minutes) =>
      _call<bool>('snoozeAlarm', {'alarm': jsonEncode(alarm), 'minutes': minutes});

  /// Keys: notifications, exactAlarm, fullScreen, battery (all bool).
  static Future<Map<String, dynamic>?> permissionStatus() async =>
      _decode(await _call<String>('permissionStatus'));

  static Future<void> requestNotifications() => _call<bool>('requestNotifications');

  /// kind: notifications | exact | fullscreen | battery | app
  static Future<void> openSettings(String kind) => _call<bool>('openSettings', {'kind': kind});
}
