import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fynn_placement_prep/screens/revision_screen.dart';
import 'package:fynn_placement_prep/state/practice_store.dart';
import 'package:fynn_placement_prep/widgets/glass_button.dart';
import 'package:shared_preferences/shared_preferences.dart';
// The plugin's platform store is already pinned in pubspec.lock. Its
// test implementation lets us hold or fail a real preferences write.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

const _revisionKey = 'flutter.fynn_revision_v1';
const _reviseKey = 'flutter.fynn_revise_v1';

class _ControlledPreferences extends InMemorySharedPreferencesStore {
  _ControlledPreferences(Map<String, Object> data) : super.withData(data);

  int revisionWrites = 0;
  Completer<bool>? nextRevisionWrite;
  Completer<bool>? nextMarkWrite;

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    if (key == _revisionKey) {
      revisionWrites++;
      final pending = nextRevisionWrite;
      nextRevisionWrite = null;
      if (pending != null && !await pending.future) return false;
    } else if (key == _reviseKey) {
      final pending = nextMarkWrite;
      nextMarkWrite = null;
      if (pending != null && !await pending.future) return false;
    }
    return super.setValue(valueType, key, value);
  }

  Future<Map<String, dynamic>> persistedQueue() async {
    final saved = await getAll();
    return jsonDecode(saved[_revisionKey]! as String) as Map<String, dynamic>;
  }
}

void main() {
  final store = PracticeStore.instance;
  late _ControlledPreferences preferences;
  final good = find.text('Good');
  final again = find.text('Again · 1d');
  final easy = find.text('Easy');

  Future<void> openRevision(WidgetTester tester,
      {int stage = 0, bool two = true}) async {
    SharedPreferences.resetStatic();
    preferences = _ControlledPreferences({
      _revisionKey: jsonEncode({
        'q1': {'due': '2000-01-01', 'stage': stage},
        if (two) 'q2': {'due': '2000-01-02', 'stage': 0},
      }),
      _reviseKey: ['q1', if (two) 'q2'],
    });
    SharedPreferencesStorePlatform.instance = preferences;
    await store.load();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: RevisionScreen()));
    await tester.tap(find.text('Show answer'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(good, 150);
    await tester.pumpAndSettle();
  }

  List<bool> ratingEnabledStates(WidgetTester tester) {
    final goodButton = tester.widget<GlassButton>(
      find.ancestor(of: good, matching: find.byType(GlassButton)),
    );
    final againButton = tester.widget<OutlinedButton>(
      find.ancestor(of: again, matching: find.byType(OutlinedButton)),
    );
    final easyButton = tester.widget<OutlinedButton>(
      find.ancestor(of: easy, matching: find.byType(OutlinedButton)),
    );
    return [
      goodButton.onPressed != null,
      againButton.onPressed != null,
      easyButton.onPressed != null,
    ];
  }

  tearDown(() {
    store.revisionQueue.clear();
    store.revise.clear();
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('double Good advances exactly one card and counts it once',
      (tester) async {
    await openRevision(tester);
    final pending = Completer<bool>();
    preferences.nextRevisionWrite = pending;

    // The second pointer tap arrives before a disabled-button rebuild.
    await tester.tap(good);
    await tester.tap(good);
    await tester.pumpAndSettle();
    final enabledWhileSaving =
        good.evaluate().isNotEmpty ? ratingEnabledStates(tester) : <bool>[];
    pending.complete(true);
    await tester.pumpAndSettle();

    expect(enabledWhileSaving, [false, false, false]);
    expect(preferences.revisionWrites, 1);
    expect(store.revisionQueue['q1']!.stage, 1);
    expect(store.revisionQueue['q2']!.stage, 0);
    final saved = await preferences.persistedQueue();
    expect(saved['q1']['stage'], 1);
    expect(saved['q2']['stage'], 0);
    expect(find.text('QUESTION 2 OF 2'), findsOneWidget);
    expect(find.text('Show answer'), findsOneWidget);

    await tester.tap(find.text('Show answer'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(again, 150);
    await tester.tap(again);
    await tester.pumpAndSettle();

    expect(find.text('Revision done. 1 of 2 solid.'), findsOneWidget);
    expect(preferences.revisionWrites, 2);
    expect(store.dueRevisionIds(), isEmpty);
  });

  testWidgets('mixed ratings stay disabled and preserve the first choice',
      (tester) async {
    await openRevision(tester);
    final pending = Completer<bool>();
    preferences.nextRevisionWrite = pending;

    await tester.tap(easy);
    // Later-frame taps exercise the disabled rating buttons too.
    await tester.pump();
    final enabledWhileSaving = ratingEnabledStates(tester);
    await tester.tap(again);
    await tester.tap(good);
    pending.complete(true);
    await tester.pumpAndSettle();

    expect(enabledWhileSaving, [false, false, false]);
    expect(preferences.revisionWrites, 1);
    expect(store.revisionQueue['q1']!.stage, 2);
    expect(store.revisionQueue['q2']!.stage, 0);
    expect(find.text('QUESTION 2 OF 2'), findsOneWidget);
  });

  testWidgets('last card cannot count above the session total', (tester) async {
    await openRevision(tester, two: false);
    final pending = Completer<bool>();
    preferences.nextRevisionWrite = pending;

    await tester.tap(good);
    await tester.tap(good);
    pending.complete(true);
    await tester.pumpAndSettle();

    expect(find.text('Revision done. 1 of 1 solid.'), findsOneWidget);
    expect(preferences.revisionWrites, 1);
    expect(store.revisionQueue['q1']!.stage, 1);
  });

  testWidgets('a thrown write failure leaves the rating available to retry',
      (tester) async {
    await openRevision(tester, two: false);
    final pending = Completer<bool>();
    preferences.nextRevisionWrite = pending;

    await tester.tap(good);
    await tester.pump();
    pending.completeError(PlatformException(code: 'write_failed'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Revision done. 1 of 1 solid.'), findsNothing);
    expect(find.text('Could not save your rating. Please try again.'),
        findsOneWidget);
    expect(ratingEnabledStates(tester), [true, true, true]);
    expect(store.revisionQueue['q1']!.stage, 0);
    expect((await preferences.persistedQueue())['q1']['stage'], 0);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(good);
    await tester.pumpAndSettle();
    expect(find.text('Revision done. 1 of 1 solid.'), findsOneWidget);
    expect(store.revisionQueue['q1']!.stage, 1);
    expect((await preferences.persistedQueue())['q1']['stage'], 1);
  });

  testWidgets('a failed graduation restores the card and its revision mark',
      (tester) async {
    await openRevision(tester, stage: 3, two: false);
    final pending = Completer<bool>();
    preferences.nextRevisionWrite = pending;

    await tester.tap(good);
    await tester.pump();
    pending.complete(false);
    await tester.pumpAndSettle();

    expect(find.text('Revision done. 1 of 1 solid.'), findsNothing);
    expect(ratingEnabledStates(tester), [true, true, true]);
    expect(store.revisionQueue['q1']!.stage, 3);
    expect(store.revise, contains('q1'));
    expect((await preferences.persistedQueue())['q1']['stage'], 3);
    expect((await preferences.getAll())[_reviseKey], contains('q1'));

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(good);
    await tester.pumpAndSettle();
    expect(find.text('Revision done. 1 of 1 solid.'), findsOneWidget);
    expect(store.revisionQueue, isEmpty);
    expect(store.revise, isEmpty);
    expect(await preferences.persistedQueue(), isEmpty);
    expect((await preferences.getAll())[_reviseKey], isEmpty);
  });

  testWidgets('a failed revision-mark write also leaves graduation retryable',
      (tester) async {
    await openRevision(tester, stage: 3, two: false);
    final pending = Completer<bool>();
    preferences.nextMarkWrite = pending;
    await tester.tap(good);
    await tester.pump();
    pending.complete(false);
    await tester.pumpAndSettle();

    expect(ratingEnabledStates(tester), [true, true, true]);
    expect(store.revisionQueue['q1']!.stage, 3);
    expect(store.revise, contains('q1'));
    expect((await preferences.persistedQueue())['q1']['stage'], 3);
    expect((await preferences.getAll())[_reviseKey], contains('q1'));

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(good);
    await tester.pumpAndSettle();
    expect(find.text('Revision done. 1 of 1 solid.'), findsOneWidget);
    expect(await preferences.persistedQueue(), isEmpty);
    expect((await preferences.getAll())[_reviseKey], isEmpty);
  });

  testWidgets('a stale callback cannot rate the next unrevealed card',
      (tester) async {
    await openRevision(tester);
    final pending = Completer<bool>();
    preferences.nextRevisionWrite = pending;
    final previousCallback = tester
        .widget<GlassButton>(
          find.ancestor(of: good, matching: find.byType(GlassButton)),
        )
        .onPressed!;
    await tester.tap(good);
    pending.complete(true);
    await tester.idle();
    // An old button callback can still be queued before the next frame.
    previousCallback();
    await tester.pumpAndSettle();

    expect(preferences.revisionWrites, 1);
    expect(store.revisionQueue['q2']!.stage, 0);
    expect(find.text('QUESTION 2 OF 2'), findsOneWidget);
    expect(find.text('Show answer'), findsOneWidget);
  });

  testWidgets('a late failed graduation does not restore reset progress',
      (tester) async {
    await openRevision(tester, stage: 3, two: false);
    final pending = Completer<bool>();
    preferences.nextRevisionWrite = pending;
    await tester.tap(good);
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await store.resetProgress();
    pending.complete(false);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(store.revisionQueue, isEmpty);
    expect(store.revise, isEmpty);
    expect((await preferences.getAll()).containsKey(_revisionKey), isFalse);
  });

  testWidgets('leaving during a rating does not update a disposed screen',
      (tester) async {
    await openRevision(tester);
    final pending = Completer<bool>();
    preferences.nextRevisionWrite = pending;
    await tester.tap(good);
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    pending.complete(true);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(preferences.revisionWrites, 1);
    expect((await preferences.persistedQueue())['q1']['stage'], 1);
    expect((await preferences.persistedQueue())['q2']['stage'], 0);
  });
}
