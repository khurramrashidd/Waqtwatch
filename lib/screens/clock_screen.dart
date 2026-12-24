import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:timezone/timezone.dart' as tz;

import '../engine/models.dart';
import '../engine/sky.dart';
import '../engine/zones.dart';
import '../kit/brand.dart';
import '../kit/dates.dart';
import '../kit/share_kit.dart';
import '../kit/store.dart';
import '../kit/weather.dart';
import '../kit/widgets.dart';
import '../native.dart';
import '../state.dart';
import 'common.dart';

class ClockScreen extends StatelessWidget {
  final void Function(int tab) goTab;
  const ClockScreen({super.key, required this.goTab});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge(<Listenable>[wq, weather]),
    builder: (BuildContext context, _) {
      final Brand b = Brand.of(context);
      final Alarm? a = wq.nextAlarm;
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: <Widget>[
          Live(
            ms: 250,
            builder: (BuildContext context) {
              final DateTime n = DateTime.now();
              final String t = fmtTime(n, h24: settings.use24h);
              return Dial(
                value: (n.second + n.millisecond / 1000) / 60,
                child: Column(
                  children: <Widget>[
                    Text(
                      settings.weatherOn &&
                              (weather.now?.place.isNotEmpty ?? false)
                          ? weather.now!.place
                          : hereName(),
                      style: TextStyle(
                        fontSize: 17,
                        color: b.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      t.split(' ').first,
                      key: const Key('big-clock'),
                      style: kDigits.copyWith(fontSize: 66),
                    ),
                    Text(
                      settings.use24h
                          ? offsetText(n.timeZoneOffset)
                          : '${t.split(' ').last}   ${offsetText(n.timeZoneOffset)}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 6),
          if (a != null)
            Center(
              child: TextButton.icon(
                onPressed: () => goTab(1),
                icon: const Icon(Icons.alarm, size: 20),
                label: Text(
                  '${a.label.isEmpty ? 'Alarm' : a.label} ${untilText(a.next(DateTime.now())!, DateTime.now())}',
                ),
              ),
            ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => push(context, const DeskClock()),
                  icon: const Icon(Icons.fullscreen),
                  label: const Text('Desk clock'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => push(context, const SkyScreen()),
                  icon: const Icon(Icons.wb_twilight),
                  label: const Text('Sun, moon'),
                ),
              ),
            ],
          ),
          SectionTitle(
            'World clock',
            trailing: TextButton.icon(
              key: const Key('add-clock'),
              onPressed: () async {
                final Place? p = await pickPlace(context);
                if (p != null && !wq.clocks.contains(p)) {
                  wq.clocks.add(p);
                  wq.saveClocks();
                }
              },
              icon: const Icon(Icons.add),
              label: const Text('Add city'),
            ),
          ),
          if (wq.clocks.isEmpty)
            Text(
              'Add a city to see its time here.',
              style: TextStyle(fontSize: 15, color: b.muted),
            ),
          Live(
            ms: 1000,
            builder: (BuildContext context) => Column(
              children: <Widget>[
                for (final Place p in wq.clocks)
                  Dismissible(
                    key: ValueKey<Place>(p),
                    background: const SizedBox.shrink(),
                    onDismissed: (_) {
                      final int i = wq.clocks.indexOf(p);
                      wq.clocks.remove(p);
                      wq.saveClocks();
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            content: Text('Removed ${p.name}'),
                            action: SnackBarAction(
                              label: 'Undo',
                              onPressed: () {
                                wq.clocks.insert(
                                  math.min(i, wq.clocks.length),
                                  p,
                                );
                                wq.saveClocks();
                              },
                            ),
                          ),
                        );
                    },
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: CityRow(p),
                    ),
                  ),
              ],
            ),
          ),
          if (wq.clocks.isNotEmpty) ...<Widget>[
            Text(
              'Swipe a city away to remove it.',
              style: TextStyle(fontSize: 13, color: b.muted),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('planner'),
              onPressed: () => push(context, const PlannerScreen()),
              icon: const Icon(Icons.groups_outlined),
              label: const Text('Find a time to meet'),
            ),
          ],
        ],
      );
    },
  );
}

class CityRow extends StatelessWidget {
  final Place p;
  final DateTime? at;
  const CityRow(this.p, {super.key, this.at});
  @override
  Widget build(BuildContext context) {
    final Brand b = Brand.of(context);
    final DateTime here = at ?? DateTime.now();
    final tz.TZDateTime t = tz.TZDateTime.from(here, p.location);
    final tz.TZDateTime l = tz.TZDateTime.from(here, tz.local);
    final int dd = DateTime.utc(
      t.year,
      t.month,
      t.day,
    ).difference(DateTime.utc(l.year, l.month, l.day)).inDays;
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: <Widget>[
          Icon(
            t.hour >= 6 && t.hour < 18
                ? Icons.wb_sunny_outlined
                : Icons.nightlight_outlined,
            size: 22,
            color: b.accentText,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  p.name,
                  style: const TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${dd == 0
                      ? 'Today'
                      : dd > 0
                      ? 'Tomorrow'
                      : 'Yesterday'}, ${gapText(t.timeZoneOffset, l.timeZoneOffset)}',
                  style: TextStyle(fontSize: 14, color: b.muted),
                ),
              ],
            ),
          ),
          Text(
            fmtTime(t, h24: settings.use24h),
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              fontFeatures: kTabular,
            ),
          ),
        ],
      ),
    );
  }
}

Future<Place?> pickPlace(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<Place>(builder: (_) => const _PlacePicker()));

class _PlacePicker extends StatefulWidget {
  const _PlacePicker();
  @override
  State<_PlacePicker> createState() => _PlacePickerState();
}

class _PlacePickerState extends State<_PlacePicker> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final String q = _q.trim().toLowerCase();
    final List<Place> hit = <Place>[
      for (final Place p in allPlaces)
        if (q.isEmpty ||
            '${p.name} ${p.zone.replaceAll('_', ' ')}'.toLowerCase().contains(
              q,
            ))
          p,
    ];
    final DateTime now = DateTime.now();
    return ToolPage(
      title: 'Add city',
      scroll: false,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              key: const Key('city-search'),
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'City or time zone',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (String v) => setState(() => _q = v),
            ),
          ),
          Expanded(
            child: hit.isEmpty
                ? const Empty(
                    Icons.search_off,
                    'Not listed. Try the nearest big city.',
                  )
                : ListView.builder(
                    itemCount: hit.length,
                    itemBuilder: (BuildContext context, int i) {
                      final Place p = hit[i];
                      final tz.TZDateTime t = tz.TZDateTime.from(
                        now,
                        p.location,
                      );
                      return ListTile(
                        title: Text(
                          p.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${p.zone.replaceAll('_', ' ')}, ${offsetText(t.timeZoneOffset)}',
                        ),
                        trailing: Text(
                          fmtTime(t, h24: settings.use24h),
                          style: const TextStyle(
                            fontSize: 16,
                            fontFeatures: kTabular,
                          ),
                        ),
                        onTap: () => Navigator.pop(context, p),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------- meeting planner

class PlannerScreen extends StatefulWidget {
  const PlannerScreen({super.key});
  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
  DateTime _day = dateOnly(DateTime.now());
  double _h = 18; // hours after midnight, here

  DateTime get _at => DateTime(
    _day.year,
    _day.month,
    _day.day,
    _h.floor(),
    ((_h % 1) * 60).round(),
  );
  List<Place> get _all => <Place>[Place('Here', tz.local.name), ...wq.clocks];

  int _score(double h) {
    final DateTime t = DateTime(
      _day.year,
      _day.month,
      _day.day,
      h.floor(),
      ((h % 1) * 60).round(),
    );
    int least = 2, sum = 0;
    for (final Place p in _all) {
      final int c = comfort(tz.TZDateTime.from(t, p.location).hour);
      least = math.min(least, c);
      sum += c;
    }
    return least * 100 + sum;
  }

  @override
  Widget build(BuildContext context) {
    final Brand b = Brand.of(context);
    final ColorScheme cs = Theme.of(context).colorScheme;
    double best = 0;
    for (double h = 0; h < 24; h += .5) {
      if (_score(h) > _score(best)) best = h;
    }
    final int s = _score(_h) ~/ 100;
    return ToolPage(
      title: 'Find a time to meet',
      onShare: () => showShare(
        context,
        ShareDoc('Meeting time', <ShareRow>[
          for (final Place p in _all)
            () {
              final tz.TZDateTime t = tz.TZDateTime.from(_at, p.location);
              return ShareRow(
                p.name == 'Here' ? hereName() : p.name,
                '${fmtTime(t, h24: settings.use24h)}, ${day3(t)} ${t.day}',
              );
            }(),
        ]),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_today_outlined, size: 19),
                  label: Text(fmtDate(_day)),
                  onPressed: () async {
                    final DateTime? d = await showDatePicker(
                      context: context,
                      initialDate: _day,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (d != null) setState(() => _day = d);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('best-time'),
                  icon: const Icon(Icons.auto_awesome_outlined, size: 19),
                  label: const Text('Best time'),
                  onPressed: () => setState(() => _h = best),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            s == 2
                ? 'Office hours for everyone'
                : s == 1
                ? 'Everyone is awake'
                : 'Someone would be asleep',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          Slider(
            value: _h,
            max: 23.5,
            divisions: 47,
            label: fmtTime(_at, h24: settings.use24h),
            onChanged: (double v) => setState(() => _h = v),
          ),
          for (final Place p in _all)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  CityRow(
                    p.name == 'Here'
                        ? Place('${hereName()} (here)', p.zone)
                        : p,
                    at: _at,
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 22,
                    child: CustomPaint(
                      painter: _DayBar(
                        <int>[
                          for (int i = 0; i < 48; i++)
                            comfort(
                              tz.TZDateTime.from(
                                DateTime(
                                  _day.year,
                                  _day.month,
                                  _day.day,
                                  i ~/ 2,
                                  i.isOdd ? 30 : 0,
                                ),
                                p.location,
                              ).hour,
                            ),
                        ],
                        _h / 24,
                        <Color>[
                          b.line,
                          Color.lerp(b.line, cs.primary, .4)!,
                          cs.primary,
                        ],
                        b.accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Wrap(
            spacing: 18,
            runSpacing: 6,
            children: <Widget>[
              for (final (Color c, String t) in <(Color, String)>[
                (cs.primary, 'Office, 9 to 6'),
                (Color.lerp(b.line, cs.primary, .4)!, 'Awake, 7 to 10'),
                (b.line, 'Asleep'), //
              ])
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(width: 14, height: 14, color: c),
                    const SizedBox(width: 6),
                    Text(t, style: const TextStyle(fontSize: 14)),
                  ],
                ),
            ],
          ),
          if (wq.clocks.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: Text(
                'Add cities on the Clock page first.',
                style: TextStyle(fontSize: 16),
              ),
            ),
        ],
      ),
    );
  }
}

class _DayBar extends CustomPainter {
  final List<int> c;
  final double at;
  final List<Color> col;
  final Color mark;
  const _DayBar(this.c, this.at, this.col, this.mark);
  @override
  void paint(Canvas canvas, Size s) {
    final double w = s.width / c.length;
    for (int i = 0; i < c.length; i++) {
      canvas.drawRect(
        Rect.fromLTWH(i * w, 5, w + .6, s.height - 10),
        Paint()..color = col[c[i]],
      );
    }
    final double x = at * s.width;
    canvas.drawLine(
      Offset(x, 0),
      Offset(x, s.height),
      Paint()
        ..color = mark
        ..strokeWidth = 3.5,
    );
    canvas.drawCircle(Offset(x, 3), 5, Paint()..color = mark);
  }

  @override
  bool shouldRepaint(_DayBar o) => true;
}

// ------------------------------------------------------------ desk clock

class DeskClock extends StatefulWidget {
  const DeskClock({super.key});
  @override
  State<DeskClock> createState() => _DeskClockState();
}

class _DeskClockState extends State<DeskClock> {
  bool _dim = false;
  @override
  void initState() {
    super.initState();
    Native.keepOn(true);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  }

  @override
  void dispose() {
    Native.keepOn(false);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _dim = !_dim),
      child: Live(
        ms: 250,
        builder: (BuildContext context) {
          final DateTime n = DateTime.now();
          final List<String> t = fmtTime(n, h24: settings.use24h).split(' ');
          // Moves a little each minute so it does not mark the screen.
          final double a = n.minute / 60 * 2 * math.pi;
          final Color c = Colors.white.withValues(alpha: _dim ? .3 : 1);
          return Stack(
            children: <Widget>[
              Positioned.fill(
                child: Transform.translate(
                  offset: Offset(math.cos(a) * 8, math.sin(a) * 8),
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: FittedBox(
                      child: Column(
                        children: <Widget>[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: <Widget>[
                              Text(
                                t.first,
                                style: kDigits.copyWith(
                                  fontSize: 150,
                                  color: c,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                two(n.second),
                                style: kDigits.copyWith(
                                  fontSize: 50,
                                  color: appInfo.accent.withValues(
                                    alpha: _dim ? .35 : 1,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            '${t.length > 1 ? '${t.last}   ' : ''}${fmtLongDate(n)}',
                            style: TextStyle(
                              fontSize: 26,
                              color: c,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (!_dim)
                Positioned(
                  left: MediaQuery.viewPaddingOf(context).left + 8,
                  top: MediaQuery.viewPaddingOf(context).top + 8,
                  child: IconButton(
                    tooltip: 'Close',
                    icon: const Icon(
                      Icons.close,
                      color: Colors.white70,
                      size: 28,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

// ---------------------------------------------------------- sun and moon

const Map<String, (double, double)> _cities = <String, (double, double)>{
  'Mumbai': (19.08, 72.88),
  'Delhi': (28.61, 77.21),
  'Bengaluru': (12.97, 77.59),
  'Hyderabad': (17.39, 78.49), //
  'Chennai': (13.08, 80.27),
  'Kolkata': (22.57, 88.36),
  'Pune': (18.52, 73.86),
  'Ahmedabad': (23.02, 72.57),
  'Jaipur': (26.91, 75.79),
  'Lucknow': (26.85, 80.95),
  'Patna': (25.59, 85.14),
  'Bhopal': (23.26, 77.41),
  'Guwahati': (26.14, 91.74),
  'Srinagar': (34.08, 74.80),
  'Kochi': (9.93, 76.27),
};

class SkyScreen extends StatefulWidget {
  const SkyScreen({super.key});
  @override
  State<SkyScreen> createState() => _SkyScreenState();
}

class _SkyScreenState extends State<SkyScreen> {
  DateTime _d = dateOnly(DateTime.now());
  String? _city = Store.str('sky.city');

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: weather,
    builder: (BuildContext context, _) {
      final Brand b = Brand.of(context);
      final WeatherNow? w = weather.now;
      final bool own = _city == null && w != null;
      final String city = _city ?? 'Mumbai';
      final (double la, double lo) = own
          ? (w.lat, w.lon)
          : _cities[city] ?? _cities['Mumbai']!;
      final String place = own
          ? (w.place.isEmpty ? 'your area' : w.place)
          : city;
      final SunTimes s = sunTimes(_d, la, lo);
      final DateTime noon = DateTime(_d.year, _d.month, _d.day, 12);
      final DateTime now = DateTime.now();
      final ({double lit, String name, double phase}) m = moon(
        dateOnly(now) == _d ? now : noon,
      );
      String t(DateTime? x) => x == null
          ? 'none'
          : fmtTime(tz.TZDateTime.from(x, tz.local), h24: settings.use24h);
      final DateTime full = tz.TZDateTime.from(nextPhase(noon, .5), tz.local);
      final DateTime fresh = tz.TZDateTime.from(nextPhase(noon, 0), tz.local);
      final Duration? len = s.rise == null || s.set == null
          ? null
          : s.set!.difference(s.rise!);
      final double pos = len == null
          ? 0
          : now.toUtc().difference(s.rise!).inSeconds / len.inSeconds;
      final List<ShareRow> rows = <ShareRow>[
        ShareRow('First light', t(s.dawn)),
        ShareRow('Sunrise', t(s.rise), strong: true),
        ShareRow('Midday', t(s.noon)),
        ShareRow('Sunset', t(s.set), strong: true),
        ShareRow('Last light', t(s.dusk)),
        if (len != null)
          ShareRow('Daylight', '${len.inHours} h ${len.inMinutes % 60} min'),
      ];
      return ToolPage(
        title: 'Sun and moon',
        onShare: () => showShare(
          context,
          ShareDoc('Sun and moon in $place', <ShareRow>[
            ...rows,
            ShareRow('Moon', '${m.name}, ${(m.lit * 100).round()}% lit'),
          ], subtitle: fmtLongDate(_d)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            DropdownButtonFormField<String>(
              initialValue: own ? '' : city,
              decoration: const InputDecoration(labelText: 'Place'),
              items: <DropdownMenuItem<String>>[
                if (w != null)
                  DropdownMenuItem<String>(
                    value: '',
                    child: Text(
                      w.place.isEmpty ? 'My area' : '${w.place} (my area)',
                    ),
                  ),
                for (final String c in _cities.keys)
                  DropdownMenuItem<String>(value: c, child: Text(c)),
              ],
              onChanged: (String? c) => setState(() {
                _city = c == '' ? null : c;
                c == '' ? Store.remove('sky.city') : Store.put('sky.city', c!);
              }),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                IconButton(
                  tooltip: 'Day before',
                  onPressed: () => setState(
                    () => _d = DateTime(_d.year, _d.month, _d.day - 1),
                  ),
                  icon: const Icon(Icons.chevron_left),
                ),
                Text(
                  fmtLongDate(_d),
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                IconButton(
                  tooltip: 'Day after',
                  onPressed: () => setState(
                    () => _d = DateTime(_d.year, _d.month, _d.day + 1),
                  ),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            SizedBox(
              height: 130,
              child: CustomPaint(
                painter: _SunArc(
                  dateOnly(now) == _d && pos >= 0 && pos <= 1 ? pos : null,
                  b.line,
                  Theme.of(context).colorScheme.primary,
                  b.accent,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Panel(
              child: Column(
                children: <Widget>[
                  for (final ShareRow r in rows)
                    KeyValue(r.label, r.value, strong: r.strong),
                ],
              ),
            ),
            const SectionTitle('Moon'),
            Panel(
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 84,
                    height: 84,
                    child: CustomPaint(painter: _MoonPainter(m.phase)),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          m.name,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${(m.lit * 100).round()}% lit',
                          style: TextStyle(fontSize: 16, color: b.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            KeyValue('Next full moon', '${day3(full)}, ${fmtDate(full)}'),
            KeyValue('Next new moon', '${day3(fresh)}, ${fmtDate(fresh)}'),
            const SizedBox(height: 6),
            Text(
              'Worked out on your phone, right to about two minutes. Times are in ${hereName()} time.',
              style: TextStyle(fontSize: 13, color: b.muted),
            ),
          ],
        ),
      );
    },
  );
}

class _SunArc extends CustomPainter {
  final double? at;
  final Color track, line, sun;
  const _SunArc(this.at, this.track, this.line, this.sun);
  @override
  void paint(Canvas canvas, Size s) {
    final double base = s.height - 16,
        w = math.min(s.width * .8, 300),
        h = s.height - 40;
    final Rect r = Rect.fromLTWH((s.width - w) / 2, base - h, w, h * 2);
    final Paint p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = track;
    canvas.drawArc(r, math.pi, math.pi, false, p);
    canvas.drawLine(
      Offset(8, base),
      Offset(s.width - 8, base),
      p..strokeWidth = 1.6,
    );
    if (at != null) {
      canvas.drawArc(
        r,
        math.pi,
        math.pi * at!,
        false,
        p
          ..strokeWidth = 4
          ..color = line,
      );
      final double a = math.pi * (1 + at!);
      canvas.drawCircle(
        r.center + Offset(math.cos(a) * w / 2, math.sin(a) * h),
        11,
        Paint()..color = sun,
      );
    }
  }

  @override
  bool shouldRepaint(_SunArc o) => true;
}

class _MoonPainter extends CustomPainter {
  final double phase;
  const _MoonPainter(this.phase);
  @override
  void paint(Canvas canvas, Size s) {
    final double r = s.shortestSide / 2;
    final Offset c = s.center(Offset.zero);
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF26384C));
    // Lit half, then the curved edge between light and dark.
    final bool wax = phase < .5;
    final double k = math.cos(phase * 2 * math.pi); // 1 new, -1 full
    final Path p = Path()
      ..addArc(
        Rect.fromCircle(center: c, radius: r),
        wax ? -math.pi / 2 : math.pi / 2,
        math.pi,
      );
    final Rect oval = Rect.fromCenter(
      center: c,
      width: 2 * r * k.abs(),
      height: 2 * r,
    );
    final Path half = Path.combine(
      k > 0 ? PathOperation.difference : PathOperation.union,
      p..close(),
      Path()..addOval(oval),
    );
    canvas.drawPath(half, Paint()..color = const Color(0xFFF3EAD3));
  }

  @override
  bool shouldRepaint(_MoonPainter o) => o.phase != phase;
}
