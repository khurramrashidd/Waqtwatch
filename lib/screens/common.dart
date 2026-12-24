import 'dart:async';

import 'package:flutter/material.dart';

import '../kit/brand.dart';
import '../kit/store.dart';
import '../kit/widgets.dart';
import '../notify.dart';

/// Rebuilds every [ms] while [active].
class Live extends StatefulWidget {
  final int ms;
  final bool active;
  final WidgetBuilder builder;
  const Live({
    super.key,
    required this.builder,
    this.ms = 50,
    this.active = true,
  });
  @override
  State<Live> createState() => _LiveState();
}

class _LiveState extends State<Live> {
  Timer? _t;
  void _set() {
    _t?.cancel();
    _t = widget.active
        ? Timer.periodic(
            Duration(milliseconds: widget.ms),
            (_) => setState(() {}),
          )
        : null;
  }

  @override
  void initState() {
    super.initState();
    _set();
  }

  @override
  void didUpdateWidget(Live o) {
    super.didUpdateWidget(o);
    if (o.active != widget.active || o.ms != widget.ms) _set();
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// The logo's open ring as a dial, with whatever goes inside.
class Dial extends StatelessWidget {
  final double value;
  final Widget child;
  final double size, stroke;
  final Color? color;
  const Dial({
    super.key,
    required this.value,
    required this.child,
    this.size = 270,
    this.stroke = 11,
    this.color,
  });
  @override
  Widget build(BuildContext context) {
    final Brand b = Brand.of(context);
    return Center(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: OpenRing(
            value: value,
            width: stroke,
            track: b.line,
            color: color ?? Theme.of(context).colorScheme.primary,
            node: b.accent,
          ),
          child: Padding(
            padding: EdgeInsets.all(size * .15),
            child: Center(
              child: FittedBox(fit: BoxFit.scaleDown, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

const TextStyle kDigits = TextStyle(
  fontSize: 56,
  height: 1.1,
  fontWeight: FontWeight.w800,
  fontFeatures: kTabular,
);

class RoundButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool main;
  const RoundButton(
    this.label,
    this.icon,
    this.onTap, {
    super.key,
    this.main = false,
  });
  @override
  Widget build(BuildContext context) {
    final Brand b = Brand.of(context);
    final Color fg = main ? kInk : Theme.of(context).colorScheme.primary;
    final double d = main ? 76 : 58;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Opacity(
        opacity: onTap == null ? .35 : 1,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Material(
              color: main ? b.accent : b.soft,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap == null
                    ? null
                    : () {
                        tick();
                        onTap!();
                      },
                child: SizedBox(
                  width: d,
                  height: d,
                  child: Icon(icon, size: main ? 38 : 26, color: fg),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks for notification permission the first time something must ring.
Future<void> needRinging(BuildContext context) async {
  if (await Notify.allowed(ask: true) || !context.mounted) return;
  toast(
    context,
    'Allow notifications for WaqtWatch in phone settings, or it cannot ring',
  );
}
