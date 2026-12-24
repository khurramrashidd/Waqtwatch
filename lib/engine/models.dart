// Timing models. Pure Dart. Everything is stored as start and end moments,
// so times stay right even if the app is closed or the phone restarts.
import 'dart:math' as math;

int nowMs() => DateTime.now().millisecondsSinceEpoch;
String _p2(int n) => n.toString().padLeft(2, '0');

/// 1:02:03 or 02:03; with [cs] adds hundredths.
String clockText(int ms, {bool cs = false}) {
  if (ms < 0) ms = 0;
  final int s = ms ~/ 1000, h = s ~/ 3600, m = s % 3600 ~/ 60;
  return '${h > 0 ? '$h:' : ''}${_p2(m)}:${_p2(s % 60)}${cs ? '.${_p2(ms % 1000 ~/ 10)}' : ''}';
}

/// "1 hour 5 minutes", for labels and for speech.
String wordsFor(int seconds) {
  String part(int n, String w) => n == 0 ? '' : '$n $w${n == 1 ? '' : 's'}';
  final String t = <String>[
    part(seconds ~/ 3600, 'hour'),
    part(seconds % 3600 ~/ 60, 'minute'),
    part(seconds % 60, 'second'), //
  ].where((String x) => x.isNotEmpty).join(' ');
  return t.isEmpty ? '0 seconds' : t;
}

class StopWatchItem {
  final int id;
  String name;
  int done; // time from earlier runs
  int? since; // running since this moment
  List<int> laps; // total time at each lap
  StopWatchItem(
    this.id,
    this.name, {
    this.done = 0,
    this.since,
    List<int>? laps,
  }) : laps = laps ?? <int>[];
  bool get running => since != null;
  int elapsed(int now) =>
      done + (since == null ? 0 : math.max(0, now - since!));
  void toggle(int now) {
    if (running) {
      done = elapsed(now);
      since = null;
    } else {
      since = now;
    }
  }

  void lap(int now) => laps.add(elapsed(now));
  void reset() {
    done = 0;
    since = null;
    laps = <int>[];
  }

  List<Object?> toJson() => <Object?>[id, name, done, since, laps];
  static StopWatchItem from(List<dynamic> j) => StopWatchItem(
    j[0] as int,
    j[1] as String,
    done: j[2] as int,
    since: j[3] as int?,
    laps: (j[4] as List<dynamic>).cast<int>().toList(),
  );
}

List<int> lapTimes(List<int> totals) => <int>[
  for (int i = 0; i < totals.length; i++)
    totals[i] - (i == 0 ? 0 : totals[i - 1]),
];

class Session {
  final int at;
  String name, note;
  final int total;
  final List<int> laps;
  Session(this.at, this.name, this.note, this.total, this.laps);
  List<Object> toJson() => <Object>[at, name, note, total, laps];
  static Session from(List<dynamic> j) => Session(
    j[0] as int,
    j[1] as String,
    j[2] as String,
    j[3] as int,
    (j[4] as List<dynamic>).cast<int>().toList(),
  );
}

/// Quotes a CSV cell, and defuses text a spreadsheet would run as a formula.
String csvCell(String s) {
  if (RegExp(r'^[=+\-@\t]').hasMatch(s)) s = "'$s";
  return RegExp('[",\n]').hasMatch(s) ? '"${s.replaceAll('"', '""')}"' : s;
}

String sessionsCsv(List<Session> all) {
  final StringBuffer b = StringBuffer(
    'Session,Date,Note,Lap,Lap time,Total time,Lap seconds\r\n',
  );
  for (final Session s in all) {
    final DateTime d = DateTime.fromMillisecondsSinceEpoch(s.at);
    final String head =
        '${csvCell(s.name)},${d.year}-${_p2(d.month)}-${_p2(d.day)} ${_p2(d.hour)}:${_p2(d.minute)},${csvCell(s.note)}';
    final List<int> totals = s.laps.isEmpty || s.laps.last != s.total
        ? <int>[...s.laps, s.total]
        : s.laps;
    final List<int> l = lapTimes(totals);
    for (int i = 0; i < l.length; i++) {
      b.write(
        '$head,${i + 1},${clockText(l[i], cs: true)},${clockText(totals[i], cs: true)},${(l[i] / 1000).toStringAsFixed(2)}\r\n',
      );
    }
  }
  return b.toString();
}

class CountTimer {
  final int id;
  String label;
  int total; // ms
  int left; // while paused
  int? ends; // while running
  CountTimer(this.id, this.label, this.total, {int? left, this.ends})
    : left = left ?? total;
  bool get running => ends != null;
  int remaining(int now) => ends == null ? left : ends! - now;
  bool finished(int now) => remaining(now) <= 0;
  void start(int now) {
    if (left <= 0) left = total;
    ends = now + left;
  }

  void pause(int now) {
    left = math.max(0, remaining(now));
    ends = null;
  }

  void reset() {
    left = total;
    ends = null;
  }

  void add(int ms, int now) {
    if (running) {
      ends = math.max(now, ends!) + ms;
    } else {
      left += ms;
    }
    total = math.max(total, remaining(now));
  }

  List<Object?> toJson() => <Object?>[id, label, total, left, ends];
  static CountTimer from(List<dynamic> j) => CountTimer(
    j[0] as int,
    j[1] as String,
    j[2] as int,
    left: j[3] as int,
    ends: j[4] as int?,
  );
}

// -------------------------------------------------------------- intervals

class IntervalPlan {
  final String name;
  final int prepare, work, rest, rounds; // seconds
  const IntervalPlan(
    this.name,
    this.prepare,
    this.work,
    this.rest,
    this.rounds,
  );
  int get total => prepare + rounds * work + (rounds - 1) * rest;

  /// What is happening [sec] seconds in.
  ({String phase, int round, double left, int length}) at(double sec) {
    if (sec < prepare) {
      return (
        phase: 'Get ready',
        round: 1,
        left: prepare - sec,
        length: prepare,
      );
    }
    if (sec >= total) return (phase: 'Done', round: rounds, left: 0, length: 1);
    final double t = sec - prepare;
    final int r = t ~/ (work + rest);
    final double u = t - r * (work + rest);
    return u < work
        ? (phase: 'Work', round: r + 1, left: work - u, length: work)
        : (phase: 'Rest', round: r + 1, left: work + rest - u, length: rest);
  }
}

// ----------------------------------------------------------------- alarms

class Alarm {
  final int id;
  int hour, minute;
  String label;
  Set<int> days; // 1 = Monday; empty = once
  bool on;
  int? once; // the moment, for one-time alarms
  Alarm(
    this.id,
    this.hour,
    this.minute, {
    this.label = '',
    Set<int>? days,
    this.on = true,
    this.once,
  }) : days = days ?? <int>{};

  DateTime? next(DateTime now) {
    if (!on) return null;
    if (days.isEmpty && once != null) {
      final DateTime t = DateTime.fromMillisecondsSinceEpoch(once!);
      return t.isAfter(now) ? t : null;
    }
    for (int i = 0; i < 8; i++) {
      final DateTime t = DateTime(
        now.year,
        now.month,
        now.day + i,
        hour,
        minute,
      );
      if (t.isAfter(now) && (days.isEmpty || days.contains(t.weekday))) {
        return t;
      }
    }
    return null;
  }

  void arm(DateTime now) {
    on = true;
    once = null;
    if (days.isEmpty) once = next(now)!.millisecondsSinceEpoch;
  }

  List<Object?> toJson() => <Object?>[
    id,
    hour,
    minute,
    label,
    days.toList(),
    on,
    once,
  ];
  static Alarm from(List<dynamic> j) => Alarm(
    j[0] as int,
    j[1] as int,
    j[2] as int,
    label: j[3] as String,
    days: (j[4] as List<dynamic>).cast<int>().toSet(),
    on: j[5] as bool,
    once: j[6] as int?,
  );
}

String daysText(Set<int> d) {
  if (d.isEmpty) return 'Once';
  if (d.length == 7) return 'Every day';
  if (d.length == 5 && !d.contains(6) && !d.contains(7)) {
    return 'Monday to Friday';
  }
  if (d.length == 2 && d.contains(6) && d.contains(7)) {
    return 'Saturday and Sunday';
  }
  const List<String> n = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];
  return <String>[for (final int x in d.toList()..sort()) n[x - 1]].join(', ');
}

/// "in 7 hours 20 minutes"
String untilText(DateTime t, DateTime now) {
  final int m = (t.difference(now).inSeconds / 60).ceil();
  if (m >= 2880) return 'in ${m ~/ 1440} days';
  if (m >= 1440) return 'in 1 day ${m % 1440 ~/ 60} hours';
  return 'in ${wordsFor(m * 60)}';
}

class EventItem {
  final int id;
  String name;
  int at;
  bool yearly, remind;
  EventItem(
    this.id,
    this.name,
    this.at, {
    this.yearly = false,
    this.remind = true,
  });

  /// The next time it happens (a yearly event rolls forward).
  DateTime when(DateTime now) {
    final DateTime d = DateTime.fromMillisecondsSinceEpoch(at);
    if (!yearly) return d;
    DateTime t = DateTime(now.year, d.month, d.day, d.hour, d.minute);
    if (DateTime(t.year, t.month, t.day + 1).isBefore(now)) {
      t = DateTime(now.year + 1, d.month, d.day, d.hour, d.minute);
    }
    return t;
  }

  List<Object> toJson() => <Object>[id, name, at, yearly, remind];
  static EventItem from(List<dynamic> j) => EventItem(
    j[0] as int,
    j[1] as String,
    j[2] as int,
    yearly: j[3] as bool,
    remind: j[4] as bool,
  );
}

String dayCount(DateTime when, DateTime now) {
  final int d = DateTime.utc(
    when.year,
    when.month,
    when.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  return d == 0
      ? 'Today'
      : d == 1
      ? 'Tomorrow'
      : d == -1
      ? 'Yesterday'
      : d > 0
      ? '$d days left'
      : '${-d} days ago';
}

// ------------------------------------------------------------ chess clock

class ChessClock {
  final int start, bonus; // ms
  List<int> left;
  int? turn; // 0 or 1, null when not started
  int? since;
  List<int> moves = <int>[0, 0];
  ChessClock(this.start, this.bonus) : left = <int>[start, start];
  int time(int side, int now) => math.max(
    0,
    left[side] - (turn == side && since != null ? now - since! : 0),
  );
  int? loser(int now) => time(0, now) == 0
      ? 0
      : time(1, now) == 0
      ? 1
      : null;

  /// The player on [side] has moved.
  void tap(int side, int now) {
    if (loser(now) != null) return;
    if (turn == null) {
      turn = 1 - side;
      since = now;
    } else if (turn == side && since != null) {
      left[side] = time(side, now) + bonus;
      moves[side]++;
      turn = 1 - side;
      since = now;
    }
  }

  void pause(int now) {
    if (turn == null) return;
    if (since != null) {
      left[turn!] = time(turn!, now);
      since = null;
    } else {
      since = now;
    }
  }
}
