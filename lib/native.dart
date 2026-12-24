// Small bridge to Android (see MainActivity.kt): zone name, speech, beeps,
// keep the screen on, and refreshing the home-screen widget.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class Native {
  static const MethodChannel _c = MethodChannel(
    'com.ibtidaatech.waqtwatch/native',
  );

  static Future<T?> _call<T>(String m, [Object? a]) async {
    if (kIsWeb) return null;
    try {
      return await _c.invokeMethod<T>(m, a);
    } catch (_) {
      return null; // the app works without these extras
    }
  }

  static Future<String?> zone() => _call<String>('zone');
  static void speak(String text) => _call<void>('speak', text);
  static void beep({bool high = false}) => _call<void>('beep', high);
  static void keepOn(bool on) => _call<void>('keepOn', on);
  static void updateWidget() => _call<void>('updateWidget');
}
