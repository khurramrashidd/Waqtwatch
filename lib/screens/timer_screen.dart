import 'package:flutter/material.dart';

import '../engine/models.dart';
import '../kit/brand.dart';
import '../kit/dates.dart';
import '../kit/store.dart';
import '../kit/widgets.dart';
import '../state.dart';
import 'common.dart';

class TimerScreen extends StatelessWidget {
  const TimerScreen({super.key});
  static const List<(String, int)> _presets = <(String, int)>[
    ('1 min', 60),
    ('3 min', 180),
    ('5 min', 300),
    ('10 min', 600),
    ('15 min', 900),
    ('30 min', 1800),
    ('1 hour', 3600), //
  ];

  void _start(BuildContext context, int seconds, [String label = '']) {
    wq.newTimer(seconds * 1000, label);
    needRinging(context);
  }

  Future<void> _custom(BuildContext context) async {
    final (int, String)? r = await showModalBottomSheet<(int, String)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _CustomTimer(),
    );
    if (r != null && context.mounted) _start(context, r.$1, r.$2);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: wq,
    builder: (BuildContext context, _) => ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: <Widget>[
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: <Widget>[
            for (final (String n, int s) in _presets)
              ActionChip(
                label: Text(n),
                onPressed: () {
                  tick();
                  _start(context, s);
                },
              ),
          ],
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          key: const Key('custom-timer'),
          onPressed: () => _custom(context),
          icon: const Icon(Icons.more_time),
          label: const Text('Set a timer'),
        ),
        const SizedBox(height: 16),
        if (wq.timers.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 30),
            child: Empty(
              Icons.hourglass_empty,
              'Start as many as you need. They all run together.',
            ),
          ),
        for (final CountTimer t in wq.timers)
          Padding(
            key: ValueKey<int>(t.id),
            padding: const EdgeInsets.only(bottom: 10),
            child: _TimerCard(t),
          ),
      ],
    ),
  );
}

class _TimerCard extends StatelessWidget {
  final CountTimer t;
  const _TimerCard(this.t);
  @override
  Widget build(BuildContext context) {
    final Brand b = Brand.of(context);
    return Panel(
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      child: Live(
        active: t.running,
        ms: 200,
        builder: (BuildContext context) {
          final int now = nowMs(), left = t.remaining(now);
          final bool over = t.running && left <= 0;
          return Row(
            children: <Widget>[
              Dial(
                size: 92,
                stroke: 6,
                value: t.total == 0 ? 0 : (left / t.total).clamp(0, 1),
                child: InkResponse(
                  key: ValueKey<String>('timer-main-${t.id}'),
                  onTap: () {
                    tick();
                    if (over) {
                      t.reset();
                      wq.changedTimer(t);
                    } else {
                      wq.toggleTimer(t);
                    }
                  },
                  child: Icon(
                    over
                        ? Icons.stop
                        : (t.running ? Icons.pause : Icons.play_arrow),
                    size: 40,
                    semanticLabel: over
                        ? 'Stop'
                        : (t.running ? 'Pause' : 'Start'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        over
                            ? 'Time is up'
                            : clockText((left / 1000).ceil() * 1000),
                        style: const TextStyle(
                          fontSize: 34,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                          fontFeatures: kTabular,
                        ),
                      ),
                    ),
                    Text(
                      '${t.label.isEmpty ? '' : '${t.label}, '}${wordsFor(t.total ~/ 1000)}'
                      '${t.running && !over ? ', ends ${fmtTime(DateTime.fromMillisecondsSinceEpoch(t.ends!), h24: settings.use24h)}' : ''}',
                      style: TextStyle(fontSize: 14, color: b.muted),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'More',
                onSelected: (String v) async {
                  switch (v) {
                    case 'add':
                      t.add(60000, nowMs());
                      wq.changedTimer(t);
                    case 'reset':
                      t.reset();
                      wq.changedTimer(t);
                    case 'name':
                      final String? n = await askText(
                        context,
                        'Name this timer',
                        initial: t.label,
                        hint: 'Pasta',
                      );
                      if (n != null) {
                        t.label = n;
                        wq.changedTimer(t);
                      }
                    default:
                      wq.removeTimer(t);
                  }
                },
                itemBuilder: (_) => const <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    value: 'add',
                    child: Text('Add 1 minute'),
                  ),
                  PopupMenuItem<String>(value: 'reset', child: Text('Reset')),
                  PopupMenuItem<String>(value: 'name', child: Text('Name')),
                  PopupMenuItem<String>(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CustomTimer extends StatefulWidget {
  const _CustomTimer();
  @override
  State<_CustomTimer> createState() => _CustomTimerState();
}

class _CustomTimerState extends State<_CustomTimer> {
  final List<int> _v = <int>[0, 5, 0];
  final TextEditingController _l = TextEditingController();
  @override
  void dispose() {
    _l.dispose();
    super.dispose();
  }

  int get _total => _v[0] * 3600 + _v[1] * 60 + _v[2];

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
            Row(
              children: <Widget>[
                for (int i = 0; i < 3; i++)
                  Expanded(
                    child: Column(
                      children: <Widget>[
                        SizedBox(
                          height: 150,
                          child: ListWheelScrollView.useDelegate(
                            controller: FixedExtentScrollController(
                              initialItem: _v[i],
                            ),
                            itemExtent: 50,
                            diameterRatio: 1.6,
                            overAndUnderCenterOpacity: .3,
                            physics: const FixedExtentScrollPhysics(),
                            onSelectedItemChanged: (int n) {
                              tick();
                              setState(() => _v[i] = n);
                            },
                            childDelegate: ListWheelChildBuilderDelegate(
                              childCount: i == 0 ? 24 : 60,
                              builder: (_, int n) => Center(
                                child: Text(
                                  two(n),
                                  style: kDigits.copyWith(fontSize: 38),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Text(
                          const <String>['hours', 'minutes', 'seconds'][i],
                          style: TextStyle(color: Brand.of(context).muted),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _l,
              decoration: const InputDecoration(
                labelText: 'Label',
                hintText: 'Pasta',
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              key: const Key('start-timer'),
              onPressed: _total == 0
                  ? null
                  : () => Navigator.pop(context, (_total, _l.text.trim())),
              child: const Text('Start'),
            ),
          ],
        ),
      ),
    ),
  );
}
