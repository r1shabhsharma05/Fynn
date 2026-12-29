import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/question_bank.dart';
import 'notification_router.dart';
import 'notifications.dart';

/// Deterministic daily pick: the same question all day, a different one
/// tomorrow. Index wraps around the bank, so it never goes out of range.
PlacementQuestion questionOfTheDay([DateTime? day]) {
  final d = day ?? DateTime.now();
  // UTC date math: local difference() truncates across DST changes.
  final dayOfYear =
      DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(d.year)).inDays + 1;
  return placementQuestions[dayOfYear % placementQuestions.length];
}

/// Notification body: the question itself, kept short enough to read
/// on a lock screen.
String notificationBody(PlacementQuestion q) {
  const prefix = 'Question of the day: ';
  final body = '$prefix${q.question}';
  if (body.length <= 150) return body;
  // Cut by runes so a surrogate pair is never split.
  return '${String.fromCharCodes(body.runes.take(149))}…';
}

/// Schedules the next 7 days of 09:00 Question-of-the-Day notifications as
/// one-shots, each carrying that day's own question. A single repeating
/// notification would repeat one stale body daily. Re-armed on launch and
/// on resume, so the window keeps rolling. Best-effort: never throws.
Future<void> scheduleQuestionOfDayNotifications() =>
    queueNotificationUpdate(_scheduleQuestionOfDayNotifications);

Future<void> _scheduleQuestionOfDayNotifications() async {
  try {
    // Settings toggle OFF means no notifications at all.
    if (!await notificationsEnabled()) return;
    tzdata.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {}
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (response) =>
          openNotificationPayload(response.payload),
    );
    for (var id = 1; id <= 7; id++) {
      await plugin.cancel(id: id);
    }
    final now = DateTime.now();
    var firstDay = DateTime(now.year, now.month, now.day);
    if (!DateTime(firstDay.year, firstDay.month, firstDay.day, 9).isAfter(now)) {
      firstDay = DateTime(firstDay.year, firstDay.month, firstDay.day + 1);
    }
    for (var i = 0; i < 7; i++) {
      final day = DateTime(firstDay.year, firstDay.month, firstDay.day + i);
      await plugin.zonedSchedule(
        id: 1 + i,
        title: 'Fynn — Question of the day',
        body: notificationBody(questionOfTheDay(day)),
        scheduledDate: tz.TZDateTime(tz.local, day.year, day.month, day.day, 9),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'fynn_daily',
            'Daily question',
            channelDescription: 'One interview question every morning at 09:00.',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: 'qod',
      );
    }
  } catch (_) {
    // Best-effort; a failure here must never break the app.
  }
}

/// Cancel the 7 scheduled Question-of-the-Day notifications
/// (Settings toggle OFF). Best-effort: never throws.
Future<void> cancelQuestionOfDayNotifications() async {
  try {
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    for (var id = 1; id <= 7; id++) {
      await plugin.cancel(id: id);
    }
  } catch (_) {}
}
