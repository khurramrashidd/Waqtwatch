import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/models.dart';
import '../kit/brand.dart';
import '../kit/dates.dart';
import '../kit/share_kit.dart';
import '../kit/store.dart';
import '../kit/widgets.dart';
import '../state.dart';
import 'common.dart';

List<ShareRow> _lapRows(List<int> laps, int total) => <ShareRow>[
  ShareRow('Total', clockText(total, cs: true), strong: true),
  for (final (int i, int l) in lapTimes(laps).indexed)
    ShareRow('Lap ${i + 1}', clockText(l, cs: true)),
];

class StopwatchScreen extends StatelessWidget {
  const StopwatchScreen({super.key});

  Future<void> _save(BuildContext context, StopWatchItem w) async {
    final int total = w.elapsed(nowMs());
    final String? n = await askText(
      context,
      'Name this session',
      initial: w.name,
      hint: 'Morning run',
    );
    if (n == null) return;
    wq.sessions.insert(
      0,
      Session(nowMs(), n.isEmpty ? w.name : n, '', total, <int>[...w.laps]),
    );
    wq.saveSessions();
    if (context.mounted) toast(context, 'Saved. Find it under Sessions.');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: wq,
    builder: (BuildContext context, _) {
      final StopWatchItem w = wq.current;
      final bool fresh = !w.running && w.done == 0;
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        children: <Widget>[
          SizedBox(
            height: 46 * MediaQuery.textScalerOf(context).scale(14) / 14,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: <Widget>[
                for (int i = 0; i < wq.watches.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      avatar: wq.watches[i].running
                          ? Icon(
                              Icons.play_arrow,
                              size: 18,
                              color: Brand.of(context).accentText,
                            )
                          : null,
                      label: Text(wq.watches[i].name),
                      selected: wq.current == wq.watches[i],
                      onSelected: (_) {
                        wq.watch = i;
                        wq.saveWatches();
                      },
                    ),
                  ),
                IconButton(
                  key: const Key('add-watch'),
                  tooltip: 'Add stopwatch',
                  onPressed: wq.addWatch,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Live(
            active: w.running,
            ms: 40,
            builder: (BuildContext context) {
              final int e = w.elapsed(nowMs());
              final String t = clockText(e, cs: true);
              final int last = w.laps.isEmpty ? 0 : w.laps.last;
              return Dial(
                value: e % 60000 / 60000,
                child: Column(
                  children: <Widget>[
                    Text.rich(
                      TextSpan(
                        children: <InlineSpan>[
                          TextSpan(text: t.substring(0, t.length - 3)),
                          TextSpan(
                            text: t.substring(t.length - 3),
                            style: const TextStyle(fontSize: 34),
                          ),
                        ],
                      ),
                      key: const Key('sw-time'),
                      style: kDigits,
                    ),
                    Text(
                      w.laps.isEmpty
                          ? w.name
                          : 'Lap ${w.laps.length + 1}   ${clockText(e - last, cs: true)}',
                      style: TextStyle(
                        fontSize: 17,
                        color: Brand.of(context).muted,
                        fontFeatures: kTabular,
                      ),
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
              RoundButton(
                w.running ? 'Lap' : 'Reset',
                w.running ? Icons.flag_outlined : Icons.restart_alt,
                fresh
                    ? null
                    : () {
                        w.running ? w.lap(nowMs()) : w.reset();
                        wq.saveWatches();
                      },
                key: const Key('sw-left'),
              ),
              RoundButton(
                w.running ? 'Pause' : 'Start',
                w.running ? Icons.pause : Icons.play_arrow,
                () {
                  w.toggle(nowMs());
                  wq.saveWatches();
                },
                main: true,
                key: const Key('sw-main'),
              ),
              RoundButton(
                'Save',
                Icons.bookmark_add_outlined,
                fresh ? null : () => _save(context, w),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              TextButton.icon(
                key: const Key('sessions'),
                onPressed: () => push(context, const SessionsScreen()),
                icon: const Icon(Icons.bookmarks_outlined, size: 20),
                label: const Text('Sessions'),
              ),
              TextButton.icon(
                onPressed: () async {
                  final String? n = await askText(
                    context,
                    'Rename stopwatch',
                    initial: w.name,
                  );
                  if (n != null && n.isNotEmpty) {
                    w.name = n;
                    wq.saveWatches();
                  }
                },
                icon: const Icon(Icons.edit_outlined, size: 20),
                label: const Text('Rename'),
              ),
              if (wq.watches.length > 1)
                TextButton.icon(
                  onPressed: () => wq.removeWatch(w),
                  icon: const Icon(Icons.delete_outline, size: 20),
                  label: const Text('Remove'),
                ),
            ],
          ),
          if (w.laps.isNotEmpty) ...<Widget>[
            SectionTitle(
              'Laps',
              trailing: IconButton(
                tooltip: 'Share laps',
                icon: const Icon(Icons.share_outlined, size: 20),
                onPressed: () => showShare(
                  context,
                  ShareDoc(w.name, _lapRows(w.laps, w.elapsed(nowMs()))),
                ),
              ),
            ),
            LapList(w.laps),
          ],
        ],
      );
    },
  );
}

/// Each lap as a bar, so the fast and slow ones stand out.
class LapList extends StatelessWidget {
  final List<int> totals;
  const LapList(this.totals, {super.key});
  @override
  Widget build(BuildContext context) {
    final Brand b = Brand.of(context);
    final List<int> l = lapTimes(totals);
    final int hi = l.reduce(math.max), lo = l.reduce(math.min);
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: <Widget>[
          for (int i = l.length - 1; i >= 0; i--)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 34,
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontSize: 15,
                        color: b.muted,
                        fontFeatures: kTabular,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: math.max(.02, l[i] / math.max(hi, 1)),
                        child: Container(
                          height: 12,
                          decoration: BoxDecoration(
                            color: l.length > 1 && l[i] == lo
                                ? b.accent
                                : Theme.of(context).colorScheme.primary
                                      .withValues(alpha: l[i] == hi ? 1 : .55),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Text(
                        clockText(l[i], cs: true),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          fontFeatures: kTabular,
                        ),
                      ),
                      if (l.length > 1 &&
                          (l[i] == lo || l[i] == hi) &&
                          lo != hi)
                        Text(
                          l[i] == lo ? 'Fastest' : 'Slowest',
                          style: TextStyle(fontSize: 12.5, color: b.muted),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          if (l.length > 1)
            KeyValue('Average', clockText(totals.last ~/ l.length, cs: true)),
        ],
      ),
    );
  }
}

class SessionsScreen extends StatelessWidget {
  const SessionsScreen({super.key});

  Future<void> _csv(BuildContext context, List<Session> s) async {
    try {
      await shareFile(
        utf8.encode('\uFEFF${sessionsCsv(s)}'),
        'waqtwatch-sessions.csv',
        'text/csv',
      );
    } catch (_) {
      if (context.mounted) toast(context, 'Could not share the file');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: wq,
    builder: (BuildContext context, _) => ToolPage(
      title: 'Sessions',
      actions: <Widget>[
        if (wq.sessions.isNotEmpty)
          IconButton(
            tooltip: 'Export all as CSV',
            icon: const Icon(Icons.table_view_outlined),
            onPressed: () => _csv(context, wq.sessions),
          ),
      ],
      child: wq.sessions.isEmpty
          ? const Empty(
              Icons.bookmarks_outlined,
              'Save a stopwatch run and it will appear here',
            )
          : Column(
              children: <Widget>[
                for (final Session s in wq.sessions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Panel(
                      onTap: () => push(context, _SessionPage(s)),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  s.name,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${fmtDate(DateTime.fromMillisecondsSinceEpoch(s.at))}${s.laps.isEmpty ? '' : ', ${s.laps.length} ${s.laps.length == 1 ? 'lap' : 'laps'}'}',
                                  style: TextStyle(
                                    color: Brand.of(context).muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            clockText(s.total, cs: true),
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              fontFeatures: kTabular,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    ),
  );
}

class _SessionPage extends StatelessWidget {
  final Session s;
  const _SessionPage(this.s);
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: wq,
    builder: (BuildContext context, _) => ToolPage(
      title: s.name,
      onShare: () => showShare(
        context,
        ShareDoc(s.name, <ShareRow>[
          ..._lapRows(s.laps, s.total),
          if (s.note.isNotEmpty) ShareRow(s.note, ''),
        ], subtitle: fmtLongDate(DateTime.fromMillisecondsSinceEpoch(s.at))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(clockText(s.total, cs: true), style: kDigits),
          const SizedBox(height: 14),
          Panel(
            onTap: () async {
              final String? n = await askText(
                context,
                'Note',
                initial: s.note,
                hint: 'How did it go?',
              );
              if (n != null) {
                s.note = n;
                wq.saveSessions();
              }
            },
            child: Row(
              children: <Widget>[
                const Icon(Icons.notes),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    s.note.isEmpty ? 'Add a note' : s.note,
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
          if (s.laps.isNotEmpty) ...<Widget>[
            const SectionTitle('Laps'),
            LapList(s.laps),
          ],
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () =>
                      const SessionsScreen()._csv(context, <Session>[s]),
                  icon: const Icon(Icons.table_view_outlined, size: 20),
                  label: const Text('CSV'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    tick();
                    wq.sessions.remove(s);
                    wq.saveSessions();
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.delete_outline, size: 20),
                  label: const Text('Delete'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
