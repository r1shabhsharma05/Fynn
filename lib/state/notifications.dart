import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'notification_router.dart';
import 'practice_store.dart';
import 'question_of_day.dart';
import 'study_plan.dart';
import 'user_data.dart' show DataGuard;

/// Local notification system. English copy, hard anti-spam rules:
/// max 2 notifications per calendar day total (Question of the Day
/// counts as one), quiet hours 23:00-07:00, one off switch in Settings.
/// Everything is scheduled on-device on app open; opening the app
/// re-arms the schedule, so nudges only fire when the user stays away.

const _enabledKey = 'fynn_notifications_enabled_v1';
const reminderTimeKey = 'fynn_reminder_time_v1';

/// Daily reminder time (Settings, zip default 20:00). The
/// streak-at-risk nudge fires at this time.
Future<(int, int)> reminderTime() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(reminderTimeKey) ?? '20:00';
  final parts = raw.split(':');
  final hour = parts.length == 2 ? int.tryParse(parts[0]) : null;
  final minute = parts.length == 2 ? int.tryParse(parts[1]) : null;
  if (hour == null || minute == null || hour > 23 || minute > 59) {
    return (20, 0);
  }
  return (hour, minute);
}

Future<void> setReminderTime(int hour, int minute) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(reminderTimeKey,
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}');
}

Future<bool> notificationsEnabled() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool(_enabledKey) ?? true;
}

// The plugin schedules one alert at a time. A cancellation must run after
// any batch already in flight, including those started by a backup import.
Future<void> _notificationQueue = Future.value();

Future<void> queueNotificationUpdate(Future<void> Function() update) {
  final next = _notificationQueue.then((_) => update());
  // Return the error to this caller without preventing later cancellations.
  _notificationQueue = next.catchError((Object _) {});
  return next;
}

Future<void> setNotificationsEnabled(bool enabled) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(_enabledKey, enabled);
  if (!enabled) {
    await queueNotificationUpdate(() async {
      await cancelEngagementNotifications();
      await cancelQuestionOfDayNotifications();
      await cancelQuestionReminders();
    });
  }
}

class PlannedNotification {
  const PlannedNotification(this.id, this.when, this.title, this.body,
      [this.payload = 'streak']);
  final int id;
  final DateTime when;
  final String title;
  final String body;
  final String payload;

  tz.TZDateTime scheduledDate(tz.Location location) =>
      tz.TZDateTime(
          location, when.year, when.month, when.day, when.hour, when.minute);
}

// Rotating funny lines. Respectful, never harsh guilt-tripping.
const inactivityLines = <String>[
  'Placement prep time — 5 questions, just 5 minutes.',
  'Your streak is cooling down. One question to warm it up?',
  'The interviewer will not wait. How about a quick mock today?',
  'Two minutes of practice today keeps the streak alive.',
  'One DSA question today can be the one asked tomorrow.',
];

const streakLines = <String>[
  'Your streak is about to break — give it 2 minutes.',
  'Today is still empty — one question keeps your streak safe.',
  'Save your streak today, or tomorrow starts from zero.',
];

String _pick(List<String> lines, DateTime day) =>
    lines[day.day % lines.length];

bool _inQuietHours(DateTime t) => t.hour >= 23 || t.hour < 7;

/// Pure scheduling logic — unit tested. [qodDays] are days already
/// carrying a Question-of-the-Day notification (09:00), counting
/// toward the 2/day cap.
List<PlannedNotification> planEngagementNotifications({
  required DateTime now,
  required int streak,
  required bool openedToday,
  DriveTarget? drive,
  String? weakTopicName,
  required int questionsDone,
  Set<String> qodDays = const {},
  int reminderHour = 20,
  int reminderMinute = 0,
}) {
  final today = DateTime(now.year, now.month, now.day);
  DateTime at(int addDays, int hour, [int minute = 0]) =>
      DateTime(today.year, today.month, today.day + addDays, hour, minute);
  final candidates = <PlannedNotification>[];

  // Streak-at-risk: tomorrow at the user's daily reminder time
  // (default 20:00; today is covered — app is open now).
  // Fires only if tomorrow also passes without opening.
  if (streak > 0) {
    final when = at(1, reminderHour, reminderMinute);
    candidates.add(PlannedNotification(
        10, when, 'Fynn — streak', _pick(streakLines, when)));
  }

  // Inactivity nudges at +2/+4/+6 days, 10:00. Max 1 per 2 days,
  // stops after 3 ignored (no more are ever scheduled).
  for (var i = 0; i < 3; i++) {
    final when = at(2 + i * 2, 10);
    candidates.add(PlannedNotification(
        20 + i, when, 'Fynn', _pick(inactivityLines, when)));
  }

  // Drive countdown at 7/3/1 days before, 08:00.
  if (drive != null && drive.company != null) {
    final name = drive.company!.name;
    var id = 30;
    for (final daysBefore in [7, 3, 1]) {
      final when = DateTime(drive.date.year, drive.date.month,
          drive.date.day - daysBefore, 8);
      if (when.isAfter(now)) {
        candidates.add(PlannedNotification(id, when, 'Fynn — drive countdown',
            'Your $name drive is in $daysBefore days — today\'s plan is ready.'));
      }
      id++;
    }
  }

  // Weak-topic reminder: next Wednesday 18:00, weekly cadence via re-arm.
  if (weakTopicName != null) {
    var add = (DateTime.wednesday - today.weekday) % 7;
    if (add == 0) add = 7;
    candidates.add(PlannedNotification(40, at(add, 18), 'Fynn — weak topic',
        '$weakTopicName needs work — 5 questions today will fix it.'));
  }

  // Weekly progress: next Sunday 19:00, real numbers only.
  var addSunday = (DateTime.sunday - today.weekday) % 7;
  if (addSunday == 0) addSunday = 7;
  candidates.add(PlannedNotification(50, at(addSunday, 19), 'Fynn — weekly',
      'This week: $questionsDone questions done, $streak-day streak. Keep going.'));

  // Anti-spam: future only, no quiet hours, max 2 per calendar day
  // (QoD counts). Earlier-scheduled candidates win the slots.
  final perDay = <String, int>{
    for (final d in qodDays) d: 1,
  };
  final planned = <PlannedNotification>[];
  candidates.sort((a, b) => a.when.compareTo(b.when));
  for (final c in candidates) {
    if (!c.when.isAfter(now) || _inQuietHours(c.when)) continue;
    final key = PracticeStore.dateKey(c.when);
    if ((perDay[key] ?? 0) >= 2) continue;
    perDay[key] = (perDay[key] ?? 0) + 1;
    planned.add(c);
  }
  return planned;
}

const _engagementIds = [10, 20, 21, 22, 30, 31, 32, 40, 50];

Future<FlutterLocalNotificationsPlugin> _plugin() async {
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
  return plugin;
}

Future<void> cancelEngagementNotifications() async {
  try {
    final plugin = await _plugin();
    for (final id in _engagementIds) {
      await plugin.cancel(id: id);
    }
  } catch (_) {}
}

/// Re-arm engagement notifications from current state. Call on every
/// app open. Best-effort: never throws.
Future<void> scheduleEngagementNotifications() =>
    queueNotificationUpdate(_scheduleEngagementNotifications);

Future<void> _scheduleEngagementNotifications() async {
  try {
    if (!await notificationsEnabled()) return;
    final store = PracticeStore.instance;
    final now = DateTime.now();
    final qodDays = <String>{};
    var firstQod = DateTime(now.year, now.month, now.day);
    if (!DateTime(firstQod.year, firstQod.month, firstQod.day, 9)
        .isAfter(now)) {
      firstQod = DateTime(firstQod.year, firstQod.month, firstQod.day + 1);
    }
    for (var i = 0; i < 7; i++) {
      qodDays.add(PracticeStore.dateKey(
          DateTime(firstQod.year, firstQod.month, firstQod.day + i)));
    }
    final weak = weakTopics(store, limit: 1);
    final (reminderHour, reminderMinute) = await reminderTime();
    final planned = planEngagementNotifications(
      now: now,
      streak: store.currentStreak,
      openedToday: store.openedOn(now),
      drive: await DriveTargetStore.load(),
      weakTopicName: weak.isEmpty ? null : weak.first.name,
      questionsDone: store.done.length,
      qodDays: qodDays,
      reminderHour: reminderHour,
      reminderMinute: reminderMinute,
    );
    final plugin = await _plugin();
    await plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    for (final id in _engagementIds) {
      await plugin.cancel(id: id);
    }
    for (final n in planned) {
      await plugin.zonedSchedule(
        id: n.id,
        title: n.title,
        body: n.body,
        scheduledDate: n.scheduledDate(tz.local),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'fynn_reminders',
            'Placement reminders',
            channelDescription:
                'Gentle nudges to keep your placement prep going.',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: n.payload,
      );
    }
  } catch (_) {
    // Best-effort; notifications must never break app start.
  }
}

/// Ask Android 13+ POST_NOTIFICATIONS permission. Returns granted state
/// (true on older Android / when already granted). Never throws.
Future<bool> requestNotificationPermission() async {
  try {
    final plugin = await _plugin();
    final android = plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return true;
    final granted = await android.requestNotificationsPermission();
    return granted ?? true;
  } catch (_) {
    return false;
  }
}


/// "Remind me" on a question: one user-picked notification for that
/// exact question. Ids 1000+numeric question id, clear of QoD (1-7)
/// and engagement (10-50).
enum RemindChoice { inAnHour, tonight, tomorrowMorning }

/// Pure time logic — unit tested. Tonight 20:00 rolls to tomorrow if
/// already past; an in-an-hour pick landing in quiet hours (23-07)
/// waits until 07:00 so it never buzzes at night.
DateTime remindTime(RemindChoice choice, DateTime now) {
  switch (choice) {
    case RemindChoice.inAnHour:
      final t = now.add(const Duration(hours: 1));
      if (!_inQuietHours(t)) return t;
      final morning = DateTime(t.year, t.month, t.day, 7);
      return morning.isAfter(t)
          ? morning
          : DateTime(t.year, t.month, t.day + 1, 7);
    case RemindChoice.tonight:
      final t = DateTime(now.year, now.month, now.day, 20);
      return t.isAfter(now)
          ? t
          : DateTime(now.year, now.month, now.day + 1, 20);
    case RemindChoice.tomorrowMorning:
      return DateTime(now.year, now.month, now.day + 1, 9);
  }
}

const _remindIdsKey = 'fynn_remind_ids_v1';

/// Schedules the reminder; false when notifications are switched off
/// in Settings (caller tells the user). Never throws otherwise.
Future<bool> scheduleQuestionReminder({
  required String questionId,
  required String questionText,
  required RemindChoice choice,
}) async {
  if (!await notificationsEnabled()) return false;
  try {
    final numeric = int.tryParse(questionId.replaceFirst('q', '')) ?? 0;
    final id = 1000 + numeric;
    final when = remindTime(choice, DateTime.now());
    final plugin = await _plugin();
    await plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    await plugin.cancel(id: id);
    final body = questionText.length <= 140
        ? questionText
        : '${String.fromCharCodes(questionText.runes.take(139))}…';
    await plugin.zonedSchedule(
      id: id,
      title: 'Fynn — revise this question',
      body: body,
      scheduledDate: tz.TZDateTime(
          tz.local, when.year, when.month, when.day, when.hour, when.minute),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'fynn_reminders',
          'Placement reminders',
          channelDescription:
              'Gentle nudges to keep your placement prep going.',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: 'reminder:$questionId',
    );
    final prefs = await SharedPreferences.getInstance();
    final ids = prefs.getStringList(_remindIdsKey) ?? [];
    if (!ids.contains('$id')) {
      await prefs.setStringList(_remindIdsKey, [...ids, '$id']);
    }
    return true;
  } catch (_) {
    return false;
  }
}

Future<void> cancelQuestionReminders() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final ids = prefs.getStringList(_remindIdsKey) ?? [];
    if (ids.isEmpty) return;
    final plugin = await _plugin();
    for (final raw in ids) {
      final id = DataGuard.reminderId(raw);
      if (id != null) await plugin.cancel(id: id);
    }
    await prefs.remove(_remindIdsKey);
  } catch (_) {}
}
