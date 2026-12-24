import 'package:flutter/material.dart';

import '../engine/models.dart';
import '../kit/brand.dart';
import '../kit/dates.dart';
import '../kit/store.dart';
import '../kit/widgets.dart';
import '../state.dart';
import 'common.dart';

String _hm(int h, int m) =>
    fmtTime(DateTime(2000, 1, 1, h, m), h24: settings.use24h);

class AlarmScreen extends StatelessWidget {
  const AlarmScreen({super.key});

  Future<void> _edit(BuildContext context, [Alarm? a]) async {
    final DateTime n = DateTime.now().add(const Duration(minutes: 1));
    final TimeOfDay? t = a != null
        ? null
        : await showTimePicker(
            context: context,
            initialTime: TimeOfDay(hour: n.hour, minute: n.minute),
            builder: (BuildContext c, Widget? w) => MediaQuery(
              data: MediaQuery.of(
                c,
              ).copyWith(alwaysUse24HourFormat: settings.use24h),
              child: w!,
            ),
          );
    if (!context.mounted || (a == null && t == null)) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AlarmSheet(
        a ?? Alarm(wq.freeAlarmId(), t!.hour, t.minute),
        isNew: a == null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: wq,
    builder: (BuildContext context, _) {
      final Brand b = Brand.of(context);
      final DateTime now = DateTime.now();
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: <Widget>[
          FilledButton.icon(
            key: const Key('add-alarm'),
            onPressed: () => _edit(context),
            icon: const Icon(Icons.add_alarm),
            label: const Text('New alarm'),
          ),
          const SizedBox(height: 14),
          if (wq.alarms.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: Empty(
                Icons.alarm,
                'No alarms yet. They ring even when the app is closed.',
              ),
            ),
          for (final Alarm a in wq.alarms)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                onTap: () => _edit(context, a),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            _hm(a.hour, a.minute),
                            style: TextStyle(
                              fontSize: 31,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                              fontFeatures: kTabular,
                              color: a.on ? null : b.muted,
                            ),
                          ),
                          Text(
                            '${a.label.isEmpty ? '' : '${a.label}, '}${daysText(a.days)}',
                            style: TextStyle(fontSize: 15, color: b.muted),
                          ),
                          if (a.next(now) != null)
                            Text(
                              'Rings ${untilText(a.next(now)!, now)}',
                              style: TextStyle(
                                fontSize: 14,
                                color: b.accentText,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Switch(
                      value: a.on,
                      onChanged: (bool v) {
                        tick();
                        a.on = v;
                        wq.saveAlarm(a);
                        if (v) needRinging(context);
                      },
                    ),
                  ],
                ),
              ),
            ),
          if (wq.alarms.isNotEmpty)
            Text(
              'Some phones stop alarms to save battery. If one is ever late, set battery use for WaqtWatch to unrestricted in phone settings.',
              style: TextStyle(fontSize: 13, color: b.muted),
            ),
        ],
      );
    },
  );
}

class _AlarmSheet extends StatefulWidget {
  final Alarm a;
  final bool isNew;
  const _AlarmSheet(this.a, {required this.isNew});
  @override
  State<_AlarmSheet> createState() => _AlarmSheetState();
}

class _AlarmSheetState extends State<_AlarmSheet> {
  late int _h = widget.a.hour, _m = widget.a.minute;
  late final Set<int> _days = <int>{...widget.a.days};
  late final TextEditingController _l = TextEditingController(
    text: widget.a.label,
  );

  @override
  void dispose() {
    _l.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Brand b = Brand.of(context);
    final ColorScheme cs = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              InkWell(
                onTap: () async {
                  final TimeOfDay? t = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(hour: _h, minute: _m),
                  );
                  if (t != null) {
                    setState(() {
                      _h = t.hour;
                      _m = t.minute;
                    });
                  }
                },
                child: Row(
                  children: <Widget>[
                    Text(
                      _hm(_h, _m),
                      style: const TextStyle(
                        fontSize: 44,
                        fontWeight: FontWeight.w800,
                        fontFeatures: kTabular,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Icon(Icons.edit_outlined, color: b.muted),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _l,
                decoration: const InputDecoration(
                  labelText: 'Label',
                  hintText: 'Wake up',
                ),
              ),
              const SectionTitle('Repeat'),
              Row(
                children: <Widget>[
                  for (int d = 1; d <= 7; d++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Semantics(
                          label: kDays[d - 1],
                          selected: _days.contains(d),
                          child: InkWell(
                            key: ValueKey<String>('day-$d'),
                            borderRadius: BorderRadius.circular(8),
                            onTap: () {
                              tick();
                              setState(
                                () => _days.contains(d)
                                    ? _days.remove(d)
                                    : _days.add(d),
                              );
                            },
                            child: Container(
                              height: 44,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _days.contains(d) ? cs.primary : b.soft,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: ExcludeSemantics(
                                child: Text(
                                  'MTWTFSS'[d - 1],
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: _days.contains(d)
                                        ? cs.onPrimary
                                        : null,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                daysText(_days),
                style: TextStyle(fontSize: 15, color: b.muted),
              ),
              const SizedBox(height: 18),
              Row(
                children: <Widget>[
                  if (!widget.isNew) ...<Widget>[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          wq.removeAlarm(widget.a);
                          Navigator.pop(context);
                        },
                        child: const Text('Delete'),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: FilledButton(
                      key: const Key('save-alarm'),
                      onPressed: () async {
                        final Alarm a = widget.a
                          ..hour = _h
                          ..minute = _m
                          ..label = _l.text.trim()
                          ..days = _days
                          ..on = true;
                        wq.saveAlarm(a);
                        final BuildContext page = Navigator.of(context).context;
                        Navigator.pop(context);
                        toast(
                          page,
                          'Rings ${untilText(a.next(DateTime.now())!, DateTime.now())}',
                        );
                        await needRinging(page);
                      },
                      child: const Text('Save alarm'),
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
}
