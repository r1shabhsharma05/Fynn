import 'package:flutter_test/flutter_test.dart';
import 'package:fynn_placement_prep/data/companies.dart';
import 'package:fynn_placement_prep/data/question_bank.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fynn_placement_prep/state/user_data.dart';
import 'package:fynn_placement_prep/state/gamification.dart';
import 'package:fynn_placement_prep/state/practice_store.dart';

void main() {
  test('bank counts match advertised 892/16/20', () {
    expect(placementQuestions.length, 892);
    expect(placementSections.length, 16);
    expect(companyPreps.length, 20);
    final ids = placementQuestions.map((q) => q.id).toSet();
    expect(ids.length, 892, reason: 'duplicate question ids');
    // section field stores the section index as a string ('0'..'15')
    for (var i = 0; i < placementSections.length; i++) {
      expect(placementQuestions.where((q) => q.section == '$i').length,
          greaterThan(0), reason: 'empty section ${placementSections[i].name}');
    }
    final validIds = placementQuestions.map((q) => q.id).toSet();
    for (final c in companyPreps) {
      expect(c.questionIds, isNotEmpty, reason: c.name);
      for (final id in c.questionIds) {
        expect(validIds, contains(id), reason: '${c.name} -> $id');
      }
    }
    for (final q in placementQuestions) {
      expect(q.question.trim(), isNotEmpty);
      expect(q.answerEnglish.trim(), isNotEmpty, reason: q.id);
      expect(q.answerHinglish.trim(), isNotEmpty, reason: q.id);
      final idx = int.tryParse(q.section);
      expect(idx, isNotNull, reason: q.id);
      expect(idx! >= 0 && idx < placementSections.length, isTrue,
          reason: q.id);
    }
  });

  test('profile photo persists restart + DataGuard restore', () async {
    SharedPreferences.setMockInitialValues({});
    await UserProfile.savePhoto('ZmFrZS1qcGVn');
    // Simulate restart: clear cache, reload from prefs.
    UserProfile.photoBase64.value = null;
    await UserProfile.load();
    expect(UserProfile.photoBase64.value, 'ZmFrZS1qcGVn');
    // Simulate update dropping the key: backup restores it.
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(UserProfile.photoKey);
    UserProfile.photoBase64.value = null;
    expect(await DataGuard.restoreMissing(), greaterThan(0));
    await UserProfile.load();
    expect(UserProfile.photoBase64.value, 'ZmFrZS1qcGVn');
  });

  test('activity is real only: fresh user has no demo active days', () async {
    SharedPreferences.setMockInitialValues({});
    final store = PracticeStore.instance;
    final saved = Set<String>.of(store.activityDays);
    addTearDown(() {
      store.activityDays
        ..clear()
        ..addAll(saved);
    });
    store.activityDays.clear();
    await store.load();
    expect(store.activityDays, isEmpty);
    expect(store.currentStreak, 0);
    // Opening the app records exactly today — nothing before it.
    expect(await store.recordAppOpen(), isTrue);
    final now = DateTime.now();
    expect(store.activityDays, {PracticeStore.dateKey(now)});
    expect(store.openedOn(now.subtract(const Duration(days: 1))), isFalse);
    expect(store.currentStreak, 1);
  });

  test('streak milestone +50 XP real, once per milestone', () async {
    SharedPreferences.setMockInitialValues({});
    final store = PracticeStore.instance;
    final saved = Set<String>.of(store.activityDays);
    addTearDown(() {
      store.activityDays
        ..clear()
        ..addAll(saved);
    });
    String key(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final now = DateTime.now();
    store.activityDays
      ..clear()
      ..addAll([for (var i = 0; i < 3; i++) key(now.subtract(Duration(days: i)))]);
    // 3-day milestone: +50 in total XP, second call no double claim.
    expect(await Gamification.claimStreakMilestones(), 50);
    expect(await Gamification.claimStreakMilestones(), 50);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(Gamification.milestonesKey), ['3']);
    expect(DataGuard.protectedKeys, contains(Gamification.milestonesKey));
    // Grow to 7 days: second milestone pays another 50, total 100.
    store.activityDays
        .addAll([for (var i = 3; i < 7; i++) key(now.subtract(Duration(days: i)))]);
    expect(await Gamification.claimStreakMilestones(), 100);
    expect(await Gamification.claimStreakMilestones(), 100);
  });

  test('XP sync: one source updates everywhere instantly', () async {
    SharedPreferences.setMockInitialValues({});
    final store = PracticeStore.instance;
    final savedDone = Set<String>.of(store.done);
    final savedActivity = Set<String>.of(store.activityDays);
    addTearDown(() {
      store.done
        ..clear()
        ..addAll(savedDone);
      store.activityDays
        ..clear()
        ..addAll(savedActivity);
    });
    store.done.clear();
    store.activityDays.clear();
    await Gamification.refreshXp();
    expect(Gamification.xpNotifier.value, 0);
    var notifications = 0;
    void listener() => notifications++;
    Gamification.xpNotifier.addListener(listener);
    addTearDown(() => Gamification.xpNotifier.removeListener(listener));
    await store.toggleDone('q-sync-test'); // earn 10 XP
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(Gamification.xpNotifier.value, 10);
    expect(notifications, greaterThan(0));
    expect(await Gamification.totalXp(), Gamification.xpNotifier.value);
  });
}
