import 'dart:async';

import 'package:flutter/material.dart';

import 'engine/zones.dart';
import 'kit/brand.dart';
import 'kit/shell.dart';
import 'kit/widgets.dart';
import 'native.dart';
import 'notify.dart';
import 'screens/alarm_screen.dart';
import 'screens/clock_screen.dart';
import 'screens/more_screen.dart';
import 'screens/stopwatch_screen.dart';
import 'screens/timer_screen.dart';
import 'state.dart';

const AppInfo kApp = AppInfo(
  name: 'WaqtWatch',
  tagline: 'Every clock you need, even offline',
  slug: 'waqtwatch',
  shareLine: 'I use WaqtWatch for world time, alarms, timers and focus.',
  accent: Color(0xFFFF7A4D),
  accentInk: Color(0xFFB23A12),
  intro: <IntroPage>[
    IntroPage(
      Icons.public,
      'Time here and everywhere',
      'Your local clock beside any city in the world. It all works in airplane mode.',
    ),
    IntroPage(
      Icons.alarm,
      'Alarms and timers that ring',
      'Run several at once. They ring even when the app is closed.',
    ),
    IntroPage(
      Icons.self_improvement,
      'Study, train, play',
      'Focus rounds with weekly charts, workout intervals and a two-player game clock.',
    ),
  ],
);

Future<void> main() => runBrandApp(
  kApp,
  (_) => const HomeScreen(),
  setup: () async {
    initZones(await Native.zone());
    wq.load();
    await Notify.init();
    unawaited(wq.rearm());
    wq.pushWidget();
    onRestored = () {
      wq.load();
      unawaited(wq.rearm());
    };
  },
);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  void _go(int i) => setState(() => _tab = i);

  @override
  Widget build(BuildContext context) => BrandShell(
    menu: <NavItem>[
      NavItem(Icons.schedule, 'Clock', () => _go(0)),
      NavItem(Icons.alarm, 'Alarms', () => _go(1)),
      NavItem(Icons.timer_outlined, 'Stopwatch', () => _go(2)),
      NavItem(Icons.hourglass_bottom, 'Timers', () => _go(3)),
      NavItem(
        Icons.self_improvement,
        'Focus',
        () => push(context, const FocusScreen()),
      ),
      NavItem(
        Icons.fitness_center,
        'Intervals',
        () => push(context, const IntervalScreen()),
      ),
      NavItem(
        Icons.event_outlined,
        'Countdown days',
        () => push(context, const EventsScreen()),
      ),
      NavItem(
        Icons.groups_outlined,
        'Find a time to meet',
        () => push(context, const PlannerScreen()),
      ),
      NavItem(
        Icons.extension_outlined,
        'Game clock',
        () => push(context, const ChessScreen()),
      ),
    ],
    extraSettings: <Widget>[
      const SectionTitle('Voice'),
      ListenableBuilder(
        listenable: wq,
        builder: (BuildContext context, _) => SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Speak the time', style: TextStyle(fontSize: 15.5)),
          subtitle: const Text(
            'Minutes on the stopwatch and time left on timers, while the app is open',
          ),
          value: wq.voice,
          onChanged: (bool v) {
            wq.setVoice(v);
            if (v) Native.speak('Voice is on');
          },
        ),
      ),
    ],
    body: switch (_tab) {
      0 => ClockScreen(goTab: _go),
      1 => const AlarmScreen(),
      2 => const StopwatchScreen(),
      3 => const TimerScreen(),
      _ => const MoreScreen(),
    },
    bottomNav: NavigationBar(
      selectedIndex: _tab,
      onDestinationSelected: _go,
      destinations: const <NavigationDestination>[
        NavigationDestination(icon: Icon(Icons.schedule), label: 'Clock'),
        NavigationDestination(icon: Icon(Icons.alarm), label: 'Alarms'),
        NavigationDestination(
          icon: Icon(Icons.timer_outlined),
          label: 'Stopwatch',
        ),
        NavigationDestination(
          icon: Icon(Icons.hourglass_bottom),
          label: 'Timers',
        ),
        NavigationDestination(icon: Icon(Icons.apps), label: 'More'),
      ],
    ),
  );
}
