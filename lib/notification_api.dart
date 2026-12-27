import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'dart:async';
import 'package:rxdart/rxdart.dart';

class NotificationApi {
  static final _notifications = FlutterLocalNotificationsPlugin();

  static final onNotifications = BehaviorSubject<Map<String, String>>();

  static Future<void> init({bool initScheduled = false}) async {
    // Timezone initialisieren
    tz.initializeTimeZones();

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);

    await _notifications.initialize(
      settings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        final payload = response.payload;
        final actionId = response.actionId ?? 'tap';
        if (payload != null) {
          onNotifications.add({'payload': payload, 'actionId': actionId});
        }
      },
    );

  }

  static Future<void> showScheduledNotification({
    required int id,
    required String title,
    required String body,
    required String payload,
    required DateTime scheduledDate,
  }) async {

    final scheduledTZ = tz.TZDateTime.from(scheduledDate, tz.local);
    if (scheduledTZ.isBefore(tz.TZDateTime.now(tz.local))) {
      print('⚠️ Geplante Zeit liegt in der Vergangenheit – abbrechen');
      return;
    }

    await _notifications.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(scheduledDate, tz.local),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'main_channel_id',
          'Main Channel',
          channelDescription: 'Reminder notifications',
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
      payload: payload,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
      UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: null, // keine Wiederholung
    );
  }

  static Future<void> cancel(int id) async => await _notifications.cancel(id);

  static Future<void> cancelAll() async => await _notifications.cancelAll();
}
