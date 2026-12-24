// One layout for every "fill in, see the answer" tool: answers update as
// you type, inputs are remembered, and the result can be shared.
import 'package:flutter/material.dart';

import 'brand.dart';
import 'dates.dart';
import 'share_kit.dart';
import 'store.dart';
import 'widgets.dart';

enum FieldKind { number, signed, text, pick, date }

class Field {
  final String id, label;
  final String initial;
  final String? prefix, suffix;
  final FieldKind kind;
  final Map<String, String> options;

  /// Shown only when this says so (depends on the picks above it).
  final bool Function(FormValues v)? when;
  const Field(
    this.id,
    this.label,
    this.initial, {
    this.prefix,
    this.suffix,
    this.kind = FieldKind.number,
    this.options = const <String, String>{},
    this.when,
  });
}

class FormValues {
  final Map<String, String> raw;
  const FormValues(this.raw);
  String text(String id) => (raw[id] ?? '').trim();
  double number(String id) {
    final double? v = parseNum(text(id));
    if (v == null) throw const FormatException('Fill in every box');
    return v;
  }

  double positive(String id, String label) {
    final double v = number(id);
    if (v <= 0) throw FormatException('$label must be more than 0');
    return v;
  }

  DateTime date(String id) =>
      DateTime.tryParse(text(id)) ?? dateOnly(DateTime.now());
}

class FormResult {
  final List<ShareRow> rows;
  final List<String> steps;
  final Widget? extra;
  final String? note;
  const FormResult(
    this.rows, {
    this.steps = const <String>[],
    this.extra,
    this.note,
  });
}

class FormTool extends StatefulWidget {
  final String title;
  final String? help;
  final List<Field> fields;
  final FormResult Function(FormValues v) compute;

  /// Optional "use this" button, e.g. to drop the answer in a notebook.
  final String? useLabel;
  final void Function(BuildContext context, FormResult r)? onUse;
  const FormTool({
    super.key,
    required this.title,
    required this.fields,
    required this.compute,
    this.help,
    this.useLabel,
    this.onUse,
  });
  @override
  State<FormTool> createState() => _FormToolState();
}

class _FormToolState extends State<FormTool> {
  final Map<String, TextEditingController> _c =
      <String, TextEditingController>{};
  final Map<String, String> _v = <String, String>{};
  String get _saveKey => 'form.${widget.title}';

  @override
  void initState() {
    super.initState();
    final dynamic saved = Store.json(_saveKey, <String, dynamic>{});
    for (final Field f in widget.fields) {
      final dynamic s = saved is Map ? saved[f.id] : null;
      String v = s is String ? s : f.initial;
      if (f.kind == FieldKind.pick && !f.options.containsKey(v)) v = f.initial;
      if (f.kind == FieldKind.date && v.isEmpty) {
        v = dateOnly(DateTime.now()).toIso8601String();
      }
      _v[f.id] = v;
      if (f.kind.index < FieldKind.pick.index) {
        _c[f.id] = TextEditingController(text: v);
      }
    }
  }

  @override
  void dispose() {
    for (final TextEditingController c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _set(String id, String v) {
    setState(() => _v[id] = v);
    Store.putJson(_saveKey, _v);
  }

  Future<void> _pickDate(Field f) async {
    final DateTime? d = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_v[f.id]!) ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2150),
      helpText: f.label,
    );
    if (d != null) _set(f.id, d.toIso8601String());
  }

  Widget _field(Field f, FormValues v) {
    switch (f.kind) {
      case FieldKind.pick:
        if (f.options.length > 4 ||
            f.options.values.any((String s) => s.length > 17)) {
          return DropdownButtonFormField<String>(
            key: ValueKey<String>('f-${f.id}'),
            initialValue: _v[f.id],
            isExpanded: true,
            decoration: InputDecoration(labelText: f.label),
            items: <DropdownMenuItem<String>>[
              for (final MapEntry<String, String> o in f.options.entries)
                DropdownMenuItem<String>(value: o.key, child: Text(o.value)),
            ],
            onChanged: (String? x) => _set(f.id, x!),
          );
        }
        return Pick<String>(
          key: ValueKey<String>('f-${f.id}'),
          value: _v[f.id]!,
          options: f.options,
          onChanged: (String x) => _set(f.id, x),
        );
      case FieldKind.date:
        return InkWell(
          key: ValueKey<String>('f-${f.id}'),
          onTap: () => _pickDate(f),
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: f.label,
              suffixIcon: const Icon(Icons.calendar_today_outlined, size: 20),
            ),
            child: Text(
              fmtDate(v.date(f.id)),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
          ),
        );
      case FieldKind.text:
        return TextField(
          key: ValueKey<String>('f-${f.id}'),
          controller: _c[f.id],
          minLines: 1,
          maxLines: 4,
          autocorrect: false,
          enableSuggestions: false,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          decoration: InputDecoration(labelText: f.label),
          onChanged: (String x) => _set(f.id, x),
        );
      case FieldKind.number || FieldKind.signed:
        return NumField(
          _c[f.id]!,
          f.label,
          key: ValueKey<String>('f-${f.id}'),
          prefix: f.prefix,
          suffix: f.suffix,
          signed: f.kind == FieldKind.signed,
          onChanged: (String x) => _set(f.id, x),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final Brand b = Brand.of(context);
    final FormValues v = FormValues(_v);
    FormResult? r;
    String? problem;
    try {
      r = widget.compute(v);
    } on FormatException catch (e) {
      problem = e.message;
    } on Exception catch (e) {
      problem = '$e';
    }
    return ToolPage(
      title: widget.title,
      onShare: r == null
          ? null
          : () => showShare(
              context,
              ShareDoc(widget.title, <ShareRow>[
                for (final Field f in widget.fields)
                  if (f.when?.call(v) ?? true)
                    ShareRow(f.label, switch (f.kind) {
                      FieldKind.pick => f.options[_v[f.id]] ?? '',
                      FieldKind.date => fmtDate(v.date(f.id)),
                      _ =>
                        '${f.prefix ?? ''}${_v[f.id]}${f.suffix == null ? '' : ' ${f.suffix}'}',
                    }),
                for (int i = 0; i < r!.rows.length; i++)
                  ShareRow(
                    r.rows[i].label,
                    r.rows[i].value,
                    strong: r.rows[i].strong,
                    steps: i == r.rows.length - 1 ? r.steps : const <String>[],
                  ),
              ]),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (widget.help != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(
                widget.help!,
                style: TextStyle(fontSize: 15, color: b.muted),
              ),
            ),
          for (final Field f in widget.fields)
            if (f.when?.call(v) ?? true)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _field(f, v),
              ),
          const SizedBox(height: 6),
          if (problem != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                problem,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: b.muted,
                ),
              ),
            ),
          if (r != null) ...<Widget>[
            Panel(
              child: Column(
                children: <Widget>[
                  for (final ShareRow x in r.rows)
                    KeyValue(x.label, x.value, strong: x.strong),
                ],
              ),
            ),
            if (r.steps.isNotEmpty) ...<Widget>[
              const SectionTitle('Working'),
              Steps(r.steps),
            ],
            if (r.extra != null) r.extra!,
            if (r.note != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  r.note!,
                  style: TextStyle(fontSize: 13.5, color: b.muted),
                ),
              ),
            if (widget.onUse != null) ...<Widget>[
              const SizedBox(height: 18),
              OutlinedButton.icon(
                key: const Key('form-use'),
                onPressed: () => widget.onUse!(context, r!),
                icon: const Icon(Icons.playlist_add),
                label: Text(widget.useLabel ?? 'Use'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Working shown as a run of the circuit trace, one node per step.
class Steps extends StatelessWidget {
  final List<String> steps;
  const Steps(this.steps, {super.key});
  @override
  Widget build(BuildContext context) {
    final Brand b = Brand.of(context);
    return Column(
      children: <Widget>[
        for (int i = 0; i < steps.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SizedBox(
                  width: 28,
                  child: CustomPaint(
                    painter: _StepTrace(
                      i == 0,
                      i == steps.length - 1,
                      b.line,
                      i == steps.length - 1 ? b.accent : b.muted,
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: SelectableText(
                      steps[i],
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontFeatures: kTabular,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _StepTrace extends CustomPainter {
  final bool first, last;
  final Color line, node;
  const _StepTrace(this.first, this.last, this.line, this.node);
  @override
  void paint(Canvas canvas, Size s) {
    const double x = 9, y = 18;
    final Paint p = Paint()
      ..color = line
      ..strokeWidth = 2.2;
    canvas.drawLine(
      Offset(x, first ? y : 0),
      Offset(x, last ? y : s.height),
      p,
    );
    canvas.drawCircle(
      const Offset(x, y),
      last ? 5.5 : 4,
      Paint()..color = node,
    );
  }

  @override
  bool shouldRepaint(_StepTrace o) => o.node != node || o.last != last;
}
