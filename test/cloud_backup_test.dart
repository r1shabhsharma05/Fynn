import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fynn_placement_prep/screens/cloud_backup_screen.dart';
import 'package:fynn_placement_prep/screens/streak_screens.dart';
import 'package:fynn_placement_prep/state/cloud_backup.dart';
import 'package:fynn_placement_prep/state/practice_store.dart';
import 'package:fynn_placement_prep/state/user_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('unique username', () {
    test('normalize is case-insensitive, spaces become underscore', () {
      expect(CloudBackup.normalizeUsername('Rishabh_hx'), 'rishabh_hx');
      expect(CloudBackup.normalizeUsername(' rishabh HX '), 'rishabh_hx');
      expect(CloudBackup.normalizeUsername('RISHABH_HX'),
          CloudBackup.normalizeUsername('rishabh_hx'));
    });

    test('signed out / no Firebase: claim check is null, never blocks',
        () async {
      expect(CloudBackup.isAvailable, isFalse);
      expect(await CloudBackup.claimUsername('rishabh_hx'), isNull);
      expect(await CloudBackup.isUsernameAvailable('rishabh_hx'), isNull);
      expect(await CloudBackup.backupNow(), isFalse);
      expect(await CloudBackup.restoreAndMerge(), isFalse);
    });
  });

  group('mergePrefs (restore never loses data)', () {
    test('new install: cloud fills everything', () {
      final merged = CloudBackup.mergePrefs({}, {
        'fynn_username_v1': 'rishabh_hx',
        'fynn_activity_v1': ['2026-12-20', '2026-12-21'],
        'fynn_quiz_done_v1': 5,
      });
      expect(merged['fynn_username_v1'], 'rishabh_hx');
      expect(merged['fynn_activity_v1'], ['2026-12-20', '2026-12-21']);
      expect(merged['fynn_quiz_done_v1'], 5);
    });

    test('lists union: streak days, done, bookmarks from both sides', () {
      final merged = CloudBackup.mergePrefs(
        {
          'fynn_activity_v1': ['2026-12-21'],
          'fynn_done_v1': ['q1', 'q2'],
          'fynn_bookmarks_v1': ['q9'],
        },
        {
          'fynn_activity_v1': ['2026-12-19', '2026-12-20', '2026-12-21'],
          'fynn_done_v1': ['q2', 'q3'],
          'fynn_bookmarks_v1': <String>[],
        },
      );
      expect((merged['fynn_activity_v1'] as List).toSet(),
          {'2026-12-19', '2026-12-20', '2026-12-21'});
      expect((merged['fynn_done_v1'] as List).toSet(), {'q1', 'q2', 'q3'});
      expect(merged['fynn_bookmarks_v1'], ['q9']);
    });

    test('ints keep the larger (XP sources never go backwards)', () {
      final merged = CloudBackup.mergePrefs(
        {'fynn_quiz_done_v1': 9, 'fynn_mock_best_v1': 40},
        {'fynn_quiz_done_v1': 5, 'fynn_mock_best_v1': 80},
      );
      expect(merged['fynn_quiz_done_v1'], 9);
      expect(merged['fynn_mock_best_v1'], 80);
    });

    test('local string wins over older cloud (update-safe)', () {
      final merged = CloudBackup.mergePrefs(
        {'fynn_college_v1': 'GLA University', 'fynn_username_v1': 'new_name'},
        {'fynn_college_v1': 'Old College', 'fynn_username_v1': 'old_name'},
      );
      expect(merged['fynn_college_v1'], 'GLA University');
      expect(merged['fynn_username_v1'], 'new_name');
    });
  });

  group('buildPayload', () {
    test('only backup keys, pack questions excluded', () {
      final payload = CloudBackup.buildPayload({
        'fynn_username_v1': 'rishabh_hx',
        'fynn_pack_questions_v1': 'huge',
        'fynn_remind_label_q1': 'Revise',
        'unrelated_key': 'x',
      });
      expect(payload.keys.toSet(),
          {'fynn_username_v1', 'fynn_remind_label_q1'});
    });

    test('oversized photo dropped, rest still backs up', () {
      final payload = CloudBackup.buildPayload({
        'fynn_username_v1': 'rishabh_hx',
        UserProfile.photoKey: 'a' * (CloudBackup.maxPayloadBytes + 1),
      });
      expect(payload.containsKey(UserProfile.photoKey), isFalse);
      expect(payload['fynn_username_v1'], 'rishabh_hx');
    });
  });

  group('account isolation (issue 47)', () {
    test('isForeignData: only a different non-empty owner is foreign', () {
      expect(CloudBackup.isForeignData('uid-a', 'uid-b'), isTrue);
      expect(CloudBackup.isForeignData('uid-a', 'uid-a'), isFalse);
      expect(CloudBackup.isForeignData(null, 'uid-a'), isFalse);
      expect(CloudBackup.isForeignData('', 'uid-a'), isFalse);
    });

    test('account switch clears previous user data before any upload',
        () async {
      SharedPreferences.setMockInitialValues({
        CloudBackup.ownerUidKey: 'uid-a',
        'fynn_username_v1': 'user_a',
        UserProfile.photoKey: 'photo-a',
        'fynn_done_v1': ['q1', 'q2'],
        'fynn_activity_v1': ['2026-12-27'],
        'fynn_remind_label_q1': 'Revise',
        DataGuard.backupKey: '{"data":{"fynn_username_v1":"user_a"}}',
        'fynn_pack_questions_v1': 'pack-content-stays',
      });
      final cleared = await CloudBackup.isolateLocalDataForAccount('uid-b');
      expect(cleared, isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(CloudBackup.ownerUidKey), 'uid-b');
      // Nothing of user A remains for B to see or upload.
      expect(prefs.getString('fynn_username_v1'), isNull);
      expect(prefs.getString(UserProfile.photoKey), isNull);
      expect(prefs.getStringList('fynn_done_v1'), isNull);
      expect(prefs.getStringList('fynn_activity_v1'), isNull);
      expect(prefs.getString('fynn_remind_label_q1'), isNull);
      expect(prefs.getString(DataGuard.backupKey), isNull);
      expect(UserProfile.username.value, isNull);
      expect(PracticeStore.instance.done, isEmpty);
      // Downloaded question-pack content is not user data.
      expect(prefs.getString('fynn_pack_questions_v1'),
          'pack-content-stays');
    });

    test('same account and first sign-in keep local data', () async {
      SharedPreferences.setMockInitialValues({
        'fynn_username_v1': 'offline_user',
        'fynn_done_v1': ['q1'],
      });
      // First sign-in adopts offline data and tags the owner.
      expect(await CloudBackup.isolateLocalDataForAccount('uid-a'), isFalse);
      var prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(CloudBackup.ownerUidKey), 'uid-a');
      expect(prefs.getString('fynn_username_v1'), 'offline_user');
      // Same account signing back in keeps everything.
      expect(await CloudBackup.isolateLocalDataForAccount('uid-a'), isFalse);
      prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('fynn_done_v1'), ['q1']);
    });
  });

  group('goldens', () {
    setUpAll(() async {
      final roboto = FontLoader('Roboto')
        ..addFont(Future.value(ByteData.sublistView(File(
                '${Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/workspace/flutter-sdk'}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf')
            .readAsBytesSync())))
        ..addFont(Future.value(ByteData.sublistView(File(
                '${Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/workspace/flutter-sdk'}/bin/cache/artifacts/material_fonts/Roboto-Bold.ttf')
            .readAsBytesSync())));
      await roboto.load();
      final icons = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(File(
                '${Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/workspace/flutter-sdk'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
            .readAsBytesSync())));
      await icons.load();
    });

    testWidgets('golden cloud backup login (skip = offline)', (tester) async {
      SharedPreferences.setMockInitialValues({});
      CloudBackup.accountEmail.value = null;
      tester.view.physicalSize = const Size(756, 1344);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: CloudBackupScreen(),
      ));
      await tester.pump();
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('Skip for now — use offline'), findsOneWidget);
      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('goldens/login-2351.png'));
    });

    testWidgets('golden share card plain @username + verified badge',
        (tester) async {
      SharedPreferences.setMockInitialValues(
          {'fynn_username_v1': 'Rishabh_hx'});
      await UserProfile.load();
      final store = PracticeStore.instance;
      final now = DateTime.now();
      store.activityDays
        ..clear()
        ..addAll([
          for (var i = 0; i < 3; i++)
            PracticeStore.dateKey(DateTime(now.year, now.month, now.day - i)),
        ]);
      store.done
        ..clear()
        ..addAll([for (var i = 0; i < 15; i++) 'q$i']);
      tester.view.physicalSize = const Size(756, 1344);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: ShareProgressPage(),
      ));
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 1500)));
      await tester.pump();
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 1500)));
      await tester.pump();
      expect(find.text('@Rishabh_hx'), findsOneWidget);
      // Green verified badge next to the plain username text.
      expect(
          find.byWidgetPredicate((w) =>
              w is Icon &&
              w.icon == Icons.verified &&
              w.color == const Color(0xFF47E266)),
          findsOneWidget);
      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('goldens/share-username2-2352.png'));
    });
  });
}
