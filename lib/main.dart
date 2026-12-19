import 'package:flutter/material.dart';

import 'native.dart';
import 'screens/alarm_popup.dart';
import 'screens/calendar_screen.dart';
import 'screens/notes_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/today_screen.dart';
import 'store.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

const Color kSeed = Color(0xFF2F5BEA);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyReminderApp());
  store.load();
}

ThemeData buildTheme(Brightness b) {
  final scheme = ColorScheme.fromSeed(seedColor: kSeed, brightness: b);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: b == Brightness.light ? const Color(0xFFF5F7FC) : null,
    appBarTheme: const AppBarTheme(centerTitle: false),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

class MyReminderApp extends StatelessWidget {
  const MyReminderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => MaterialApp(
        title: 'My Reminder',
        debugShowCheckedModeBanner: false,
        navigatorKey: navigatorKey,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: store.flutterThemeMode,
        home: const HomeShell(),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _tab = 0;
  String? _showingAlarmKey;
  final Set<String> _handledAlarms = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Native.setAlarmHandler(_showAlarm);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Native.requestNotifications();
      _checkLaunchAlarm();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkLaunchAlarm();
      if (store.loaded) store.syncAlarms();
    }
  }

  Future<void> _checkLaunchAlarm() async {
    final alarm = await Native.getLaunchAlarm();
    if (alarm != null) _showAlarm(alarm);
  }

  Future<void> _showAlarm(Map<String, dynamic> alarm) async {
    final key = '${alarm['id']}_${alarm['time']}';
    if (_showingAlarmKey == key || _handledAlarms.contains(key)) return;
    final time = (alarm['time'] as num?)?.toInt() ?? 0;
    final age = DateTime.now().millisecondsSinceEpoch - time;
    if (age > const Duration(hours: 2).inMilliseconds) {
      _handledAlarms.add(key);
      await Native.alarmClosed();
      return;
    }
    // Wait until saved data is loaded so "Mark done" works.
    while (!store.loaded) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    final nav = navigatorKey.currentState;
    if (nav == null) return;
    _showingAlarmKey = key;
    await nav.push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => AlarmPopup(alarm: alarm),
    ));
    _showingAlarmKey = null;
    _handledAlarms.add(key);
    await Native.alarmClosed();
  }

  @override
  Widget build(BuildContext context) {
    final pages = const [
      TodayScreen(),
      CalendarScreen(),
      NotesScreen(),
      SettingsScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today_outlined),
            selectedIcon: Icon(Icons.today),
            label: 'Today',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Calendar',
          ),
          NavigationDestination(
            icon: Icon(Icons.sticky_note_2_outlined),
            selectedIcon: Icon(Icons.sticky_note_2),
            label: 'Notes',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
