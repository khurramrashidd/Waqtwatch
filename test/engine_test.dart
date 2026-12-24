import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:waqtwatch/engine/models.dart';
import 'package:waqtwatch/engine/sky.dart';
import 'package:waqtwatch/engine/zones.dart';

void main() {
  test('clock text', () {
    expect(clockText(3723450, cs: true), '1:02:03.45');
    expect(clockText(59999), '00:59');
    expect(clockText(-5), '00:00');
    expect(wordsFor(3661), '1 hour 1 minute 1 second');
  });
  test('stopwatch keeps time across a restart', () {
    final StopWatchItem w = StopWatchItem(1, 'Run')..toggle(1000);
    w.lap(6000);
    final StopWatchItem again = StopWatchItem.from(w.toJson());
    expect(again.elapsed(11000), 10000);
    again.toggle(11000);
    expect(again.elapsed(99999), 10000);
    again.toggle(20000);
    expect(again.elapsed(21000), 11000);
    expect(lapTimes(<int>[5000, 9000, 15000]), <int>[5000, 4000, 6000]);
  });
  test('timer', () {
    final CountTimer t = CountTimer(1, 'Tea', 180000)..start(0);
    expect(t.remaining(60000), 120000);
    t.pause(60000);
    expect(t.remaining(999999), 120000);
    t.start(100000);
    expect(t.finished(220000), isTrue);
    t.add(60000, 230000);
    expect(t.remaining(230000), 60000);
    t.reset();
    expect(t.left, 180000);
  });
  test('interval phases', () {
    const IntervalPlan p = IntervalPlan('Tabata', 10, 20, 10, 8);
    expect(p.total, 240);
    expect(p.at(5).phase, 'Get ready');
    expect((p.at(10).phase, p.at(10).round), ('Work', 1));
    expect((p.at(30).phase, p.at(30).left), ('Rest', 10));
    expect((p.at(40).phase, p.at(40).round), ('Work', 2));
    expect((p.at(239.5).phase, p.at(239.5).round), ('Work', 8));
    expect(p.at(240).phase, 'Done');
  });
  test('alarms', () {
    final DateTime wed = DateTime(2026, 12, 23, 13);
    final Alarm a = Alarm(1, 7, 0, days: <int>{1, 2, 3, 4, 5});
    expect(a.next(wed), DateTime(2026, 12, 24, 7));
    a.days = <int>{3};
    expect(a.next(wed), DateTime(2026, 12, 30, 7));
    final Alarm o = Alarm(2, 13, 30)..arm(wed);
    expect(o.next(wed), DateTime(2026, 12, 23, 13, 30));
    expect(o.next(DateTime(2026, 12, 23, 14)), isNull); // rings once only
    expect(untilText(DateTime(2026, 12, 24, 7), wed), 'in 18 hours');
    expect(daysText(<int>{6, 7}), 'Saturday and Sunday');
    expect(Alarm.from(a.toJson()).days, a.days);
  });
  test('events', () {
    final DateTime now = DateTime(2026, 12, 23, 13);
    final EventItem e = EventItem(
      1,
      'Birthday',
      DateTime(2004, 3, 5).millisecondsSinceEpoch,
      yearly: true,
    );
    expect(e.when(now), DateTime(2027, 3, 5));
    expect(dayCount(DateTime(2027, 1, 1), now), '9 days left');
    expect(
      EventItem(
        1,
        'x',
        DateTime(2000, 12, 23).millisecondsSinceEpoch,
        yearly: true,
      ).when(now),
      DateTime(2026, 12, 23),
    );
  });
  test('chess clock', () {
    final ChessClock c = ChessClock(60000, 2000)..tap(1, 0);
    expect(c.turn, 0);
    c.tap(0, 10000);
    expect(c.time(0, 10000), 52000);
    c.pause(15000);
    expect(c.time(1, 99999), 55000);
    c.pause(100000);
    expect(c.loser(155000), 1);
  });
  test('csv is quoted and safe', () {
    final String s = sessionsCsv(<Session>[
      Session(0, 'A, "B"', '=HYPERLINK()', 9000, <int>[4000]),
    ]);
    expect(s.split('\r\n').length, 4);
    expect(s, contains('"A, ""B"""'));
    expect(s, contains("'=HYPERLINK()"));
  });

  String hm(DateTime utc, String zone) {
    final tz.TZDateTime t = tz.TZDateTime.from(
      utc.add(const Duration(seconds: 30)),
      tz.getLocation(zone),
    );
    return '${t.hour}:${t.minute.toString().padLeft(2, '0')}';
  }

  initZones('Asia/Kolkata');
  test('sunrise and sunset', () {
    void near(String got, String want) {
      int m(String s) =>
          int.parse(s.split(':')[0]) * 60 + int.parse(s.split(':')[1]);
      expect(
        (m(got) - m(want)).abs(),
        lessThanOrEqualTo(2),
        reason: '$got vs $want',
      );
    }

    // Published almanac times.
    final SunTimes g = sunTimes(
      DateTime(2024, 6, 20),
      51.5074,
      -.1278,
    ); // London
    near(hm(g.rise!, 'Europe/London'), '4:43');
    near(hm(g.set!, 'Europe/London'), '21:21');
    final SunTimes n = sunTimes(
      DateTime(2024, 12, 21),
      40.7128,
      -74.006,
    ); // New York
    near(hm(n.rise!, 'America/New_York'), '7:16');
    near(hm(n.set!, 'America/New_York'), '16:31');
    expect(
      sunTimes(DateTime(2026, 6, 21), 78.2, 15.6).rise,
      isNull,
    ); // midnight sun
  });
  test('moon', () {
    expect(
      moon(DateTime.utc(2024, 4, 8, 18, 21)).lit,
      lessThan(.005),
    ); // solar eclipse
    expect(
      moon(DateTime.utc(2025, 3, 14, 6, 55)).name,
      'Full moon',
    ); // lunar eclipse
    final DateTime f = nextPhase(
      DateTime.utc(2025, 9, 1),
      .5,
    ); // full 7 Sep 2025 18:09
    expect(
      f.difference(DateTime.utc(2025, 9, 7, 18, 9)).inMinutes.abs(),
      lessThan(60),
    );
  });
  test('time zones', () {
    expect(allPlaces.length, greaterThan(400));
    for (final Place p in allPlaces) {
      expect(p.location.name, isNotEmpty);
    }
    final tz.TZDateTime t = tz.TZDateTime(
      tz.getLocation('Asia/Kolkata'),
      2026,
      12,
      23,
      18,
    );
    expect(tz.TZDateTime.from(t, tz.getLocation('America/New_York')).hour, 7);
    expect(
      gapText(const Duration(hours: -5), const Duration(hours: 5, minutes: 30)),
      '10 h 30 min behind',
    );
    expect(offsetText(const Duration(hours: 5, minutes: 30)), 'UTC+5:30');
    expect(guessZone('Asia/Dubai'), 'Asia/Dubai');
    expect(guessZone('Nowhere/Fake'), isNotEmpty);
  });
}
