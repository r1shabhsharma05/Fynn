import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Shared helper for loading, saving, and evaluating the user's daily
/// question goal across Home, Streak, and Quests screens.
class DailyGoal {
  DailyGoal._();

  static const String prefsKey = 'fynn_daily_goal_v1';
  static const int defaultGoal = 5;
  static const List<int> options = [5, 10, 15];

  /// Notifies listeners (Home, Streak, Quests) immediately when the goal changes.
  static final ValueNotifier<int> notifier = ValueNotifier<int>(defaultGoal);

  /// Returns [value] when it is positive, otherwise [defaultGoal].
  static int normalize(int? value) {
    if (value == null || value <= 0) return defaultGoal;
    return value;
  }

  /// Loads the saved daily goal from [SharedPreferences] and updates [notifier].
  static Future<int> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.get(prefsKey);
    final goal = normalize(saved is int ? saved : null);
    notifier.value = goal;
    return goal;
  }

  /// Saves [value] to [SharedPreferences] and updates [notifier] immediately.
  static Future<int> save(int value) async {
    final goal = normalize(value);
    notifier.value = goal;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(prefsKey, goal);
    return goal;
  }

  /// Caps [doneToday] to `[0, normalize(goal)]`.
  static int cappedProgress(int doneToday, int goal) {
    final target = normalize(goal);
    if (doneToday <= 0) return 0;
    return doneToday > target ? target : doneToday;
  }

  /// Returns completion fraction in `[0.0, 1.0]`.
  static double progressFraction(int doneToday, int goal) {
    final target = normalize(goal);
    return cappedProgress(doneToday, target) / target;
  }

  /// Whether [doneToday] meets or exceeds [goal].
  static bool isCompleted(int doneToday, int goal) =>
      doneToday >= normalize(goal);
}
