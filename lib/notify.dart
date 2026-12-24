// Alarms and finished timers ring through Android's own scheduler, so they
// work with the app closed and without internet.
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'engine/models.dart';

@pragma('vm:entry-point')
void onQuietAction(NotificationResponse r) {} // "Stop" only needs to dismiss

class Notify {
  static final FlutterLocalNotificationsPlugin _p =
      FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  /// Number ranges keep the different kinds apart.
  static int alarmId(int id, int day) => 100000 + id * 10 + day;
  static int timerId(int id) => 10000 + id;
  static int eventId(int id) => 20000 + id;
  static int snoozeId(int id) => 90000 + id;
  static const int focusId = 30000;

  static Future<void> init() async {
    if (kIsWeb) return;
    try {
      await _p.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat'),
        ),
        onDidReceiveNotificationResponse: _tapped,
        onDidReceiveBackgroundNotificationResponse: onQuietAction,
      );
      _ready = true;
      final NotificationAppLaunchDetails? d = await _p
          .getNotificationAppLaunchDetails();
      if (d?.didNotificationLaunchApp ?? false) {
        _tapped(d!.notificationResponse!);
      }
    } catch (_) {}
  }

  static void _tapped(NotificationResponse r) {
    if (r.actionId != 'snooze') return;
    final List<String> p = (r.payload ?? '').split('|');
    if (p.length < 2) return;
    ring(
      snoozeId(int.tryParse(p[0]) ?? 0),
      DateTime.now().add(const Duration(minutes: 10)),
      p.sublist(1).join('|'),
      'Snoozed alarm',
      payload: r.payload,
    );
  }

  /// True when Android will let alarms ring. Asks once if [ask].
  static Future<bool> allowed({bool ask = false}) async {
    if (!_ready) return kIsWeb;
    try {
      final AndroidFlutterLocalNotificationsPlugin? a = _p
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (a == null) return false;
      if (await a.areNotificationsEnabled() ?? false) return true;
      return ask && (await a.requestNotificationsPermission() ?? false);
    } catch (_) {
      return false;
    }
  }

  static NotificationDetails _details({
    required bool loud,
    bool snooze = false,
  }) => NotificationDetails(
    android: loud
        ? AndroidNotificationDetails(
            'alarms',
            'Alarms and timers',
            channelDescription: 'Rings when an alarm or timer is due',
            importance: Importance.max,
            priority: Priority.max,
            category: AndroidNotificationCategory.alarm,
            audioAttributesUsage: AudioAttributesUsage.alarm,
            sound: const UriAndroidNotificationSound(
              'content://settings/system/alarm_alert',
            ),
            visibility: NotificationVisibility.public,
            additionalFlags: Int32List.fromList(<int>[4]), // keep ringing
            timeoutAfter: 180000,
            actions: <AndroidNotificationAction>[
              const AndroidNotificationAction('stop', 'Stop'),
              if (snooze)
                const AndroidNotificationAction(
                  'snooze',
                  'Snooze 10 min',
                  showsUserInterface: true,
                ),
            ],
          )
        : const AndroidNotificationDetails(
            'reminders',
            'Reminders',
            channelDescription: 'Focus breaks and countdown days',
            importance: Importance.high,
            priority: Priority.high,
          ),
  );

  static Future<void> ring(
    int id,
    DateTime at,
    String title,
    String body, {
    bool loud = true,
    bool weekly = false,
    String? payload,
  }) async {
    if (!_ready || !at.isAfter(DateTime.now())) return;
    for (final AndroidScheduleMode mode in <AndroidScheduleMode>[
      loud
          ? AndroidScheduleMode.alarmClock
          : AndroidScheduleMode.exactAllowWhileIdle,
      AndroidScheduleMode.inexactAllowWhileIdle, // if exact alarms are blocked
    ]) {
      try {
        await _p.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: tz.TZDateTime.from(at, tz.local),
          notificationDetails: _details(loud: loud, snooze: payload != null),
          androidScheduleMode: mode,
          matchDateTimeComponents: weekly
              ? DateTimeComponents.dayOfWeekAndTime
              : null,
          payload: payload,
        );
        return;
      } catch (_) {}
    }
  }

  static Future<void> cancel(int id) async {
    if (!_ready) return;
    try {
      await _p.cancel(id: id);
    } catch (_) {}
  }

  static Future<void> setAlarm(Alarm a) async {
    for (int d = 0; d <= 7; d++) {
      await cancel(alarmId(a.id, d));
    }
    if (!a.on) return;
    final DateTime now = DateTime.now();
    final String title = a.label.isEmpty ? 'Alarm' : a.label;
    final String payload = '${a.id}|$title';
    if (a.days.isEmpty) {
      final DateTime? t = a.next(now);
      if (t != null) {
        await ring(alarmId(a.id, 0), t, title, 'Your alarm', payload: payload);
      }
      return;
    }
    for (final int d in a.days) {
      final DateTime? t = Alarm(
        a.id,
        a.hour,
        a.minute,
        days: <int>{d},
      ).next(now);
      if (t != null) {
        await ring(
          alarmId(a.id, d),
          t,
          title,
          'Your alarm',
          weekly: true,
          payload: payload,
        );
      }
    }
  }
}
