import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fynn_placement_prep/screens/username_screen.dart';
import 'package:fynn_placement_prep/state/user_data.dart';

Future<void> _loadFonts() async {
  final home = Platform.environment['HOME'];
  final roboto = FontLoader('Roboto')
    ..addFont(Future.value(ByteData.sublistView(File(
            '${Platform.environment['FLUTTER_ROOT'] ?? '$home/workspace/flutter-sdk'}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf')
        .readAsBytesSync())))
    ..addFont(Future.value(ByteData.sublistView(File(
            '${Platform.environment['FLUTTER_ROOT'] ?? '$home/workspace/flutter-sdk'}/bin/cache/artifacts/material_fonts/Roboto-Bold.ttf')
        .readAsBytesSync())));
  await roboto.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(Future.value(ByteData.sublistView(File(
            '${Platform.environment['FLUTTER_ROOT'] ?? '$home/workspace/flutter-sdk'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
        .readAsBytesSync())));
  await icons.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  group('username validation', () {
    test('accepts sensible names, rejects junk', () {
      expect(UserProfile.validate('Rishabh'), isNull);
      expect(UserProfile.validate('rishabh_hx'), isNull);
      expect(UserProfile.validate('  ab  '), isNull);
      expect(UserProfile.validate('a'), isNotNull);
      expect(UserProfile.validate(''), isNotNull);
      expect(UserProfile.validate('x' * 21), isNotNull);
      expect(UserProfile.validate('bad<script>'), isNotNull);
    });

    test('save persists and updates cache', () async {
      SharedPreferences.setMockInitialValues({});
      await UserProfile.save('  Rishabh  ');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(UserProfile.usernameKey), 'Rishabh');
      expect(UserProfile.username.value, 'Rishabh');
    });
  });

  group('update data safety', () {
    test('old data survives backup + key loss + restore', () async {
      // Simulate a pre-update user: streak, XP, progress, bookmarks.
      SharedPreferences.setMockInitialValues({
        'fynn_done_v1': ['q1', 'q2', 'q3'],
        'fynn_bookmarks_v1': ['q7'],
        'fynn_revise_v1': ['q9'],
        'fynn_activity_v1': ['2026-12-19', '2026-12-20', '2026-12-21'],
        'fynn_quiz_done_v1': 12,
        'fynn_notifications_enabled_v1': false,
        'fynn_remind_label_q5': 'Tonight at 8',
      });
      await DataGuard.writeBackup();

      // Simulate an update that drops keys.
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('fynn_done_v1');
      await prefs.remove('fynn_activity_v1');
      await prefs.remove('fynn_quiz_done_v1');
      await prefs.remove('fynn_remind_label_q5');
      // A live newer value must never be overwritten by the backup.
      await prefs.setStringList('fynn_bookmarks_v1', ['q7', 'q8']);

      final restored = await DataGuard.restoreMissing();
      expect(restored, 4);
      expect(prefs.getStringList('fynn_done_v1'), ['q1', 'q2', 'q3']);
      expect(prefs.getStringList('fynn_activity_v1')!.length, 3);
      expect(prefs.getInt('fynn_quiz_done_v1'), 12);
      expect(prefs.getString('fynn_remind_label_q5'), 'Tonight at 8');
      expect(prefs.getStringList('fynn_bookmarks_v1'), ['q7', 'q8']);
      expect(prefs.getBool('fynn_notifications_enabled_v1'), isFalse);
    });

    test('empty backup never overwrites a real one', () async {
      SharedPreferences.setMockInitialValues({
        'fynn_done_v1': ['q1'],
      });
      await DataGuard.writeBackup();
      final prefs = await SharedPreferences.getInstance();
      final snapshot = prefs.getString(DataGuard.backupKey);
      await prefs.remove('fynn_done_v1');
      await DataGuard.writeBackup(); // nothing left to snapshot
      expect(prefs.getString(DataGuard.backupKey), snapshot);
      expect(await DataGuard.restoreMissing(), 1);
    });

    test('backup export bytes round-trip non-ASCII text', () async {
      SharedPreferences.setMockInitialValues({
        'fynn_username_v1': 'अर्जुन ₹ 🎓',
        'fynn_remind_label_q5': 'कल सुबह revise करना',
      });
      final bytes = await DataGuard.exportBytes();
      final decoded = jsonDecode(utf8.decode(bytes)) as Map;
      expect(decoded['data']['fynn_username_v1'], 'अर्जुन ₹ 🎓');
      expect(decoded['data']['fynn_remind_label_q5'], 'कल सुबह revise करना');
      SharedPreferences.setMockInitialValues({});
      expect(await DataGuard.importJson(utf8.decode(bytes)), 2);
    });
  });

  testWidgets('username screen golden', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(756, 1344);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Roboto'),
      home: const UsernameScreen(hasProgress: true),
    ));
    await tester.pump();
    await expectLater(
      find.byType(UsernameScreen),
      matchesGoldenFile('goldens/username-1923.png'),
    );
  });
}
