// Sun and moon, worked out on the phone (NOAA and Meeus formulas).
import 'dart:math' as math;

double _r(double d) => d * math.pi / 180;
double _sin(double d) => math.sin(_r(d));
double _cos(double d) => math.cos(_r(d));
double _julian(DateTime t) =>
    t.toUtc().millisecondsSinceEpoch / 86400000 + 2440587.5;

/// Declination in degrees and the equation of time in minutes.
({double dec, double eq}) _sun(double jd) {
  final double t = (jd - 2451545) / 36525;
  final double l = (280.46646 + t * (36000.76983 + t * .0003032)) % 360;
  final double m = 357.52911 + t * (35999.05029 - .0001537 * t);
  final double e = .016708634 - t * (.000042037 + .0000001267 * t);
  final double c =
      _sin(m) * (1.914602 - t * (.004817 + .000014 * t)) +
      _sin(2 * m) * (.019993 - .000101 * t) +
      _sin(3 * m) * .000289;
  final double lam = l + c - .00569 - .00478 * _sin(125.04 - 1934.136 * t);
  final double ob =
      23.439291 - .0130042 * t + .00256 * _cos(125.04 - 1934.136 * t);
  final double y = math.pow(math.tan(_r(ob / 2)), 2).toDouble();
  final double eq =
      4 *
      180 /
      math.pi *
      (y * _sin(2 * l) -
          2 * e * _sin(m) +
          4 * e * y * _sin(m) * _cos(2 * l) -
          .5 * y * y * _sin(4 * l) -
          1.25 * e * e * _sin(2 * m));
  return (dec: math.asin(_sin(ob) * _sin(lam)) * 180 / math.pi, eq: eq);
}

class SunTimes {
  final DateTime? dawn, rise, set, dusk; // UTC; null in polar day or night
  final DateTime noon;
  const SunTimes(this.dawn, this.rise, this.noon, this.set, this.dusk);
}

/// Sun times for the calendar day [day] (its date is what counts).
SunTimes sunTimes(DateTime day, double lat, double lon) {
  final DateTime midnight = DateTime.utc(day.year, day.month, day.day);
  DateTime at(double minutes) =>
      midnight.add(Duration(seconds: (minutes * 60).round()));
  double noonMin = 720 - 4 * lon;
  noonMin -= _sun(_julian(at(noonMin))).eq;
  DateTime? cross(double zenith, int side) {
    double m = noonMin;
    for (int i = 0; i < 4; i++) {
      final ({double dec, double eq}) s = _sun(_julian(at(m)));
      final double c =
          _cos(zenith) / (_cos(lat) * _cos(s.dec)) -
          math.tan(_r(lat)) * math.tan(_r(s.dec));
      if (c.abs() > 1) return null;
      m = 720 - 4 * lon - s.eq + side * 4 * math.acos(c) * 180 / math.pi;
    }
    return at(m);
  }

  return SunTimes(
    cross(96, -1),
    cross(90.833, -1),
    at(noonMin),
    cross(90.833, 1),
    cross(96, 1),
  );
}

/// Fraction lit and age through the cycle (0 new, 0.5 full).
({double lit, double phase, String name}) moon(DateTime when) {
  final double t = (_julian(when) - 2451545) / 36525;
  final double d = 297.8501921 + 445267.1114034 * t;
  final double m = 357.5291092 + 35999.0502909 * t;
  final double n = 134.9633964 + 477198.8675055 * t;
  final double e =
      d +
      6.289 * _sin(n) -
      2.1 * _sin(m) +
      1.274 * _sin(2 * d - n) +
      .658 * _sin(2 * d) +
      .214 * _sin(2 * n) +
      .11 * _sin(d);
  final double p = (e % 360) / 360;
  const List<String> names = <String>[
    'New moon', 'Waxing crescent', 'First quarter', 'Waxing gibbous', //
    'Full moon', 'Waning gibbous', 'Last quarter', 'Waning crescent',
  ];
  // The four main phases are named for about a day either side.
  int i = 0;
  const double w = .034;
  if (p < w || p > 1 - w) {
    i = 0;
  } else if (p < .25 - w) {
    i = 1;
  } else if (p <= .25 + w) {
    i = 2;
  } else if (p < .5 - w) {
    i = 3;
  } else if (p <= .5 + w) {
    i = 4;
  } else if (p < .75 - w) {
    i = 5;
  } else if (p <= .75 + w) {
    i = 6;
  } else {
    i = 7;
  }
  return (lit: (1 - _cos(e)) / 2, phase: p, name: names[i]);
}

/// Next moment the moon reaches [target] of its cycle.
DateTime nextPhase(DateTime from, double target) {
  double gap(DateTime t) => (moon(t).phase - target + 1.5) % 1 - .5;
  DateTime a = from;
  for (int i = 0; i < 32 * 4; i++) {
    final DateTime b = a.add(const Duration(hours: 6));
    if (gap(a) < 0 && gap(b) >= 0) {
      DateTime lo = a, hi = b;
      while (hi.difference(lo).inMinutes > 1) {
        final DateTime mid = lo.add(hi.difference(lo) ~/ 2);
        gap(mid) < 0 ? lo = mid : hi = mid;
      }
      return hi;
    }
    a = b;
  }
  return a;
}
