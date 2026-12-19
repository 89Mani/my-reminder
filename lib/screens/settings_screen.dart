import 'package:flutter/material.dart';

import '../models.dart';
import '../native.dart';
import '../store.dart';
import '../widgets/tone_picker.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with WidgetsBindingObserver {
  Map<String, dynamic>? _perm;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final p = await Native.permissionStatus();
    if (mounted) setState(() => _perm = p);
  }

  bool _ok(String key) => (_perm?[key] ?? true) == true;

  Future<void> _testAlarm() async {
    final when = DateTime.now().add(const Duration(seconds: 10));
    await Native.scheduleOnce({
      'id': 999999,
      'taskId': -1,
      'time': when.millisecondsSinceEpoch,
      'day': dateKey(when),
      'title': 'Test alarm',
      'body': 'Your alarms are working.',
      'tone': store.defaultTone,
      'repeat': 'none',
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Test alarm will ring in 10 seconds. You can lock the phone now.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    Widget section(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
          child: Text(title, style: text.titleSmall?.copyWith(color: scheme.primary, fontWeight: FontWeight.w700)),
        );

    Widget group(List<Widget> children) => Card(
          elevation: 0,
          margin: EdgeInsets.zero,
          color: scheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: scheme.outlineVariant.withAlpha(140)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        );

    Widget permRow(String key, IconData icon, String title, String help, String kind) {
      final ok = _ok(key);
      return ListTile(
        leading: Icon(icon, color: ok ? scheme.primary : scheme.error),
        title: Text(title),
        subtitle: Text(ok ? 'Allowed' : help),
        trailing: ok
            ? Icon(Icons.check_circle, color: scheme.primary)
            : FilledButton.tonal(
                onPressed: () async {
                  if (kind == 'notifications') await Native.requestNotifications();
                  await Native.openSettings(kind);
                },
                child: const Text('Allow'),
              ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Settings', style: TextStyle(fontWeight: FontWeight.w700))),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            section('Appearance'),
            group([
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Row(
                  children: [
                    const Icon(Icons.palette_outlined),
                    const SizedBox(width: 16),
                    Text('Theme', style: text.bodyLarge),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 'system', label: Text('Auto'), icon: Icon(Icons.brightness_auto)),
                      ButtonSegment(value: 'light', label: Text('Light'), icon: Icon(Icons.light_mode)),
                      ButtonSegment(value: 'dark', label: Text('Dark'), icon: Icon(Icons.dark_mode)),
                    ],
                    selected: {store.themeMode},
                    onSelectionChanged: (s) => store.setThemeMode(s.first),
                  ),
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.access_time),
                title: const Text('24-hour clock'),
                subtitle: Text(store.use24h ? 'Shows 14:30' : 'Shows 2:30 PM'),
                value: store.use24h,
                onChanged: store.setUse24h,
              ),
            ]),
            section('Alarm'),
            group([
              ListTile(
                leading: const Icon(Icons.music_note_outlined),
                title: const Text('Default ringtone'),
                subtitle: Text('${toneLabel(store.defaultTone)} · used for new work'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final t = await pickTone(context, store.defaultTone);
                  if (t != null) await store.setDefaultTone(t);
                },
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Row(
                  children: [
                    const Icon(Icons.snooze),
                    const SizedBox(width: 16),
                    Text('Snooze length', style: text.bodyLarge),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 5, label: Text('5 min')),
                      ButtonSegment(value: 10, label: Text('10 min')),
                      ButtonSegment(value: 15, label: Text('15 min')),
                    ],
                    selected: {store.snoozeMinutes},
                    onSelectionChanged: (s) => store.setSnoozeMinutes(s.first),
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.notifications_active_outlined),
                title: const Text('Ring a test alarm'),
                subtitle: const Text('Rings in 10 seconds to check sound and pop-up'),
                trailing: const Icon(Icons.play_arrow),
                onTap: _testAlarm,
              ),
            ]),
            section('Make sure alarms ring'),
            group([
              permRow('notifications', Icons.notifications_outlined, 'Notifications',
                  'Needed for the pop-up and sound', 'notifications'),
              const Divider(height: 1),
              permRow('exactAlarm', Icons.alarm, 'Alarms & reminders', 'Needed to ring at the exact time', 'exact'),
              const Divider(height: 1),
              permRow('fullScreen', Icons.fullscreen, 'Full-screen pop-up',
                  'Shows the reminder over the lock screen', 'fullscreen'),
              const Divider(height: 1),
              permRow('battery', Icons.battery_charging_full, 'Battery: unrestricted',
                  'Stops the phone from blocking alarms to save battery', 'battery'),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text(
                'On Xiaomi, Redmi, Realme, Oppo and Vivo phones, also turn on "Autostart" for My Reminder in the phone settings.',
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
            section('About'),
            group([
              const ListTile(
                leading: Icon(Icons.alarm_on),
                title: Text('My Reminder'),
                subtitle: Text('Version 1.0 · Developed by Maniraj Idikuda'),
              ),
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('App settings'),
                subtitle: const Text('Open Android settings for this app'),
                onTap: () => Native.openSettings('app'),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
