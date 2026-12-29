import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fynn_placement_prep/data/companies.dart';
import 'package:fynn_placement_prep/data/question_bank.dart';
import 'package:fynn_placement_prep/screens/mock_interview_screen.dart';
import 'package:fynn_placement_prep/state/gamification.dart';
import 'package:fynn_placement_prep/state/mock_results.dart';
import 'package:fynn_placement_prep/state/practice_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('revision queue date logic', () {
    final store = PracticeStore.instance;
    final today = DateTime(2026, 12, 17);

    setUp(() => store.revisionQueue.clear());
    tearDown(() => store.revisionQueue.clear());

    test('wrong answer is due tomorrow, not today', () async {
      SharedPreferences.setMockInitialValues({});
      await store.enqueueRevision('q1', now: today);
      expect(store.dueRevisionIds(now: today), isEmpty);
      expect(
        store.dueRevisionIds(now: today.add(const Duration(days: 1))),
        ['q1'],
      );
    });

    test('got it pushes +3 then +7 then +14 then leaves the queue', () async {
      SharedPreferences.setMockInitialValues({});
      await store.enqueueRevision('q1', now: today);
      await store.markRevisionGotIt('q1', now: today);
      expect(store.revisionQueue['q1']!.dueKey, '2026-12-20');
      expect(store.revisionQueue['q1']!.stage, 1);
      await store.markRevisionGotIt('q1', now: today);
      expect(store.revisionQueue['q1']!.dueKey, '2026-12-24');
      expect(store.revisionQueue['q1']!.stage, 2);
      await store.markRevisionGotIt('q1', now: today);
      expect(store.revisionQueue['q1']!.dueKey, '2026-12-31');
      expect(store.revisionQueue['q1']!.stage, 3);
      await store.markRevisionGotIt('q1', now: today);
      expect(store.revisionQueue.containsKey('q1'), isFalse);
    });

    test('easy jumps a stage, again resets to tomorrow', () async {
      SharedPreferences.setMockInitialValues({});
      await store.enqueueRevision('q1', now: today);
      await store.rateRevision('q1', RevisionRating.easy, now: today);
      expect(store.revisionQueue['q1']!.stage, 2);
      expect(store.revisionQueue['q1']!.dueKey, '2026-12-24');
      await store.rateRevision('q1', RevisionRating.again, now: today);
      expect(store.revisionQueue['q1']!.stage, 0);
      expect(store.revisionQueue['q1']!.dueKey, '2026-12-18');
    });

    test('still weak resets to due tomorrow stage 0', () async {
      SharedPreferences.setMockInitialValues({});
      await store.enqueueRevision('q1', now: today);
      await store.markRevisionGotIt('q1', now: today);
      await store.markRevisionStillWeak('q1', now: today);
      expect(store.revisionQueue['q1']!.dueKey, '2026-12-18');
      expect(store.revisionQueue['q1']!.stage, 0);
    });
  });

  group('company mock question source', () {
    test('pool is exactly the company curated set', () {
      final company = companyPreps.first;
      final pool = mockQuestionPool(
        selectedSection: -1,
        companyQuestionIds: company.questionIds,
      );
      expect(pool.map((q) => q.id).toList(), company.questionIds);
    });

    test('20 companies, 15 questions each, all ids valid', () {
      expect(companyPreps.length, 20);
      final valid = placementQuestions.map((q) => q.id).toSet();
      for (final company in companyPreps) {
        expect(company.questionIds.length, 15, reason: company.name);
        expect(company.questionIds.every(valid.contains), isTrue,
            reason: company.name);
      }
    });

    test('mixed pool is the whole bank', () {
      final pool =
          mockQuestionPool(selectedSection: -1);
      expect(pool.length, placementQuestions.length);
    });
  });

  group('XP anti-farming (C3)', () {
    test('skip-all mock / fail quiz earns nothing, half earns', () {
      expect(Gamification.countsForXp(0, 10), isFalse);
      expect(Gamification.countsForXp(4, 10), isFalse);
      expect(Gamification.countsForXp(5, 10), isTrue);
      expect(Gamification.countsForXp(10, 10), isTrue);
    });

    test('uncounted mock result gives no lifetime XP count or badge best',
        () async {
      SharedPreferences.setMockInitialValues({});
      await MockResults.recordResult(
          average: 0, total: 10, mode: 'Mixed', counted: false);
      expect(await MockResults.lifetimeMocksDone(), 0);
      expect(await MockResults.bestMockAverage(), 0);
      await MockResults.recordResult(
          average: 4.6, total: 10, mode: 'Mixed', counted: true);
      expect(await MockResults.lifetimeMocksDone(), 1);
      expect(await MockResults.bestMockAverage(), 4.6);
    });
  });

  group('lifetime counters (C4)', () {
    test('mocksDone does not cap at 100 and migrates old history', () async {
      final entries = List.generate(
        101,
        (i) => jsonEncode({
          'date': '2026-01-01T00:00:00.000',
          'mode': 'Mixed',
          'average': i == 0 ? 4.9 : 3.0,
          'total': 10,
        }),
      );
      SharedPreferences.setMockInitialValues(
          {'fynn_mock_results_v1': entries});
      expect(await MockResults.lifetimeMocksDone(), 101);
      expect(await MockResults.bestMockAverage(), 4.9);
    });
  });

  group('corrupt mock results (C5)', () {
    test('bad entries are skipped, never throw', () async {
      SharedPreferences.setMockInitialValues({
        'fynn_mock_results_v1': [
          'not json at all',
          jsonEncode(
              {'date': '2026-01-01', 'mode': 'Mixed', 'average': 4, 'total': 10}),
          '42',
        ],
      });
      final results = await MockResults.lastResults(limit: 100);
      expect(results.length, 1);
      expect(await MockResults.lifetimeMocksDone(), 1);
    });
  });

  group('stale IDs filtered on load (C6)', () {
    test('done/bookmarks/revise keep only bank ids', () async {
      SharedPreferences.setMockInitialValues({
        'fynn_done_v1': ['q1', 'q9999', 'stale'],
        'fynn_bookmarks_v1': ['q2', 'nope'],
        'fynn_revise_v1': ['q3', 'gone'],
      });
      final store = PracticeStore.instance;
      await store.load();
      expect(store.done, {'q1'});
      expect(store.bookmarks, {'q2'});
      expect(store.revise, {'q3'});
      store.done.clear();
      store.bookmarks.clear();
      store.revise.clear();
    });
  });

  group('question bank parse', () {
    test('892 questions, multi-paragraph answers keep newlines', () {
      expect(placementQuestions.length, 892);
      expect(
        placementQuestions.any((q) => q.answerEnglish.contains('\n')),
        isTrue,
      );
      for (final q in placementQuestions) {
        // q883-q892 are the owner's dictated short-format AI-agent answers
        // (one-word heading plus 3-4 lines, no Example/Interview sections).
        if (int.parse(q.id.substring(1)) >= 883) continue;
        expect(q.answerEnglish, contains('Example:'), reason: q.id);
        expect(q.answerEnglish, contains('Interview line:'), reason: q.id);
        expect(q.answerHinglish, contains('Example:'), reason: q.id);
        expect(q.answerHinglish, contains('Interview me bolo:'), reason: q.id);
      }
    });
  });
}
