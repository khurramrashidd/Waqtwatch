import 'dart:async';

import 'package:flutter/foundation.dart';

import 'engine/models.dart';
import 'engine/zones.dart';
import 'kit/store.dart';
import 'native.dart';
import 'notify.dart';

class WaqtState extends ChangeNotifier {
  List<Place> clocks = <Place>[];
  List<StopWatchItem> watches = <StopWatchItem>[];
  int watch = 0;
  List<Session> sessions = <Session>[];
  List<CountTimer> timers = <CountTimer>[];
  List<Alarm> alarms = <Alarm>[];
  List<EventItem> events = <EventItem>[];
  bool voice = false;

  // Focus (Pomodoro)
  int focusMin = 25, shortMin = 5, longMin = 15, focusRounds = 4;
  int focusStep = 0; // even = focus, odd = break
  CountTimer focus = CountTimer(0, 'Focus', 25 * 60000);
  Map<String, int> focusLog = <String, int>{}; // yyyy-mm-dd -> minutes

  Timer? _beat;
  final Map<Object, int> _said = <Object, int>{};

  StopWatchItem get current => watches[watch.clamp(0, watches.length - 1)];

  void load() {
    List<T> list<T>(String k, T Function(List<dynamic>) f) {
      final dynamic j = Store.json(k, <dynamic>[]);
      final List<T> out = <T>[];
      if (j is List) {
        for (final dynamic e in j) {
          try {
            out.add(f(e as List<dynamic>));
          } catch (_) {} // skip anything damaged
        }
      }
      return out;
    }

    clocks = list(
      'clocks',
      (List<dynamic> e) => Place(e[0] as String, e[1] as String),
    );
    clocks.removeWhere((Place p) {
      try {
        p.location;
        return false;
      } catch (_) {
        return true;
      }
    });
    if (Store.str('clocks') == null) {
      clocks = const <Place>[
        Place('Dubai', 'Asia/Dubai'),
        Place('London', 'Europe/London'),
        Place('New York', 'America/New_York'), //
      ].toList();
    }
    watches = list('watches', StopWatchItem.from);
    if (watches.isEmpty) {
      watches = <StopWatchItem>[StopWatchItem(1, 'Stopwatch')];
    }
    sessions = list('sessions', Session.from);
    timers = list('timers', CountTimer.from);
    alarms = list('alarms', Alarm.from);
    events = list('events', EventItem.from);
    voice = Store.flag('voice');
    focusMin = Store.integer('f.min') ?? 25;
    shortMin = Store.integer('f.short') ?? 5;
    longMin = Store.integer('f.long') ?? 15;
    focusRounds = Store.integer('f.rounds') ?? 4;
    focusStep = Store.integer('f.step') ?? 0;
    final List<CountTimer> f = list('f.timer', CountTimer.from);
    focus = f.isNotEmpty ? f.first : CountTimer(0, 'Focus', focusMin * 60000);
    final dynamic log = Store.json('f.log', <String, dynamic>{});
    focusLog = <String, int>{
      if (log is Map)
        for (final MapEntry<dynamic, dynamic> e in log.entries)
          if (e.value is int) '${e.key}': e.value as int,
    };
    final DateTime now = DateTime.now();
    for (final Alarm a in alarms) {
      if (a.on && a.days.isEmpty && a.next(now) == null) {
        a.on = false; // it has rung
      }
    }
    _beat ??= Timer.periodic(const Duration(milliseconds: 200), (_) => _tick());
    notifyListeners();
  }

  /// Puts every alarm and timer back with Android, e.g. after a restore or
  /// a change of time zone.
  Future<void> rearm() async {
    for (final Alarm a in alarms) {
      await Notify.setAlarm(a);
    }
    for (final EventItem e in events) {
      await _armEvent(e);
    }
    for (final CountTimer t in timers) {
      if (t.running) await _armTimer(t);
    }
  }

  void _tick() {
    final int now = nowMs();
    for (final StopWatchItem w in watches) {
      if (!w.running) continue;
      final int m = w.elapsed(now) ~/ 60000;
      if (voice && m > 0 && _said[w] != m && w.elapsed(now) % 60000 < 1500) {
        Native.speak(wordsFor(m * 60));
      }
      _said[w] = m;
    }
    for (final CountTimer t in timers) {
      if (!t.running || !voice) continue;
      final int s = (t.remaining(now) / 1000).ceil();
      if (_said[t] == s) continue;
      _said[t] = s;
      if (<int>[300, 60, 30, 10].contains(s) && s * 1000 < t.total) {
        Native.speak('${wordsFor(s)} left');
      }
      if (s == 0) {
        Native.speak('${t.label.isEmpty ? 'Timer' : t.label} finished');
      }
    }
    if (focus.running && focus.finished(now)) _focusDone();
  }

  // --------------------------------------------------------------- clocks
  void saveClocks() {
    Store.putJson('clocks', <List<String>>[
      for (final Place p in clocks) <String>[p.name, p.zone],
    ]);
    notifyListeners();
  }

  // ------------------------------------------------------------ stopwatch
  void saveWatches() {
    Store.putJson('watches', <List<Object?>>[
      for (final StopWatchItem w in watches) w.toJson(),
    ]);
    notifyListeners();
  }

  void addWatch() {
    final int id =
        watches
            .map((StopWatchItem w) => w.id)
            .reduce((int a, int b) => a > b ? a : b) +
        1;
    watches.add(StopWatchItem(id, 'Stopwatch $id'));
    watch = watches.length - 1;
    saveWatches();
  }

  void removeWatch(StopWatchItem w) {
    watches.remove(w);
    if (watches.isEmpty) watches.add(StopWatchItem(1, 'Stopwatch'));
    watch = watch.clamp(0, watches.length - 1);
    saveWatches();
  }

  void saveSessions() {
    Store.putJson('sessions', <List<Object>>[
      for (final Session s in sessions) s.toJson(),
    ]);
    notifyListeners();
  }

  // --------------------------------------------------------------- timers
  void saveTimers() {
    Store.putJson('timers', <List<Object?>>[
      for (final CountTimer t in timers) t.toJson(),
    ]);
    notifyListeners();
  }

  Future<void> _armTimer(CountTimer t) => t.running
      ? Notify.ring(
          Notify.timerId(t.id),
          DateTime.fromMillisecondsSinceEpoch(t.ends!),
          t.label.isEmpty ? 'Time is up' : t.label,
          '${wordsFor(t.total ~/ 1000)} timer finished',
        )
      : Notify.cancel(Notify.timerId(t.id));

  void newTimer(int ms, [String label = '']) {
    int id = 1;
    while (timers.any((CountTimer t) => t.id == id)) {
      id++;
    }
    timers.insert(0, CountTimer(id, label, ms));
    toggleTimer(timers.first);
  }

  void toggleTimer(CountTimer t) {
    final int now = nowMs();
    t.running ? t.pause(now) : t.start(now);
    changedTimer(t);
  }

  void changedTimer(CountTimer t) {
    unawaited(_armTimer(t));
    saveTimers();
  }

  void removeTimer(CountTimer t) {
    unawaited(Notify.cancel(Notify.timerId(t.id)));
    timers.remove(t);
    saveTimers();
  }

  // --------------------------------------------------------------- alarms
  void saveAlarm(Alarm a) {
    if (a.on) a.arm(DateTime.now());
    if (!alarms.contains(a)) alarms.add(a);
    alarms.sort(
      (Alarm x, Alarm y) =>
          (x.hour * 60 + x.minute).compareTo(y.hour * 60 + y.minute),
    );
    unawaited(Notify.setAlarm(a));
    _putAlarms();
  }

  void _putAlarms() {
    Store.putJson('alarms', <List<Object?>>[
      for (final Alarm a in alarms) a.toJson(),
    ]);
    notifyListeners();
  }

  int freeAlarmId() {
    int id = 1;
    while (alarms.any((Alarm a) => a.id == id)) {
      id++;
    }
    return id;
  }

  void removeAlarm(Alarm a) {
    a.on = false;
    unawaited(Notify.setAlarm(a));
    unawaited(Notify.cancel(Notify.snoozeId(a.id)));
    alarms.remove(a);
    _putAlarms();
  }

  Alarm? get nextAlarm {
    final DateTime now = DateTime.now();
    final List<Alarm> on = <Alarm>[
      for (final Alarm a in alarms)
        if (a.next(now) != null) a,
    ]..sort((Alarm a, Alarm b) => a.next(now)!.compareTo(b.next(now)!));
    return on.isEmpty ? null : on.first;
  }

  // --------------------------------------------------------------- events
  Future<void> _armEvent(EventItem e) async {
    await Notify.cancel(Notify.eventId(e.id));
    final DateTime d = e.when(DateTime.now());
    if (e.remind) {
      await Notify.ring(
        Notify.eventId(e.id),
        DateTime(d.year, d.month, d.day, 8),
        e.name,
        'Today is the day',
        loud: false,
      );
    }
  }

  void saveEvents([EventItem? changed]) {
    if (changed != null) unawaited(_armEvent(changed));
    final DateTime now = DateTime.now();
    events.sort(
      (EventItem a, EventItem b) => a.when(now).compareTo(b.when(now)),
    );
    Store.putJson('events', <List<Object>>[
      for (final EventItem e in events) e.toJson(),
    ]);
    pushWidget();
    notifyListeners();
  }

  void removeEvent(EventItem e) {
    unawaited(Notify.cancel(Notify.eventId(e.id)));
    events.remove(e);
    saveEvents();
  }

  /// The home-screen widget reads these two values.
  void pushWidget() {
    final DateTime now = DateTime.now(),
        today = DateTime(now.year, now.month, now.day);
    final Iterable<EventItem> next = events.where(
      (EventItem e) => !e.when(now).isBefore(today),
    );
    Store.put('widget.name', next.isEmpty ? '' : next.first.name);
    Store.put(
      'widget.at',
      next.isEmpty ? '' : '${next.first.when(now).millisecondsSinceEpoch}',
    );
    Native.updateWidget();
  }

  // ---------------------------------------------------------------- focus
  bool get isBreak => focusStep.isOdd;
  int get focusRound => (focusStep ~/ 2) % focusRounds + 1;
  String get focusName => !isBreak
      ? 'Focus'
      : focusRound == focusRounds
      ? 'Long break'
      : 'Short break';
  int get _stepMs =>
      (!isBreak
          ? focusMin
          : focusRound == focusRounds
          ? longMin
          : shortMin) *
      60000;

  String dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  void _focusDone() {
    if (!isBreak) {
      // Credit the day it ended, even if the app was closed then.
      final String k = dayKey(
        DateTime.fromMillisecondsSinceEpoch(focus.ends ?? nowMs()),
      );
      focusLog[k] = (focusLog[k] ?? 0) + focus.total ~/ 60000;
      Store.putJson('f.log', focusLog);
    }
    if (voice) Native.speak('$focusName finished');
    focusStep++;
    focus = CountTimer(0, focusName, _stepMs);
    _saveFocus();
  }

  void _saveFocus() {
    Store.put('f.step', focusStep);
    Store.putJson('f.timer', <List<Object?>>[focus.toJson()]);
    notifyListeners();
  }

  void toggleFocus() {
    final int now = nowMs();
    if (focus.running) {
      focus.pause(now);
      unawaited(Notify.cancel(Notify.focusId));
    } else {
      focus.start(now);
      unawaited(
        Notify.ring(
          Notify.focusId,
          DateTime.fromMillisecondsSinceEpoch(focus.ends!),
          '$focusName finished',
          isBreak ? 'Ready to focus again?' : 'Time for a break',
          loud: false,
        ),
      );
    }
    _saveFocus();
  }

  void skipFocus() {
    unawaited(Notify.cancel(Notify.focusId));
    focusStep++;
    focus = CountTimer(0, focusName, _stepMs);
    _saveFocus();
  }

  void resetFocus() {
    unawaited(Notify.cancel(Notify.focusId));
    focusStep = 0;
    focus = CountTimer(0, focusName, _stepMs);
    _saveFocus();
  }

  void setFocus({int? work, int? short, int? long, int? rounds}) {
    focusMin = work ?? focusMin;
    shortMin = short ?? shortMin;
    longMin = long ?? longMin;
    focusRounds = rounds ?? focusRounds;
    Store.put('f.min', focusMin);
    Store.put('f.short', shortMin);
    Store.put('f.long', longMin);
    Store.put('f.rounds', focusRounds);
    if (!focus.running) focus = CountTimer(0, focusName, _stepMs);
    _saveFocus();
  }

  void setVoice(bool v) {
    voice = v;
    Store.put('voice', v);
    notifyListeners();
  }
}

final WaqtState wq = WaqtState();
