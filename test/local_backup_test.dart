import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fynn_placement_prep/data/question_bank.dart';
import 'package:fynn_placement_prep/features/question_packs.dart';
import 'package:fynn_placement_prep/state/daily_goal.dart';
import 'package:fynn_placement_prep/state/notifications.dart';
import 'package:fynn_placement_prep/state/practice_store.dart';
import 'package:fynn_placement_prep/state/study_plan.dart';
import 'package:fynn_placement_prep/state/user_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final packs = QuestionPackStore.instance;
  final practice = PracticeStore.instance;
  final builtIn = placementQuestions.first.id;
  const imported = 'pack_imported_1';

  Map<String, String> question(String id) => {
        'id': id,
        'section': '6',
        'difficulty': 'easy',
        'question': 'What is a queue?',
        'answerEnglish': 'First in, first out.',
        'answerHinglish': 'Jo pehle aaya, woh pehle jayega.',
      };

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await packs.load();
    await practice.load();
  });

  test('imported pack progress survives the next edit and reload', () async {
    final backup = jsonEncode({
      'schema': 1,
      'data': {
        QuestionPackStore.versionKey: 7,
        QuestionPackStore.questionsKey: jsonEncode([question(imported)]),
        'fynn_done_v1': [imported, 'removed_id'],
        'fynn_bookmarks_v1': [imported],
        'fynn_revise_v1': [imported],
        'fynn_drive_company_v1': 'tcs',
        'fynn_drive_date_v1': '2027-02-10',
        'fynn_notifications_enabled_v1': false,
        'fynn_reminder_time_v1': '07:30',
      },
    });

    expect(await DataGuard.importJson(backup), greaterThan(0));
    expect(packs.version, 7);
    expect(packs.questions.single.id, imported);
    expect(practice.done, {imported});
    expect(practice.bookmarks, {imported});
    expect(practice.revise, {imported});
    expect((await DriveTargetStore.load())?.companyId, 'tcs');
    expect(await notificationsEnabled(), isFalse);
    expect(await reminderTime(), (7, 30));

    await practice.toggleBookmark(builtIn);
    await practice.toggleDone(builtIn);
    await practice.toggleRevise(builtIn);
    await packs.load();
    await practice.load();

    expect(practice.bookmarks, {imported, builtIn});
    expect(practice.done, {imported, builtIn});
    expect(practice.revise, {imported, builtIn});
  });

  test('overlapping imports each rehydrate their own progress', () async {
    String backup(String id) => jsonEncode({
          'data': {
            QuestionPackStore.versionKey: 7,
            QuestionPackStore.questionsKey: jsonEncode([question(id)]),
            'fynn_done_v1': [id],
          },
        });

    final seen = <Set<String>>[];
    void record() => seen.add({...practice.done});
    practice.addListener(record);
    addTearDown(() => practice.removeListener(record));
    await Future.wait([
      DataGuard.importJson(backup('p7_a')),
      DataGuard.importJson(backup('p7_b')),
    ]);
    expect(seen, [
      {'p7_a'},
      {'p7_b'},
    ]);
  });

  test('bad fields reject the import before any progress changes', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('fynn_done_v1', [builtIn]);
    await prefs.setInt(QuestionPackStore.versionKey, 3);
    for (final field in [
      {QuestionPackStore.versionKey: '7'},
      {QuestionPackStore.questionsKey: 7},
      {QuestionPackStore.questionsKey: 'not JSON'},
      {QuestionPackStore.questionsKey: '{}'},
      {QuestionPackStore.questionsKey: jsonEncode([
        {...question(imported), 'difficulty': 'extreme'},
      ])},
      {'fynn_remind_ids_v1': ['bad']},
      {'fynn_remind_ids_v1': ['2147483648']},
      {DailyGoal.prefsKey: '10'},
      {'fynn_notifications_enabled_v1': 'false'},
      {'fynn_bookmarks_v1': 'not a list'},
    ]) {
      final backup = jsonEncode({
        'data': {'fynn_done_v1': [], ...field},
      });
      expect(await DataGuard.importJson(backup), -1);
      expect(prefs.getStringList('fynn_done_v1'), [builtIn]);
      expect(prefs.getInt(QuestionPackStore.versionKey), 3);
    }
  });

  test('startup tolerates wrongly typed pack and goal fields', () async {
    SharedPreferences.setMockInitialValues({
      QuestionPackStore.versionKey: '7',
      QuestionPackStore.questionsKey: 7,
      DailyGoal.prefsKey: '10',
      'fynn_done_v1': [builtIn],
    });
    await packs.load();
    await practice.load();
    expect(packs.version, 0);
    expect(packs.questions, isEmpty);
    expect(await DailyGoal.load(), DailyGoal.defaultGoal);
    expect(practice.done, {builtIn});
  });

  test('a valid reminder list can replace a malformed local value', () async {
    const ids = 'fynn_remind_ids_v1';
    SharedPreferences.setMockInitialValues({ids: 'broken'});
    final backup = jsonEncode({
      'data': {
        ids: ['1042'],
      },
    });
    expect(await DataGuard.importJson(backup), 1);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(ids), ['1042']);
  });

  test('import keeps device reminder IDs needed to cancel pending alerts', () async {
    const ids = 'fynn_remind_ids_v1';
    SharedPreferences.setMockInitialValues({
      ids: ['bad', '1042', '1002'],
    });
    final backup = jsonEncode({
      'data': {
        ids: ['1002', '1015'],
        'fynn_notifications_enabled_v1': false,
      },
    });

    await DataGuard.importJson(backup);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(ids), unorderedEquals(['1042', '1002', '1015']));
    expect(await notificationsEnabled(), isFalse);
  });

  test('a backup without a pack restores built-in progress', () async {
    final backup = jsonEncode({
      'data': {
        'fynn_done_v1': [builtIn],
      },
    });
    expect(await DataGuard.importJson(backup), 1);
    expect(practice.done, {builtIn});
    expect(await DataGuard.importJson('invalid'), -1);
    expect(practice.done, {builtIn});
  });
}
