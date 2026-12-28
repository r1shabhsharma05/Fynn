import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fynn_placement_prep/screens/streak_screens.dart';
import 'package:fynn_placement_prep/state/practice_store.dart';

void main() {
  final store = PracticeStore.instance;
  final now = DateTime.now();
  String key(int daysAgo) =>
      PracticeStore.dateKey(now.subtract(Duration(days: daysAgo)));

  setUp(() {
    store.activityDays.clear();
    store.done.clear();
  });
  tearDown(() {
    store.activityDays.clear();
    store.done.clear();
  });

  test('longestStreak finds the best run, not just current', () {
    store.activityDays.addAll([key(0), key(1), key(4), key(5), key(6), key(7)]);
    expect(store.currentStreak, 2);
    expect(store.longestStreak, 4);
  });

  test('longestStreak is 0 with no activity', () {
    expect(store.longestStreak, 0);
  });

  test('questGoalFor climbs milestones', () {
    expect(questGoalFor(0), 25);
    expect(questGoalFor(24), 25);
    expect(questGoalFor(25), 50);
    expect(questGoalFor(881), 892);
    expect(questGoalFor(892), 892);
  });

  testWidgets('streak screen shows real streak and continue',
      (tester) async {
    store.activityDays.addAll([key(0), key(1), key(2), key(3), key(4)]);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        const MaterialApp(home: StreakCelebrationScreen()));
    expect(find.text('05'), findsOneWidget);
    expect(find.text('day streak!'), findsOneWidget);
    expect(find.text('CONTINUE'), findsOneWidget);
    expect(find.text('SHARE MY STREAK'), findsOneWidget);
  });

  testWidgets('quests screen shows real progress, no fake friends',
      (tester) async {
    store.activityDays.addAll([key(0), key(1)]);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: QuestsScreen()));
    expect(find.textContaining('Quest'), findsWidgets);
    // My Journey shows the user's level share card with real stats.
    expect(find.byType(LevelShareCard), findsOneWidget);
    expect(find.textContaining('Level'), findsWidgets);
    expect(find.text('day streak'), findsOneWidget);
  });

  testWidgets('share page shows real stats', (tester) async {
    store.activityDays.addAll([key(0), key(1), key(2)]);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: ShareProgressPage()));
    await tester.pump();
    expect(find.text('fynn'), findsOneWidget);
    expect(find.text('longest streak'), findsOneWidget);
    expect(find.text('Total XP'), findsOneWidget);
    expect(find.byIcon(Icons.share), findsOneWidget);
  });
}
