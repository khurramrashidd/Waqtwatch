// Focus, intervals, countdown days and the game clock.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/models.dart';
import '../kit/brand.dart';
import '../kit/dates.dart';
import '../kit/share_kit.dart';
import '../kit/store.dart';
import '../kit/widgets.dart';
import '../native.dart';
import '../state.dart';
import 'clock_screen.dart';
import 'common.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final Brand b = Brand.of(context);
    Widget t(IconData i, String n, String d, Widget Function() w) => ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Icon(i),
      title: Text(
        n,
        style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(d, style: TextStyle(color: b.muted)),
      trailing: Icon(Icons.chevron_right, color: b.muted),
      onTap: () => push(context, w()),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: <Widget>[
        Panel(
          padding: EdgeInsets.zero,
          child: Column(
            children: <Widget>[
              t(
                Icons.self_improvement,
                'Focus',
                'Study in rounds with breaks',
                () => const FocusScreen(),
              ),
              t(
                Icons.fitness_center,
                'Intervals',
                'Tabata, HIIT and your own',
                () => const IntervalScreen(),
              ),
              t(
                Icons.event_outlined,
                'Countdown days',
                'Exams, birthdays, trips',
                () => const EventsScreen(),
              ),
              t(
                Icons.groups_outlined,
                'Find a time to meet',
                'Compare cities hour by hour',
                () => const PlannerScreen(),
              ),
              t(
                Icons.wb_twilight,
                'Sun and moon',
                'Sunrise, sunset and phase',
                () => const SkyScreen(),
              ),
              t(
                Icons.extension_outlined,
                'Game clock',
                'Two players, chess or any game',
                () => const ChessScreen(),
              ),
              t(
                Icons.fullscreen,
                'Desk clock',
                'Big time, screen stays on',
                () => const DeskClock(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Stepper extends StatelessWidget {
  final String label;
  final int value, min, max, step;
  final String unit;
  final ValueChanged<int> onChanged;
  const _Stepper(
    this.label,
    this.value,
    this.onChanged, {
    this.min = 1,
    this.max = 180,
    this.step = 1,
    this.unit = '',
  });
  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      Expanded(child: Text(label, style: const TextStyle(fontSize: 16))),
      IconButton(
        tooltip: 'Less $label',
        onPressed: value - step < min ? null : () => onChanged(value - step),
        icon: const Icon(Icons.remove),
      ),
      ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 64),
        child: Text(
          '$value$unit',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            fontFeatures: kTabular,
          ),
        ),
      ),
      IconButton(
        tooltip: 'More $label',
        onPressed: value + step > max ? null : () => onChanged(value + step),
        icon: const Icon(Icons.add),
      ),
    ],
  );
}

// ------------------------------------------------------------------ focus

class FocusScreen extends StatelessWidget {
  const FocusScreen({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: wq,
    builder: (BuildContext context, _) {
      final Brand b = Brand.of(context);
      final DateTime now = DateTime.now();
      final List<DateTime> week = <DateTime>[
        for (int i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i),
      ];
      final List<int> mins = <int>[
        for (final DateTime d in week) wq.focusLog[wq.dayKey(d)] ?? 0,
      ];
      final int top = math.max(mins.reduce(math.max), 1);
      return ToolPage(
        title: 'Focus',
        onShare: () => showShare(
          context,
          ShareDoc('Focus this week', <ShareRow>[
            for (int i = 0; i < 7; i++)
              ShareRow(kDays[week[i].weekday - 1], wordsFor(mins[i] * 60)),
            ShareRow(
              'Total',
              wordsFor(mins.reduce((int a, int b) => a + b) * 60),
              strong: true,
            ),
          ]),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Live(
              active: wq.focus.running,
              ms: 250,
              builder: (BuildContext context) {
                final int left = wq.focus.remaining(nowMs());
                return Dial(
                  value: (left / wq.focus.total).clamp(0, 1),
                  child: Column(
                    children: <Widget>[
                      Text(
                        wq.focusName,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: b.accentText,
                        ),
                      ),
                      Text(
                        clockText((left / 1000).ceil() * 1000),
                        style: kDigits.copyWith(fontSize: 64),
                      ),
                      Text(
                        'Round ${wq.focusRound} of ${wq.focusRounds}',
                        style: TextStyle(fontSize: 16, color: b.muted),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: <Widget>[
                RoundButton('Restart', Icons.restart_alt, wq.resetFocus),
                RoundButton(
                  wq.focus.running ? 'Pause' : 'Start',
                  wq.focus.running ? Icons.pause : Icons.play_arrow,
                  () {
                    wq.toggleFocus();
                    if (wq.focus.running) needRinging(context);
                  },
                  main: true,
                ),
                RoundButton('Skip', Icons.skip_next_outlined, wq.skipFocus),
              ],
            ),
            const SectionTitle('Focus minutes, last 7 days'),
            Panel(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  for (int i = 0; i < 7; i++)
                    Expanded(
                      child: Column(
                        children: <Widget>[
                          Text(
                            mins[i] == 0 ? '' : '${mins[i]}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            height: 3 + 90 * mins[i] / top,
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            decoration: BoxDecoration(
                              color: mins[i] == 0
                                  ? b.line
                                  : i == 6
                                  ? b.accent
                                  : Theme.of(context).colorScheme.primary,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            day3(week[i]),
                            style: TextStyle(fontSize: 13, color: b.muted),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SectionTitle('Lengths'),
            _Stepper(
              'Focus',
              wq.focusMin,
              (int v) => wq.setFocus(work: v),
              min: 5,
              step: 5,
              unit: ' min',
            ),
            _Stepper(
              'Short break',
              wq.shortMin,
              (int v) => wq.setFocus(short: v),
              max: 60,
              unit: ' min',
            ),
            _Stepper(
              'Long break',
              wq.longMin,
              (int v) => wq.setFocus(long: v),
              min: 5,
              max: 90,
              step: 5,
              unit: ' min',
            ),
            _Stepper(
              'Rounds',
              wq.focusRounds,
              (int v) => wq.setFocus(rounds: v),
              min: 2,
              max: 10,
            ),
          ],
        ),
      );
    },
  );
}

// -------------------------------------------------------------- intervals

class IntervalScreen extends StatefulWidget {
  const IntervalScreen({super.key});
  @override
  State<IntervalScreen> createState() => _IntervalScreenState();
}

class _IntervalScreenState extends State<IntervalScreen> {
  static const Map<String, IntervalPlan> _plans = <String, IntervalPlan>{
    'Tabata': IntervalPlan('Tabata', 10, 20, 10, 8),
    'HIIT': IntervalPlan('HIIT', 10, 40, 20, 10),
    'Stretch': IntervalPlan('Stretch', 5, 30, 5, 10),
  };
  IntervalPlan _p = _plans['Tabata']!;
  final StopWatchItem _w = StopWatchItem(0, '');
  String _last = '';
  int _beeped = -1;

  @override
  void initState() {
    super.initState();
    final dynamic j = Store.json('interval', null);
    if (j is List && j.length == 4) {
      final List<int> v = j.cast<int>();
      _p = IntervalPlan('Mine', v[0], v[1], v[2], v[3]);
    }
  }

  @override
  void dispose() {
    Native.keepOn(false);
    super.dispose();
  }

  void _set(int prep, int work, int rest, int rounds) {
    setState(() => _p = IntervalPlan('Mine', prep, work, rest, rounds));
    Store.putJson('interval', <int>[prep, work, rest, rounds]);
  }

  void _toggle() {
    setState(() => _w.toggle(nowMs()));
    Native.keepOn(_w.running);
  }

  void _reset() {
    setState(_w.reset);
    _last = '';
    Native.keepOn(false);
  }

  /// Sounds: a short pip for the last three seconds, a high one at a change.
  void _cues(({double left, int length, String phase, int round}) s) {
    final String id = '${s.phase}${s.round}';
    if (id != _last) {
      if (_last.isNotEmpty) {
        Native.beep(high: true);
        HapticFeedback.heavyImpact();
        if (wq.voice) Native.speak(s.phase);
      }
      _last = id;
      _beeped = -1;
    }
    final int left = s.left.ceil();
    if (left <= 3 && left > 0 && left != _beeped) {
      _beeped = left;
      Native.beep();
    }
    if (s.phase == 'Done' && _w.running) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _w.running) _toggle();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final Brand b = Brand.of(context);
    final bool idle = !_w.running && _w.done == 0;
    return ToolPage(
      title: 'Intervals',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Live(
            active: _w.running,
            ms: 100,
            builder: (BuildContext context) {
              final double e = _w.elapsed(nowMs()) / 1000;
              final ({double left, int length, String phase, int round}) s = _p
                  .at(e);
              if (_w.running) _cues(s);
              return Dial(
                value: s.length == 0 ? 0 : (s.left / s.length).clamp(0, 1),
                color: s.phase == 'Work' ? b.accentText : null,
                child: Column(
                  children: <Widget>[
                    Text(
                      s.phase,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: s.phase == 'Work' ? b.accentText : null,
                      ),
                    ),
                    Text(
                      s.phase == 'Done'
                          ? 'Well done'
                          : clockText(s.left.ceil() * 1000),
                      style: kDigits.copyWith(
                        fontSize: s.phase == 'Done' ? 40 : 64,
                      ),
                    ),
                    Text(
                      'Round ${s.round} of ${_p.rounds}',
                      style: TextStyle(fontSize: 16, color: b.muted),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: <Widget>[
              RoundButton('Reset', Icons.restart_alt, idle ? null : _reset),
              RoundButton(
                _w.running ? 'Pause' : 'Start',
                _w.running ? Icons.pause : Icons.play_arrow,
                () {
                  if (!_w.running && _w.done >= _p.total * 1000) _reset();
                  _toggle();
                },
                main: true,
              ),
              const SizedBox(width: 58),
            ],
          ),
          if (idle) ...<Widget>[
            const SectionTitle('Workout'),
            Pick<String>(
              value: _p.name,
              options: const <String, String>{
                'Tabata': 'Tabata',
                'HIIT': 'HIIT',
                'Stretch': 'Stretch',
                'Mine': 'Mine',
              },
              onChanged: (String n) => setState(() {
                _p =
                    _plans[n] ??
                    IntervalPlan(
                      'Mine',
                      _p.prepare,
                      _p.work,
                      _p.rest,
                      _p.rounds,
                    );
              }),
            ),
            const SizedBox(height: 10),
            _Stepper(
              'Get ready',
              _p.prepare,
              (int v) => _set(v, _p.work, _p.rest, _p.rounds),
              min: 5,
              max: 60,
              step: 5,
              unit: ' s',
            ),
            _Stepper(
              'Work',
              _p.work,
              (int v) => _set(_p.prepare, v, _p.rest, _p.rounds),
              min: 5,
              max: 600,
              step: 5,
              unit: ' s',
            ),
            _Stepper(
              'Rest',
              _p.rest,
              (int v) => _set(_p.prepare, _p.work, v, _p.rounds),
              min: 5,
              max: 600,
              step: 5,
              unit: ' s',
            ),
            _Stepper(
              'Rounds',
              _p.rounds,
              (int v) => _set(_p.prepare, _p.work, _p.rest, v),
              max: 50,
            ),
            KeyValue('Whole workout', wordsFor(_p.total)),
          ],
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- events

class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key});

  Future<void> _edit(BuildContext context, [EventItem? e]) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _EventSheet(e),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: wq,
    builder: (BuildContext context, _) {
      final Brand b = Brand.of(context);
      final DateTime now = DateTime.now();
      return ToolPage(
        title: 'Countdown days',
        onShare: wq.events.isEmpty
            ? null
            : () => showShare(
                context,
                ShareDoc('Countdown days', <ShareRow>[
                  for (final EventItem e in wq.events)
                    ShareRow(
                      '${e.name}, ${fmtDate(e.when(now))}',
                      dayCount(e.when(now), now),
                    ),
                ]),
              ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            FilledButton.icon(
              key: const Key('add-event'),
              onPressed: () => _edit(context),
              icon: const Icon(Icons.add),
              label: const Text('Add a day'),
            ),
            const SizedBox(height: 14),
            if (wq.events.isEmpty)
              const Empty(
                Icons.event_outlined,
                'Add an exam, birthday or trip. The nearest one also shows on the home-screen widget.',
              ),
            for (final EventItem e in wq.events)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Panel(
                  onTap: () => _edit(context, e),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              e.name,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${fmtLongDate(e.when(now))}${e.yearly ? ', every year' : ''}',
                              style: TextStyle(color: b.muted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        dayCount(e.when(now), now),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: b.accentText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _EventSheet extends StatefulWidget {
  final EventItem? e;
  const _EventSheet(this.e);
  @override
  State<_EventSheet> createState() => _EventSheetState();
}

class _EventSheetState extends State<_EventSheet> {
  late final TextEditingController _n = TextEditingController(
    text: widget.e?.name ?? '',
  );
  late DateTime _d = widget.e == null
      ? dateOnly(DateTime.now()).add(const Duration(days: 7))
      : DateTime.fromMillisecondsSinceEpoch(widget.e!.at);
  late bool _y = widget.e?.yearly ?? false, _r = widget.e?.remind ?? true;
  @override
  void dispose() {
    _n.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextField(
              key: const Key('event-name'),
              controller: _n,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'What is it?',
                hintText: 'Final exam',
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                final DateTime? d = await showDatePicker(
                  context: context,
                  initialDate: _d,
                  firstDate: DateTime(1900),
                  lastDate: DateTime(2150),
                );
                if (d != null) setState(() => _d = d);
              },
              icon: const Icon(Icons.calendar_today_outlined, size: 19),
              label: Text(fmtLongDate(_d)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Every year'),
              value: _y,
              onChanged: (bool v) => setState(() => _y = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Remind me at 8 that morning'),
              value: _r,
              onChanged: (bool v) => setState(() => _r = v),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                if (widget.e != null) ...<Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        wq.removeEvent(widget.e!);
                        Navigator.pop(context);
                      },
                      child: const Text('Delete'),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton(
                    key: const Key('save-event'),
                    onPressed: () {
                      final String n = _n.text.trim().isEmpty
                          ? 'My day'
                          : _n.text.trim();
                      final EventItem e =
                          widget.e ??
                          EventItem(
                            1 +
                                wq.events.fold(
                                  0,
                                  (int a, EventItem x) => math.max(a, x.id),
                                ),
                            n,
                            0,
                          );
                      e
                        ..name = n
                        ..at = _d.millisecondsSinceEpoch
                        ..yearly = _y
                        ..remind = _r;
                      if (widget.e == null) wq.events.add(e);
                      wq.saveEvents(e);
                      final BuildContext page = Navigator.of(context).context;
                      Navigator.pop(context);
                      if (_r) needRinging(page);
                    },
                    child: const Text('Save'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

// ------------------------------------------------------------- game clock

class ChessScreen extends StatefulWidget {
  const ChessScreen({super.key});
  @override
  State<ChessScreen> createState() => _ChessScreenState();
}

class _ChessScreenState extends State<ChessScreen> {
  int _min = Store.integer('ch.m') ?? 10, _bonus = Store.integer('ch.b') ?? 0;
  ChessClock? _c;

  @override
  void dispose() {
    Native.keepOn(false);
    super.dispose();
  }

  Widget _side(int i, ChessClock c, int now) {
    final Brand b = Brand.of(context);
    final bool mine = c.turn == i && c.since != null, lost = c.loser(now) == i;
    final int t = c.time(i, now);
    return Expanded(
      child: Material(
        color: lost
            ? const Color(0xFFB3261E)
            : mine
            ? b.accent
            : b.soft,
        child: InkWell(
          key: ValueKey<String>('side-$i'),
          onTap: () {
            HapticFeedback.mediumImpact();
            setState(() => c.tap(i, nowMs()));
          },
          child: RotatedBox(
            quarterTurns: i == 0 ? 2 : 0,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    t < 20000
                        ? '${(t / 1000).toStringAsFixed(1)} s'
                        : clockText((t / 1000).ceil() * 1000),
                    style: kDigits.copyWith(
                      fontSize: 76,
                      color: lost
                          ? Colors.white
                          : mine
                          ? kInk
                          : null,
                    ),
                  ),
                  Text(
                    lost
                        ? 'Out of time'
                        : c.turn == null
                        ? 'Tap when you have moved'
                        : '${c.moves[i]} moves',
                    style: TextStyle(
                      fontSize: 17,
                      color: lost
                          ? Colors.white
                          : mine
                          ? kInk
                          : b.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ChessClock? c = _c;
    if (c == null) {
      return ToolPage(
        title: 'Game clock',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _Stepper(
              'Minutes each',
              _min,
              (int v) => setState(() => _min = v),
              unit: ' min',
            ),
            _Stepper(
              'Bonus per move',
              _bonus,
              (int v) => setState(() => _bonus = v),
              min: 0,
              max: 60,
              unit: ' s',
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              children: <Widget>[
                for (final (String n, int m, int s)
                    in const <(String, int, int)>[
                      ('Bullet 1+0', 1, 0),
                      ('Blitz 3+2', 3, 2),
                      ('Blitz 5+0', 5, 0),
                      ('Rapid 10+0', 10, 0),
                      ('Rapid 15+10', 15, 10),
                    ])
                  ActionChip(
                    label: Text(n),
                    onPressed: () => setState(() {
                      _min = m;
                      _bonus = s;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('game-start'),
              onPressed: () {
                Store.put('ch.m', _min);
                Store.put('ch.b', _bonus);
                Native.keepOn(true);
                setState(() => _c = ChessClock(_min * 60000, _bonus * 1000));
              },
              child: const Text('Set up the board'),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Live(
          ms: 80,
          builder: (BuildContext context) {
            final int now = nowMs();
            return Column(
              children: <Widget>[
                _side(0, c, now),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: <Widget>[
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => setState(() => _c = null),
                        icon: const Icon(Icons.close),
                      ),
                      IconButton.filled(
                        tooltip: 'Pause',
                        onPressed: c.turn == null
                            ? null
                            : () => setState(() => c.pause(nowMs())),
                        icon: Icon(
                          c.since == null && c.turn != null
                              ? Icons.play_arrow
                              : Icons.pause,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Restart',
                        onPressed: () =>
                            setState(() => _c = ChessClock(c.start, c.bonus)),
                        icon: const Icon(Icons.restart_alt),
                      ),
                    ],
                  ),
                ),
                _side(1, c, now),
              ],
            );
          },
        ),
      ),
    );
  }
}
