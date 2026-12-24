// Local storage + app settings. Nothing here ever leaves the phone.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Store {
  static SharedPreferences? _p;
  static final Map<String, Object> _mem = <String, Object>{};

  static Future<void> init() async {
    try {
      _p = await SharedPreferences.getInstance();
    } catch (_) {
      _p = null; // keep working in memory
    }
  }

  static T? _get<T>(String k) {
    final Object? v = _p != null ? _p!.get(k) : _mem[k];
    return v is T ? v : null;
  }

  static String? str(String k) => _get<String>(k);
  static bool flag(String k, {bool or = false}) => _get<bool>(k) ?? or;
  static int? integer(String k) => _get<int>(k);

  static void put(String k, Object v) {
    if (_p == null) {
      _mem[k] = v;
      return;
    }
    switch (v) {
      case final String s:
        _p!.setString(k, s);
      case final bool b:
        _p!.setBool(k, b);
      case final int i:
        _p!.setInt(k, i);
      default:
        _p!.setString(k, jsonEncode(v));
    }
  }

  static void remove(String k) {
    _p?.remove(k);
    _mem.remove(k);
  }

  /// Decode a stored JSON value; returns [or] when missing or damaged.
  static dynamic json(String k, dynamic or) {
    final String? s = str(k);
    if (s == null) return or;
    try {
      return jsonDecode(s);
    } catch (_) {
      return or;
    }
  }

  static void putJson(String k, Object v) => put(k, jsonEncode(v));

  static Iterable<String> get keys => _p?.getKeys() ?? _mem.keys;

  /// Everything the user has saved, as text they can keep anywhere.
  static String exportAll(String app) => jsonEncode(<String, Object>{
    'app': app,
    'format': 1,
    'data': <String, Object?>{
      for (final String k in keys)
        if (!k.startsWith('cache.')) k: _get<Object>(k),
    },
  });

  /// Returns an error message, or null when the restore worked.
  static String? importAll(String app, String text) {
    try {
      final dynamic j = jsonDecode(text.trim());
      if (j is! Map || j['data'] is! Map) return 'This is not a backup file.';
      if (j['app'] != app) return 'This backup belongs to ${j['app']}.';
      (j['data'] as Map<dynamic, dynamic>).forEach((dynamic k, dynamic v) {
        if (k is String && (v is String || v is bool || v is int)) {
          put(k, v as Object);
        }
      });
      return null;
    } catch (_) {
      return 'The backup text is incomplete. Copy all of it and try again.';
    }
  }
}

class Settings extends ChangeNotifier {
  ThemeMode theme = ThemeMode.light; // light is the default, dark is a toggle
  bool haptics = true, use24h = false, fahrenheit = false, weatherOn = false;
  bool introDone = false;
  int textStep = 0; // 0 normal, 1 large, 2 extra large

  double get textScale => const <double>[1, 1.12, 1.25][textStep];

  void load() {
    theme = switch (Store.str('set.theme')) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
    haptics = Store.flag('set.haptics', or: true);
    use24h = Store.flag('set.24h');
    fahrenheit = Store.flag('set.f');
    weatherOn = Store.flag('set.weather');
    introDone = Store.flag('set.intro');
    textStep = (Store.integer('set.text') ?? 0).clamp(0, 2);
    notifyListeners();
  }

  void update(void Function(Settings s) change) {
    change(this);
    Store.put('set.theme', theme.name);
    Store.put('set.haptics', haptics);
    Store.put('set.24h', use24h);
    Store.put('set.f', fahrenheit);
    Store.put('set.weather', weatherOn);
    Store.put('set.intro', introDone);
    Store.put('set.text', textStep);
    notifyListeners();
  }

  void toggleDark(Brightness now) => update(
    (Settings s) =>
        s.theme = now == Brightness.dark ? ThemeMode.light : ThemeMode.dark,
  );
}

final Settings settings = Settings();

void tick() {
  if (settings.haptics) HapticFeedback.selectionClick();
}
