import 'package:flutter_test/flutter_test.dart';
import 'package:fynn_placement_prep/state/daily_goal.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    DailyGoal.notifier.value = DailyGoal.defaultGoal;
  });

  test('defaults to 5 when unset or invalid', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await DailyGoal.load(), 5);
    expect(DailyGoal.notifier.value, 5);

    expect(DailyGoal.normalize(null), 5);
    expect(DailyGoal.normalize(0), 5);
    expect(DailyGoal.normalize(-3), 5);
  });

  test('loads and saves daily goal values (5, 10, 15)', () async {
    SharedPreferences.setMockInitialValues({DailyGoal.prefsKey: 15});
    expect(await DailyGoal.load(), 15);
    expect(DailyGoal.notifier.value, 15);

    await DailyGoal.save(10);
    expect(DailyGoal.notifier.value, 10);
    expect(await DailyGoal.load(), 10);

    await DailyGoal.save(5);
    expect(DailyGoal.notifier.value, 5);
    expect(await DailyGoal.load(), 5);
  });

  test('cappedProgress, progressFraction, and isCompleted respect goal', () {
    // 5 done with a 15-question goal: not complete, not capped at 5/5.
    expect(DailyGoal.cappedProgress(5, 15), 5);
    expect(DailyGoal.progressFraction(5, 15), closeTo(1 / 3, 1e-9));
    expect(DailyGoal.isCompleted(5, 15), isFalse);

    // 15 done with a 15-question goal: complete.
    expect(DailyGoal.cappedProgress(15, 15), 15);
    expect(DailyGoal.progressFraction(15, 15), 1.0);
    expect(DailyGoal.isCompleted(15, 15), isTrue);

    // Exceeding the goal caps displayed progress at goal.
    expect(DailyGoal.cappedProgress(20, 15), 15);
    expect(DailyGoal.progressFraction(20, 15), 1.0);
    expect(DailyGoal.isCompleted(20, 15), isTrue);

    // Default 5-question goal.
    expect(DailyGoal.cappedProgress(5, 5), 5);
    expect(DailyGoal.isCompleted(5, 5), isTrue);
  });
}
