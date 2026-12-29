import 'package:flutter_test/flutter_test.dart';
import 'package:fynn_placement_prep/state/notifications.dart';
import 'package:fynn_placement_prep/state/user_data.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  test('backup export/import round-trips protected keys only', () async {
    SharedPreferences.setMockInitialValues({
      'fynn_username_v1': 'Rishabh_hx',
      'fynn_done_v1': ['q1', 'q2'],
      'fynn_reminder_time_v1': '07:30',
      'unprotected_key': 'nope',
    });
    final json = await DataGuard.exportJson();
    expect(json, contains('Rishabh_hx'));
    expect(json, isNot(contains('unprotected_key')));

    SharedPreferences.setMockInitialValues({});
    final restored = await DataGuard.importJson(json);
    expect(restored, 3);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('fynn_username_v1'), 'Rishabh_hx');
    expect(prefs.getStringList('fynn_done_v1'), ['q1', 'q2']);
    expect(await reminderTime(), (7, 30));
    expect(await DataGuard.importJson('not json'), -1);
  });

  test('streak reminder fires at the chosen daily reminder time', () {
    final planned = planEngagementNotifications(
      now: DateTime(2026, 12, 19, 12),
      streak: 5,
      openedToday: true,
      questionsDone: 42,
      reminderHour: 7,
      reminderMinute: 30,
    );
    final streakN = planned.firstWhere((n) => n.id == 10);
    expect(streakN.when, DateTime(2026, 12, 20, 7, 30));
    expect(streakN.scheduledDate(tz.UTC),
        tz.TZDateTime(tz.UTC, 2026, 12, 20, 7, 30));
  });
}
