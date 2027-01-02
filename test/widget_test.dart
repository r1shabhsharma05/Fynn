import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fynn_placement_prep/app.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Home renders with the new tool cards', (WidgetTester tester) async {
    // Tall viewport so the whole scrollable Home builds at once.
    tester.view.physicalSize = const Size(390, 3600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    SharedPreferences.setMockInitialValues({'fynn_username_v1': 'Tester'});
    await tester.pumpWidget(const PlacementPrepApp());
    await tester.pumpAndSettle();
    expect(find.text('YOUR PREPARATION'), findsOneWidget);
    expect(find.text('Quick mock'), findsOneWidget);
    expect(find.text('DAILY ACTIVITY'), findsOneWidget);
    // Home is clean now: progress (+ level summary) + QOTD + quick mock + activity. No MORE TOOLS.
    expect(find.text('MORE TOOLS'), findsNothing);
    expect(find.text('Full mock interview'), findsNothing);
    expect(find.text('QUESTION OF THE DAY'), findsOneWidget);
    expect(find.text('Lvl 1 · 0 XP'), findsOneWidget);
    // Tools live in their own bottom tab now, grouped Practice / Career / Track.
    await tester.tap(find.text('Tools'));
    await tester.pumpAndSettle();
    expect(find.text('PRACTICE'), findsOneWidget);
    expect(find.text('Full mock interview'), findsOneWidget);
    expect(find.text('Aptitude quiz'), findsOneWidget);
    expect(find.text('Interview experiences'), findsOneWidget);
    expect(find.text('My Journey'), findsOneWidget);
    expect(find.text('11 TOOLS'), findsOneWidget);
    expect(find.text('Resume checklist'), findsOneWidget);
    expect(find.text('Test patterns'), findsOneWidget);
    expect(find.text('Your level'), findsOneWidget);
    // Company prep moved out of Home into its own bottom tab.
    expect(find.text('Prepare by company'), findsNothing);
    await tester.tap(find.text('Company'));
    await tester.pumpAndSettle();
    expect(find.text('Prepare by company'), findsOneWidget);
    expect(find.text('20 COMPANIES'), findsOneWidget);
  });

  testWidgets('Home fits a small phone with text scaled to 130%', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({'fynn_username_v1': 'Tester'});

    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData.fromView(tester.view).copyWith(
          textScaler: const TextScaler.linear(1.3),
        ),
        child: const PlacementPrepApp(),
      ),
    );
    await tester.pumpAndSettle();

    final heading = find.text('YOUR PREPARATION');
    expect(heading, findsOneWidget);
    final context = tester.element(heading);
    expect(MediaQuery.sizeOf(context), const Size(360, 640));
    expect(MediaQuery.textScalerOf(context).scale(10), closeTo(13, 0.01));

    await tester.scrollUntilVisible(
      find.text('DAILY ACTIVITY'),
      200,
      scrollable: find.ancestor(of: heading, matching: find.byType(Scrollable)).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('DAILY ACTIVITY'), findsOneWidget);
  });
}
