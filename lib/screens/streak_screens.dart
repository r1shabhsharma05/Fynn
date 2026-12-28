import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../widgets/perf_glass.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/question_bank.dart';
import '../state/gamification.dart';
import '../state/notifications.dart';
import '../state/practice_store.dart';
import '../state/user_data.dart';

// Fynn app theme (lib/app.dart): black & silver — near-black
// background, silver primary, green only as the streak accent.
const _white = Color(0xFFF6F6F7);

/// Fynn's own mascot: a silver fox, drawn in code so it needs no asset.
/// [sunglasses] is the streak-celebration variant.
class FynnMascot extends StatelessWidget {
  const FynnMascot({super.key, this.size = 160, this.sunglasses = false});
  final double size;
  final bool sunglasses;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _MascotPainter(sunglasses: sunglasses)),
      );
}

class _MascotPainter extends CustomPainter {
  const _MascotPainter({required this.sunglasses});
  final bool sunglasses;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    Offset p(double x, double y) => Offset(w * x, h * y);
    final fur = Paint()..color = const Color(0xFFD8D8DC);
    final furDark = Paint()..color = const Color(0xFF77777D);
    final cream = Paint()..color = const Color(0xFFF6F6F7);
    final dark = Paint()..color = const Color(0xFF111113);

    // Ears
    for (final flip in [1.0, -1.0]) {
      final ear = Path()
        ..moveTo(p(0.5 + flip * 0.13, 0.30).dx, p(0, 0.30).dy)
        ..lineTo(p(0.5 + flip * 0.34, 0.04).dx, p(0, 0.04).dy)
        ..lineTo(p(0.5 + flip * 0.40, 0.34).dx, p(0, 0.34).dy)
        ..close();
      canvas.drawPath(ear, fur);
      final inner = Path()
        ..moveTo(p(0.5 + flip * 0.22, 0.28).dx, p(0, 0.28).dy)
        ..lineTo(p(0.5 + flip * 0.33, 0.13).dx, p(0, 0.13).dy)
        ..lineTo(p(0.5 + flip * 0.36, 0.30).dx, p(0, 0.30).dy)
        ..close();
      canvas.drawPath(inner, Paint()..color = const Color(0xFF99999F));
    }
    // Head tuft
    canvas.drawCircle(p(0.5, 0.20), w * 0.09, fur);
    canvas.drawCircle(p(0.41, 0.24), w * 0.07, fur);
    canvas.drawCircle(p(0.59, 0.24), w * 0.07, fur);
    // Head
    canvas.drawOval(
        Rect.fromCenter(
            center: p(0.5, 0.55), width: w * 0.78, height: h * 0.72),
        fur);
    // Cheek shading
    canvas.drawOval(
        Rect.fromCenter(center: p(0.5, 0.66), width: w * 0.62, height: h * 0.5),
        Paint()..color = furDark.color.withValues(alpha: 0.25));
    // Muzzle
    canvas.drawOval(
        Rect.fromCenter(
            center: p(0.5, 0.72), width: w * 0.44, height: h * 0.34),
        cream);
    // Nose + smile
    canvas.drawOval(
        Rect.fromCenter(
            center: p(0.5, 0.66), width: w * 0.13, height: h * 0.08),
        dark);
    final smile = Path()
      ..moveTo(p(0.5, 0.70).dx, p(0, 0.70).dy)
      ..quadraticBezierTo(
          p(0.5, 0.79).dx, p(0, 0.79).dy, p(0.40, 0.76).dx, p(0, 0.76).dy)
      ..moveTo(p(0.5, 0.70).dx, p(0, 0.70).dy)
      ..quadraticBezierTo(
          p(0.5, 0.79).dx, p(0, 0.79).dy, p(0.60, 0.76).dx, p(0, 0.76).dy);
    canvas.drawPath(
        smile,
        Paint()
          ..color = dark.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.022
          ..strokeCap = StrokeCap.round);
    // Blush
    for (final x in [0.24, 0.76]) {
      canvas.drawOval(
          Rect.fromCenter(
              center: p(x, 0.66), width: w * 0.13, height: h * 0.07),
          Paint()..color = const Color(0xFF3FB950).withValues(alpha: 0.35));
    }
    if (sunglasses) {
      final glass = Paint()..color = const Color(0xFF141414);
      for (final x in [0.345, 0.655]) {
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromCenter(
                    center: p(x, 0.47), width: w * 0.27, height: h * 0.17),
                Radius.circular(w * 0.06)),
            glass);
        // shine
        canvas.drawLine(
            p(x - 0.07, 0.52),
            p(x + 0.02, 0.42),
            Paint()
              ..color = Colors.white.withValues(alpha: 0.5)
              ..strokeWidth = w * 0.03
              ..strokeCap = StrokeCap.round);
      }
      canvas.drawRect(
          Rect.fromCenter(
              center: p(0.5, 0.45), width: w * 0.08, height: h * 0.035),
          glass);
    } else {
      for (final x in [0.36, 0.64]) {
        canvas.drawCircle(p(x, 0.48), w * 0.045, dark);
        canvas.drawCircle(
            p(x + 0.018, 0.462), w * 0.016, Paint()..color = Colors.white);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MascotPainter old) =>
      old.sunglasses != sunglasses;
}

class StreakCelebrationScreen extends StatefulWidget {
  const StreakCelebrationScreen({super.key});

  @override
  State<StreakCelebrationScreen> createState() =>
      _StreakCelebrationScreenState();
}

class _StreakCelebrationScreenState extends State<StreakCelebrationScreen> {
  int? _selectedDay; // 0 = Sunday .. 6 = Saturday
  bool _reminderOn = true;

  static const _zipBg = Color(0xFF0B0E14);
  static const _zipGreen = Color(0xFF47E266);
  static const _zipPrimary = Color(0xFFADC6FF);
  static const _zipMuted = Color(0xFFC1C6D7);
  static const _zipCard = Color(0xD90C0E13);

  @override
  void initState() {
    super.initState();
    notificationsEnabled().then((v) {
      if (mounted) setState(() => _reminderOn = v);
    });
  }

  BoxDecoration _glass({double radius = 18}) => BoxDecoration(
        color: _zipCard,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Colors.white.withValues(alpha: .10)),
      );

  @override
  Widget build(BuildContext context) {
    final store = PracticeStore.instance;
    return Scaffold(
      backgroundColor: _zipBg,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.6),
            radius: 1.2,
            colors: [Color(0xFF14202E), _zipBg],
          ),
        ),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: store,
            builder: (context, _) {
              final streak = store.currentStreak;
              final now = DateTime.now();
              final today = DateTime(now.year, now.month, now.day);
              // Calendar week, Monday first, left to right — same
              // order as the home Daily Activity strip. Checks are
              // only days the user was really active (recorded app
              // opens); future days can never show active.
              final weekStart =
                  DateTime(now.year, now.month, now.day - (now.weekday - 1));
              const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
              const dayNames = [
                'Monday',
                'Tuesday',
                'Wednesday',
                'Thursday',
                'Friday',
                'Saturday',
                'Sunday'
              ];
              String labelFor(int i) => labels[i];
              String nameFor(int i) => dayNames[i];
              final todayIndex = now.weekday - 1;
              final selected = _selectedDay ?? todayIndex;
              final selectedDate = DateTime(
                  weekStart.year, weekStart.month, weekStart.day + selected);
              final goalDone = store.doneToday > 5 ? 5 : store.doneToday;
              // Streak may have started last week; say so, so the
              // number never looks bigger than this week's checks.
              final streakEnd = store.openedOn(today)
                  ? today
                  : DateTime(today.year, today.month, today.day - 1);
              final streakStart = DateTime(
                  streakEnd.year, streakEnd.month, streakEnd.day - streak + 1);
              final sinceNote = streak > 0 && streakStart.isBefore(weekStart)
                  ? ' · streak since '
                      '${dayNames[streakStart.weekday - 1]}'
                  : '';
              final detail = selected == todayIndex
                  ? "${nameFor(selected)} · Today's $goalDone/5 goal"
                      '${goalDone >= 5 ? ' completed' : ''}$sinceNote'
                  : selectedDate.isAfter(today)
                      ? '${nameFor(selected)} · Coming up'
                      : store.openedOn(selectedDate)
                          ? '${nameFor(selected)} · Active'
                          : '${nameFor(selected)} · Missed';
              final badgeGoal = streak < 7
                  ? 7
                  : streak < 30
                      ? 30
                      : 100;
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                      minHeight: MediaQuery.sizeOf(context).height - 70),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            decoration: _glass(radius: 999),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.local_fire_department,
                                    size: 16, color: _zipGreen),
                                SizedBox(width: 6),
                                Text('STREAK MILESTONE',
                                    style: TextStyle(
                                        color: _white,
                                        fontSize: 11,
                                        letterSpacing: 1.2,
                                        fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.close, color: _white),
                            style: IconButton.styleFrom(
                              backgroundColor: _zipCard,
                              side: BorderSide(
                                  color: Colors.white.withValues(alpha: .10)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 26),
                      Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 112,
                            height: 112,
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: _zipCard,
                              shape: BoxShape.circle,
                              border: Border.all(
                                  color: _zipGreen.withValues(alpha: .4)),
                            ),
                            child: ClipOval(
                              child: Image(
                                image: ResizeImage(
                                    AssetImage('assets/streak-cat.webp'),
                                    width: 224,
                                    height: 224),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: -10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 3),
                              decoration: BoxDecoration(
                                color: _zipCard,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                    color: _zipGreen.withValues(alpha: .4)),
                              ),
                              child: const Text('+50 XP',
                                  style: TextStyle(
                                      color: _zipGreen,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Text(streak.toString().padLeft(2, '0'),
                          style: const TextStyle(
                              color: _white,
                              fontSize: 76,
                              height: 1,
                              fontWeight: FontWeight.w900)),
                      const Text('day streak!',
                          style: TextStyle(
                              color: _zipGreen,
                              fontSize: 24,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      const Text('Come back tomorrow — keep the streak alive!',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: _zipMuted, fontSize: 13)),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: _glass(),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                for (var i = 0; i < 7; i++)
                                  _zipDay(
                                    label: labelFor(i),
                                    done: i <= todayIndex &&
                                        store.openedOn(DateTime(
                                            weekStart.year,
                                            weekStart.month,
                                            weekStart.day + i)),
                                    isToday: i == todayIndex,
                                    onTap: () =>
                                        setState(() => _selectedDay = i),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Divider(
                                color: Colors.white.withValues(alpha: .12),
                                height: 1),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(detail,
                                      style: const TextStyle(
                                          color: _zipMuted, fontSize: 12)),
                                ),
                                const Text('Tap days',
                                    style: TextStyle(
                                        color: _zipPrimary,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: _glass(),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                      'NEXT BADGE · $badgeGoal-DAY STREAK',
                                      style: const TextStyle(
                                          color: _zipMuted,
                                          fontSize: 11,
                                          letterSpacing: 1,
                                          fontWeight: FontWeight.w700)),
                                ),
                                Text('$streak / $badgeGoal days',
                                    style: const TextStyle(
                                        color: _zipGreen,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800)),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: (streak / badgeGoal).clamp(0, 1),
                                minHeight: 8,
                                backgroundColor:
                                    Colors.white.withValues(alpha: .10),
                                color: _zipGreen,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Divider(
                                color: Colors.white.withValues(alpha: .12),
                                height: 1),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const Icon(Icons.notifications_active,
                                    size: 18, color: _zipPrimary),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: Text('Daily 8:00 PM reminder',
                                      style: TextStyle(
                                          color: _white, fontSize: 13)),
                                ),
                                GestureDetector(
                                  onTap: () async {
                                    final next = !_reminderOn;
                                    setState(() => _reminderOn = next);
                                    await setNotificationsEnabled(next);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: _reminderOn
                                          ? _zipPrimary.withValues(alpha: .22)
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                          color: _zipPrimary.withValues(
                                              alpha: .45)),
                                    ),
                                    child: Text(_reminderOn ? 'ON' : 'OFF',
                                        style: const TextStyle(
                                            color: _zipPrimary,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 26),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: OutlinedButton.icon(
                          onPressed: () => _showShareSheet(context, streak),
                          icon: const Icon(Icons.share, size: 18),
                          label: const Text('SHARE MY STREAK',
                              style: TextStyle(
                                  letterSpacing: 1.2,
                                  fontWeight: FontWeight.w800)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _white,
                            backgroundColor: _zipCard,
                            side: BorderSide(
                                color: Colors.white.withValues(alpha: .14)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF007AFF),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999)),
                          ),
                          child: const Text('CONTINUE',
                              style: TextStyle(
                                  letterSpacing: 1.2,
                                  fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _zipDay({
    required String label,
    required bool done,
    required bool isToday,
    required VoidCallback onTap,
  }) =>
      GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            Text(label,
                style: TextStyle(
                    color: isToday ? _white : _zipMuted,
                    fontSize: 11,
                    fontWeight: isToday ? FontWeight.w800 : FontWeight.w600)),
            const SizedBox(height: 6),
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: done ? _zipGreen : _zipCard,
                shape: BoxShape.circle,
                border: Border.all(
                  color: done ? _zipGreen : Colors.white.withValues(alpha: .18),
                  width: 1.2,
                ),
                boxShadow: isToday
                    ? [
                        BoxShadow(
                            color: _zipGreen.withValues(alpha: .45),
                            spreadRadius: 2.5)
                      ]
                    : null,
              ),
              child: done
                  ? const Icon(Icons.check, size: 17, color: _zipBg)
                  : null,
            ),
          ],
        ),
      );

  void _showShareSheet(BuildContext context, int streak) {
    final count = streak.toString().padLeft(2, '0');
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: fynnSheetAnimation,
      backgroundColor: const Color(0xFF111318),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Share Streak Card',
                    style: TextStyle(
                        color: _white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)),
                IconButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  icon: const Icon(Icons.close, color: _white, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: _glass(radius: 14),
              child: Row(
                children: [
                  ClipOval(
                    child: Image(
                      image: ResizeImage(AssetImage('assets/streak-cat.webp'),
                          width: 96, height: 96),
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('$count Day Streak on Fynn!',
                            style: const TextStyle(
                                color: _white,
                                fontSize: 15,
                                fontWeight: FontWeight.w800)),
                        const Text(
                            'Practicing placement Qs daily · Offline-first',
                            style: TextStyle(color: _zipMuted, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(
                      text: '$count day streak on Fynn! Practicing '
                          'placement questions daily. '
                          'https://fynn.r1shabh.me'));
                  if (sheetContext.mounted) {
                    Navigator.of(sheetContext).pop();
                    ScaffoldMessenger.of(context)
                        .showSnackBar(const SnackBar(content: Text('Saved')));
                  }
                },
                icon: const Icon(Icons.content_copy, size: 17),
                label: const Text('Copy Streak Message',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF007AFF),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Next question-count milestone for the quest goal (25, 50, 100, ...).
int questGoalFor(int done) {
  for (final goal in const [25, 50, 100, 200, 400, 600, 892]) {
    if (done < goal) return goal;
  }
  return 892;
}

/// Left reference screen, honest local version: quests from real
/// progress only — Fynn has no login, so there are no fake friends.
/// "My Journey" — exact recreation of Rishabh's Goals zip design:
/// glass header, monthly open-days card, solo quest card, practice/share
/// pills, daily goal chips. Real data throughout; English UI only.
class QuestsScreen extends StatefulWidget {
  const QuestsScreen({super.key});

  @override
  State<QuestsScreen> createState() => _QuestsScreenState();
}

class _QuestsScreenState extends State<QuestsScreen> {
  static const _bg2 = Color(0xFF0B0E14);
  static const _green2 = Color(0xFF47E266);
  static const _primary2 = Color(0xFFADC6FF);
  static const _muted2 = Color(0xFFC1C6D7);
  static const _card2 = Color(0xD90C0E13);
  static const dailyGoalKey = 'fynn_daily_goal_v1';

  int _dailyGoal = 5;

  @override
  void initState() {
    super.initState();
    Gamification.refreshXp();
    SharedPreferences.getInstance().then((prefs) {
      final v = prefs.getInt(dailyGoalKey);
      if (mounted && v != null) setState(() => _dailyGoal = v);
    });
  }

  Future<void> _setDailyGoal(int v) async {
    setState(() => _dailyGoal = v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(dailyGoalKey, v);
    await DataGuard.writeBackup();
  }

  BoxDecoration _glass2({double radius = 18}) => BoxDecoration(
        color: _card2,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Colors.white.withValues(alpha: .10)),
      );

  Widget _bar(double value, Color color) => Container(
        height: 12,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: value.clamp(0, 1),
          child: Container(
            decoration: BoxDecoration(
                color: color, borderRadius: BorderRadius.circular(999)),
          ),
        ),
      );

  void _shareSheet(BuildContext context, String month, int done, int goal) {
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: fynnSheetAnimation,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(20),
        decoration: _glass2(radius: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Share $month Quest',
                    style: const TextStyle(
                        color: _white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)),
                IconButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: const Icon(Icons.close, color: _white, size: 20),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: _glass2(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$month Quest · $done / $goal Qs',
                      style: const TextStyle(
                          color: _white, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  const Text(
                      'My Journey on Fynn · just you vs yesterday\'s you',
                      style: TextStyle(color: _muted2, fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF007AFF),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999)),
                ),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(
                      text:
                          '$month Quest on Fynn: $done / $goal questions done. My Journey — just me vs yesterday\'s me. https://fynn.r1shabh.me'));
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(const SnackBar(content: Text('Copied')));
                  }
                },
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('Copy Quest Status'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = PracticeStore.instance;
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    return Scaffold(
      backgroundColor: _bg2,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.6),
            radius: 1.2,
            colors: [Color(0xFF14202E), _bg2],
          ),
        ),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: store,
            builder: (context, _) {
              final now = DateTime.now();
              final month = months[now.month - 1];
              final daysLeft =
                  PracticeStore.daysInMonth(now.year, now.month) - now.day;
              const monthGoal = 15;
              final monthDone =
                  min(store.openedCountInMonth(now.year, now.month), monthGoal);
              final done = store.done.length;
              final goal = questGoalFor(done);
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                children: [
                  Row(
                    children: [
                      Container(
                        decoration: _glass2(radius: 999),
                        child: IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.arrow_back_rounded,
                              color: _white),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('My Journey',
                                style: TextStyle(
                                    color: _white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800)),
                            Text(
                                daysLeft == 0
                                    ? '$month Quest · Last day'
                                    : '$month Quest · $daysLeft days left',
                                style: const TextStyle(
                                    color: Color(0xFFFFB595), fontSize: 12)),
                          ],
                        ),
                      ),
                      Container(
                        width: 44,
                        height: 44,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border:
                              Border.all(color: _green2.withValues(alpha: .4)),
                        ),
                        child: ClipOval(
                          child: Image(
                            image: ResizeImage(
                                AssetImage('assets/streak-cat.webp'),
                                width: 88,
                                height: 88),
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: _glass2(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                  monthDone >= monthGoal
                                      ? 'Challenge Completed!'
                                      : 'Open Fynn on $monthGoal days',
                                  style: const TextStyle(
                                      color: _white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800)),
                            ),
                            Text('$monthDone / $monthGoal',
                                style: const TextStyle(
                                    color: _green2,
                                    fontWeight: FontWeight.w700)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _bar(monthDone / monthGoal, _green2),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text('SOLO QUEST',
                      style: TextStyle(
                          color: _primary2,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4)),
                  const SizedBox(height: 4),
                  const Text(
                      'No login, no friends list — just you vs yesterday\'s you.',
                      style: TextStyle(color: _muted2, fontSize: 12)),
                  const SizedBox(height: 12),
                  LevelShareCard(),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF007AFF),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999)),
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.bolt_rounded, size: 18),
                          label: const Text('PRACTICE NOW',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _white,
                            side: BorderSide(
                                color: Colors.white.withValues(alpha: .18)),
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999)),
                          ),
                          onPressed: () => _shareSheet(
                              context, month, min(done, goal), goal),
                          icon: const Icon(Icons.share_rounded, size: 18),
                          label: const Text('SHARE',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: _glass2(),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Daily Question Goal',
                                  style: TextStyle(
                                      color: _white,
                                      fontWeight: FontWeight.w800)),
                              SizedBox(height: 2),
                              Text('Adjust your daily target',
                                  style:
                                      TextStyle(color: _muted2, fontSize: 12)),
                            ],
                          ),
                        ),
                        for (final v in [3, 5, 10])
                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: ChoiceChip(
                              label: Text('$v'),
                              selected: _dailyGoal == v,
                              onSelected: (_) => _setDailyGoal(v),
                              selectedColor:
                                  const Color(0xFF007AFF).withValues(alpha: .3),
                              backgroundColor:
                                  Colors.white.withValues(alpha: .06),
                              labelStyle: TextStyle(
                                  color: _dailyGoal == v ? _primary2 : _muted2,
                                  fontWeight: FontWeight.w700),
                              side: BorderSide(
                                  color: _dailyGoal == v
                                      ? _primary2.withValues(alpha: .5)
                                      : Colors.white.withValues(alpha: .15)),
                              showCheckmark: false,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Share progress page — exact recreation of Rishabh's reference design
/// (21 Dec), themed per level: the card gets richer as the level rises.
/// L1 Beginner warm orange (reference), L2 Learner gold+silver,
/// L3 Achiever emerald, L4 Pro royal violet, L5 Legend black+gold.
/// Picked automatically from the user's XP level.
class ShareProgressPage extends StatefulWidget {
  const ShareProgressPage({super.key});

  @override
  State<ShareProgressPage> createState() => _ShareProgressPageState();
}

class _CardTheme {
  const _CardTheme({
    required this.pageBg,
    required this.glow,
    required this.closeBg,
    required this.closeBorder,
    required this.subtitle,
    required this.cardColors,
    required this.cardBorder,
    required this.borderWidth,
    required this.shadow,
    required this.shadowAlpha,
    required this.shadowBlur,
    required this.pillBorder,
    required this.pillBg,
    required this.pillText,
    required this.catGlow,
    required this.catGlowAlpha,
    required this.yearColors,
    required this.levelColor,
    required this.levelIcon,
    required this.tileBg,
    required this.tileBorder,
    required this.tiles,
    required this.buttonColors,
    required this.buttonBorder,
    required this.buttonText,
    required this.socialBg,
    required this.socialBorder,
    required this.starColor,
    required this.stars,
    this.catAsset = 'assets/cat.webp',
  });

  final Color pageBg;
  final List<Color> glow;
  final Color closeBg;
  final Color closeBorder;
  final Color subtitle;
  final List<Color> cardColors;
  final Color cardBorder;
  final double borderWidth;
  final Color shadow;
  final double shadowAlpha;
  final double shadowBlur;
  final Color pillBorder;
  final Color pillBg;
  final Color pillText;
  final Color catGlow;
  final double catGlowAlpha;
  final List<Color> yearColors;
  final Color levelColor;
  final IconData levelIcon;
  final Color tileBg;
  final Color tileBorder;
  // (icon, label) colours for the 4 stat tiles, in order.
  final List<(Color, Color)> tiles;
  final List<Color> buttonColors;
  final Color buttonBorder;
  final Color buttonText;
  final Color socialBg;
  final Color socialBorder;
  final Color starColor;
  final int stars;
  final String catAsset;

  static const _orange = Color(0xFFFF8A00);

  static const levels = <_CardTheme>[
    // L1 Beginner — the reference card, unchanged.
    _CardTheme(
      pageBg: Color(0xFF0B0A08),
      glow: [Color(0xFF4A2A0E), Color(0xFF17100A), Color(0xFF0B0A08)],
      closeBg: Color(0xFF241B12),
      closeBorder: Color(0xFF4A3A28),
      subtitle: Color(0xFFB3A08A),
      cardColors: [Color(0xFF2A2925), Color(0xFF1C1B17)],
      cardBorder: Color(0xFFB18B4D),
      borderWidth: 1,
      shadow: _orange,
      shadowAlpha: 0.18,
      shadowBlur: 18,
      pillBorder: Color(0xFFD97A1E),
      pillBg: Color(0xFF2E1D0D),
      pillText: Color(0xFFFFD8A4),
      catGlow: _orange,
      catGlowAlpha: 0.34,
      yearColors: [Color(0xFFFFFFFD), Color(0xFFF0D29C)],
      levelColor: Color(0xFFF2D695),
      levelIcon: Icons.workspace_premium_outlined,
      tileBg: Color(0xFF322F2A),
      tileBorder: Color(0xFF4A4034),
      tiles: [
        (Color(0xFFFF7A2F), Color(0xFFD98A4C)),
        (Color(0xFFF2B53A), Color(0xFFD9A94E)),
        (Color(0xFFFFA02E), Color(0xFFD9A94E)),
        (Color(0xFFF08A6B), Color(0xFFE08A6B)),
      ],
      buttonColors: [Color(0xFFFE6F01), Color(0xFFFF8F02), Color(0xFFFFB005)],
      buttonBorder: Color(0xFFFFC46B),
      buttonText: Color(0xFF2A1602),
      socialBg: Color(0xFF241C14),
      socialBorder: Color(0xFF4A3A28),
      starColor: Color(0xFFF2D695),
      stars: 0,
    ),
    // L2 Learner — richer gold, silver accents, brighter glow.
    _CardTheme(
      pageBg: Color(0xFF0D0B06),
      glow: [Color(0xFF6B4510), Color(0xFF211708), Color(0xFF0D0B06)],
      closeBg: Color(0xFF2B2113),
      closeBorder: Color(0xFF6B5A34),
      subtitle: Color(0xFFC9B18C),
      cardColors: [Color(0xFF33302A), Color(0xFF211E18)],
      cardBorder: Color(0xFFD9B45C),
      borderWidth: 1.2,
      shadow: Color(0xFFFFB81F),
      shadowAlpha: 0.28,
      shadowBlur: 22,
      pillBorder: Color(0xFFD8D8DC),
      pillBg: Color(0xFF33270F),
      pillText: Color(0xFFFFE3A3),
      catGlow: Color(0xFFFFB81F),
      catGlowAlpha: 0.42,
      yearColors: [Colors.white, Color(0xFFF5C95C)],
      levelColor: Color(0xFFF5D67B),
      levelIcon: Icons.workspace_premium_outlined,
      tileBg: Color(0xFF3A352B),
      tileBorder: Color(0xFF6B5A34),
      tiles: [
        (Color(0xFFFF8A3D), Color(0xFFE8A45C)),
        (Color(0xFFFFC93A), Color(0xFFE8BC5E)),
        (Color(0xFFFFB02E), Color(0xFFE8BC5E)),
        (Color(0xFFD8D8DC), Color(0xFFC9C9CF)),
      ],
      buttonColors: [Color(0xFFE8930C), Color(0xFFFFB81F), Color(0xFFFFD23F)],
      buttonBorder: Color(0xFFFFE08A),
      buttonText: Color(0xFF2A1A02),
      socialBg: Color(0xFF2B2113),
      socialBorder: Color(0xFF6B5A34),
      starColor: Color(0xFFD8D8DC),
      stars: 2,
      catAsset: 'assets/cat-level2.webp',
    ),
    // L3 Achiever — emerald premium, matching the logo green.
    _CardTheme(
      pageBg: Color(0xFF04100A),
      glow: [Color(0xFF0E5C36), Color(0xFF07251A), Color(0xFF04100A)],
      closeBg: Color(0xFF0B2A1B),
      closeBorder: Color(0xFF1F6B45),
      subtitle: Color(0xFF9FD8B4),
      cardColors: [Color(0xFF10281E), Color(0xFF0A1B13)],
      cardBorder: Color(0xFF19E68C),
      borderWidth: 1.3,
      shadow: Color(0xFF19E68C),
      shadowAlpha: 0.32,
      shadowBlur: 24,
      pillBorder: Color(0xFF19E68C),
      pillBg: Color(0xFF06301D),
      pillText: Color(0xFFB8FFD9),
      catGlow: Color(0xFF19E68C),
      catGlowAlpha: 0.45,
      yearColors: [Colors.white, Color(0xFF7DFFB2)],
      levelColor: Color(0xFF7DFFB2),
      levelIcon: Icons.workspace_premium,
      tileBg: Color(0xFF173528),
      tileBorder: Color(0xFF1F6B45),
      tiles: [
        (Color(0xFFFF8A3D), Color(0xFFE8A45C)),
        (Color(0xFFFFC93A), Color(0xFFE8BC5E)),
        (Color(0xFF19E68C), Color(0xFF7DFFB2)),
        (Color(0xFF7DFFB2), Color(0xFF9FD8B4)),
      ],
      buttonColors: [Color(0xFF00B36B), Color(0xFF19E68C), Color(0xFF7DFFB2)],
      buttonBorder: Color(0xFFB8FFD9),
      buttonText: Color(0xFF03240F),
      socialBg: Color(0xFF0B2A1B),
      socialBorder: Color(0xFF1F6B45),
      starColor: Color(0xFF19E68C),
      stars: 3,
      catAsset: 'assets/cat-level3.webp',
    ),
    // L4 Pro — royal blue/violet, premium badge, star accents.
    _CardTheme(
      pageBg: Color(0xFF070716),
      glow: [Color(0xFF3B2A8F), Color(0xFF171233), Color(0xFF070716)],
      closeBg: Color(0xFF1B1740),
      closeBorder: Color(0xFF4A3FA3),
      subtitle: Color(0xFFBDB2F2),
      cardColors: [Color(0xFF211D42), Color(0xFF141126)],
      cardBorder: Color(0xFF8B7CFF),
      borderWidth: 1.4,
      shadow: Color(0xFF7C4DFF),
      shadowAlpha: 0.38,
      shadowBlur: 26,
      pillBorder: Color(0xFF8B7CFF),
      pillBg: Color(0xFF241B52),
      pillText: Color(0xFFE2DBFF),
      catGlow: Color(0xFF7C4DFF),
      catGlowAlpha: 0.5,
      yearColors: [Colors.white, Color(0xFFB7A6FF)],
      levelColor: Color(0xFFCFC4FF),
      levelIcon: Icons.workspace_premium,
      tileBg: Color(0xFF2A2450),
      tileBorder: Color(0xFF4A3FA3),
      tiles: [
        (Color(0xFFFF8A3D), Color(0xFFE8A45C)),
        (Color(0xFFFFC93A), Color(0xFFE8BC5E)),
        (Color(0xFFB7A6FF), Color(0xFFCFC4FF)),
        (Color(0xFF8B7CFF), Color(0xFFBDB2F2)),
      ],
      buttonColors: [Color(0xFF3D5AFE), Color(0xFF7C4DFF), Color(0xFFB388FF)],
      buttonBorder: Color(0xFFD1C4FF),
      buttonText: Colors.white,
      socialBg: Color(0xFF1B1740),
      socialBorder: Color(0xFF4A3FA3),
      starColor: Color(0xFFFFC93A),
      stars: 4,
      catAsset: 'assets/cat-level4.webp',
    ),
    // L5 Legend — black + gold ultimate, brightest glow, double border.
    _CardTheme(
      pageBg: Color(0xFF050403),
      glow: [Color(0xFF8A5A00), Color(0xFF2E1F04), Color(0xFF050403)],
      closeBg: Color(0xFF2B2113),
      closeBorder: Color(0xFF8A6A1F),
      subtitle: Color(0xFFE8C87A),
      cardColors: [Color(0xFF1F1A10), Color(0xFF0A0906)],
      cardBorder: Color(0xFFFFC21C),
      borderWidth: 2,
      shadow: Color(0xFFFFC21C),
      shadowAlpha: 0.5,
      shadowBlur: 30,
      pillBorder: Color(0xFFFFE08A),
      pillBg: Color(0xFFFFC21C),
      pillText: Color(0xFF1A1202),
      catGlow: Color(0xFFFFC21C),
      catGlowAlpha: 0.6,
      yearColors: [Color(0xFFFFF6D5), Color(0xFFFFC21C)],
      levelColor: Color(0xFFFFD75E),
      levelIcon: Icons.workspace_premium,
      tileBg: Color(0xFF2B2413),
      tileBorder: Color(0xFF8A6A1F),
      tiles: [
        (Color(0xFFFF8A3D), Color(0xFFE8A45C)),
        (Color(0xFFFFC21C), Color(0xFFFFD75E)),
        (Color(0xFFFFD75E), Color(0xFFE8C87A)),
        (Color(0xFFFFE873), Color(0xFFFFD75E)),
      ],
      buttonColors: [Color(0xFFB97E04), Color(0xFFFFC21C), Color(0xFFFFE873)],
      buttonBorder: Color(0xFFFFF6D5),
      buttonText: Color(0xFF1A1202),
      socialBg: Color(0xFF2B2113),
      socialBorder: Color(0xFF8A6A1F),
      starColor: Color(0xFFFFC21C),
      stars: 5,
      catAsset: 'assets/cat-level5.webp',
    ),
  ];

  static _CardTheme forLevel(int level) =>
      levels[(level - 1).clamp(0, levels.length - 1)];
}

/// The 5-level share card, exact design from level_cards.zip
/// (Stitch): glass card, orbital ring + cat + LVL badge, year,
/// plain @username with green verified badge, level pill, 2x2
/// bento stats, footer tag. Theme follows the user's XP level;
/// stats are always real. Used on Share progress and My Journey.
class LevelShareCard extends StatelessWidget {
  const LevelShareCard({super.key, this.levelOverride});

  /// Preview/testing only: render a specific level's card. Null (the
  /// app default) follows the user's real XP level.
  final int? levelOverride;

  // Zip themes: (card bg, accent glow, border, footer tag, cat asset)
  // (bg, accent, border, tag, cat, bottom-left glow, LVL badge gradient)
  static const _zipThemes =
      <(Color, Color, Color, String, String, Color, List<Color>)>[
    (
      Color(0xFF0C0E13),
      Color(0xFFFF9500),
      Color(0x73FFB595),
      'DAY ONE GRIND',
      'assets/cat-level1.webp',
      Color(0xFFFFB595),
      [Color(0xFFA8480C), Color(0xFF7C3008)]
    ),
    (
      Color(0xFF090F17),
      Color(0xFF007AFF),
      Color(0x8F60A5FA),
      'LOCKED IN',
      'assets/cat-level2-card.webp',
      Color(0xFF2DD4BF),
      [Color(0xFF0058BC), Color(0xFF004493)]
    ),
    (
      Color(0xFF08120E),
      Color(0xFF47E266),
      Color(0x8F47E266),
      'ON A ROLL',
      'assets/cat-level3-card.webp',
      Color(0xFF00D4FF),
      [Color(0xFF065F46), Color(0xFF044836)]
    ),
    (
      Color(0xFF0D0B18),
      Color(0xFFA78BFA),
      Color(0xA3A78BFA),
      'ELITE TIER',
      'assets/cat-level4-card.webp',
      Color(0xFF6366F1),
      [Color(0xFF6D28D9), Color(0xFF4C1D95)]
    ),
    (
      Color(0xFF0D0B07),
      Color(0xFFFFCC4D),
      Color(0xC7FFCC55),
      'HALL OF FAME',
      'assets/cat-level5-card.webp',
      Color(0xFFFF9132),
      [Color(0xFF784400), Color(0xFF583000)]
    ),
  ];

  static const _onSurface = Color(0xFFE2E2E9);
  static const _onVariant = Color(0xFFC1C6D7);
  static const _primary = Color(0xFFADC6FF);
  static const _secondary = Color(0xFF47E266);
  static const _tertiary = Color(0xFFFFB595);

  static BoxDecoration _glass(
          {double radius = 24, bool zipShadow = false, Color? borderColor}) =>
      BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.10),
            Colors.white.withValues(alpha: 0.03),
          ],
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
            color: borderColor ?? Colors.white.withValues(alpha: 0.16)),
        // Zip .liquid-glass-subtle drop shadow (exact zip cards).
        boxShadow: zipShadow
            ? const [
                BoxShadow(
                    color: Color(0x47000000),
                    blurRadius: 24,
                    offset: Offset(0, 10)),
              ]
            : null,
      );

  @override
  Widget build(BuildContext context) {
    final store = PracticeStore.instance;
    final year = DateTime.now().year;
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) => ValueListenableBuilder<int>(
        valueListenable: Gamification.xpNotifier,
        builder: (context, xp, _) {
          final level = levelOverride ?? Gamification.levelForXp(xp);
          final (bg, _, border, tag, catAsset, _, badgeColors) =
              _zipThemes[(level - 1).clamp(0, 4)];
          // All five levels are the exact zip designs: static zip
          // gradients + holo sheen, no animated motif, no tilt.
          // Only the logo is ours (new black logo).
          // Zip glass border per level.
          final glassBorder = switch (level) {
            2 => const Color(0xFF93C5FD).withValues(alpha: 0.22),
            3 => const Color(0xFF47E266).withValues(alpha: 0.22),
            4 => const Color(0xFFC4B5FD).withValues(alpha: 0.24),
            5 => const Color(0xFFFFD76E).withValues(alpha: 0.28),
            _ => null,
          };
          return Container(
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: border),
              boxShadow: switch (level) {
                // Zip .lvl-theme-N card shadow.
                2 => const [
                    BoxShadow(
                        color: Color(0x24007AFF),
                        blurRadius: 40,
                        offset: Offset(0, 16)),
                  ],
                3 => const [
                    BoxShadow(
                        color: Color(0x1F47E266),
                        blurRadius: 44,
                        offset: Offset(0, 18)),
                  ],
                4 => const [
                    BoxShadow(
                        color: Color(0x388B5CF6),
                        blurRadius: 54,
                        offset: Offset(0, 22)),
                  ],
                5 => const [
                    BoxShadow(
                        color: Color(0x3DFFC43D),
                        blurRadius: 60,
                        offset: Offset(0, 24)),
                  ],
                _ => null,
              },
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                // Zip .lvl-theme-N + .holo-sheen, painted exactly.
                Positioned.fill(
                  child: CustomPaint(painter: _ZipCardBgPainter(level)),
                ),
                // Zip poster-grid: dot + line grid, center-masked.
                Positioned.fill(
                  child: CustomPaint(painter: _PosterGridPainter(level)),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      // Header: logo + fynn | year PROGRESS pill
                      Row(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                  color: const Color(0xFF414755)
                                      .withValues(alpha: 0.6)),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: Image.asset('assets/fynn-logo.webp',
                                  width: 32,
                                  height: 32,
                                  cacheWidth: 64,
                                  cacheHeight: 64,
                                  fit: BoxFit.cover),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Text('fynn',
                              style: TextStyle(
                                  color: _onSurface,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.1)),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 4),
                            decoration: level == 5
                                ? BoxDecoration(
                                    gradient: const LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Color(0xF5784400),
                                          Color(0xFA583000)
                                        ]),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                        color: const Color(0xFFFFE496)
                                            .withValues(alpha: 0.65)))
                                : _glass(
                                    radius: 999,
                                    zipShadow: true,
                                    borderColor: glassBorder),
                            child: Text('$year PROGRESS',
                                style: TextStyle(
                                    color:
                                        level == 5 ? Colors.white : _onSurface,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: 0.6)),
                          ),
                        ],
                      ),
                      // Zip: card gap 12 + hero py-4.
                      const SizedBox(height: 16),
                      // Hero: orbital ring + cat + LVL badge
                      Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
                          if (level == 4 || level == 5)
                            // Zip .outer-halo: 128px solid ring.
                            Container(
                              width: 128,
                              height: 128,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: (level == 5
                                            ? const Color(0xFFFFD76E)
                                            : const Color(0xFFA78BFA))
                                        .withValues(
                                            alpha: level == 5 ? 0.35 : 0.28)),
                              ),
                            ),
                          CustomPaint(
                            size: const Size(112, 112),
                            painter: _DashedRingPainter(level),
                          ),
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                // Zip .liquid-glass-pill per level.
                                colors: switch (level) {
                                  2 => [
                                      const Color(0xFF38BDF8)
                                          .withValues(alpha: 0.28),
                                      const Color(0xFF007AFF)
                                          .withValues(alpha: 0.14),
                                    ],
                                  3 => [
                                      const Color(0xFF47E266)
                                          .withValues(alpha: 0.28),
                                      const Color(0xFF00D4FF)
                                          .withValues(alpha: 0.14),
                                    ],
                                  4 => [
                                      const Color(0xFFA78BFA)
                                          .withValues(alpha: 0.32),
                                      const Color(0xFF6366F1)
                                          .withValues(alpha: 0.18),
                                    ],
                                  5 => [
                                      const Color(0xFFFFCC4D)
                                          .withValues(alpha: 0.36),
                                      const Color(0xFFD97706)
                                          .withValues(alpha: 0.20),
                                    ],
                                  _ => [
                                      Colors.white.withValues(alpha: 0.20),
                                      Colors.white.withValues(alpha: 0.08),
                                    ],
                                },
                              ),
                              border: Border.all(
                                  color: switch (level) {
                                2 => const Color(0xFF93C5FD)
                                    .withValues(alpha: 0.48),
                                3 => const Color(0xFF47E266)
                                    .withValues(alpha: 0.48),
                                4 => const Color(0xFFC4B5FD)
                                    .withValues(alpha: 0.58),
                                5 => const Color(0xFFFFDC78)
                                    .withValues(alpha: 0.72),
                                _ => Colors.white.withValues(alpha: 0.28),
                              }),
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: const Color(0xFF414755)
                                        .withValues(alpha: 0.6)),
                              ),
                              child: ClipOval(
                                child: Image.asset(catAsset,
                                    width: 80,
                                    height: 80,
                                    cacheWidth: 160,
                                    cacheHeight: 160,
                                    fit: BoxFit.cover),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: -4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: badgeColors,
                                ),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                    color: switch (level) {
                                  2 => const Color(0xFFADC6FF)
                                      .withValues(alpha: 0.5),
                                  3 => const Color(0xFF6EE7B7)
                                      .withValues(alpha: 0.55),
                                  4 => const Color(0xFFDDD6FE)
                                      .withValues(alpha: 0.56),
                                  5 => const Color(0xFFFFE496)
                                      .withValues(alpha: 0.65),
                                  _ => const Color(0xFFFFB595)
                                      .withValues(alpha: 0.5),
                                }),
                              ),
                              child: Text(
                                  'LVL ${level.toString().padLeft(2, '0')}',
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                            ),
                          ),
                        ],
                      ),
                      // Zip: hero gap 4 + year pt-4.
                      const SizedBox(height: 8),
                      Text('$year',
                          style: TextStyle(
                              // Zip year: L1 on-surface, L2 primary,
                              // L3 secondary.
                              color: switch (level) {
                                2 || 4 => _primary,
                                3 => _secondary,
                                _ => _onSurface,
                              },
                              fontSize: 26,
                              height: 32 / 26,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4)),
                      const SizedBox(height: 4),
                      // Plain @username + green verified badge (zip).
                      ValueListenableBuilder<String?>(
                        valueListenable: UserProfile.username,
                        builder: (_, name, __) => (name == null || name.isEmpty)
                            ? const SizedBox(height: 20)
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text('@$name',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            // Zip: L1 primary, L2/L3
                                            // on-surface.
                                            color: level == 1
                                                ? _primary
                                                : _onSurface,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: -0.1)),
                                  ),
                                  const SizedBox(width: 6),
                                  const Icon(Icons.verified,
                                      color: _secondary, size: 16),
                                ],
                              ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: _glass(
                            radius: 999,
                            zipShadow: true,
                            borderColor: glassBorder),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.workspace_premium,
                                // Zip: L1 tertiary, L2 primary,
                                // L3 secondary.
                                color: switch (level) {
                                  2 || 4 => _primary,
                                  3 => _secondary,
                                  _ => _tertiary,
                                },
                                size: 16),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                  'Level $level · ${Gamification.levelName(level)} on Fynn!',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: _onSurface,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500)),
                            ),
                          ],
                        ),
                      ),
                      // Zip: hero py-4 bottom + card gap 12.
                      const SizedBox(height: 16),
                      // 2x2 bento stats, real numbers.
                      Row(
                        children: [
                          Expanded(
                              child: _bentoTile(
                                  Icons.local_fire_department,
                                  _tertiary,
                                  '${store.currentStreak}',
                                  'day streak',
                                  level)),
                          const SizedBox(width: 8),
                          Expanded(
                              child: _bentoTile(
                                  Icons.emoji_events,
                                  level == 5 ? _tertiary : _primary,
                                  '${store.longestStreak}',
                                  'longest streak',
                                  level)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                              child: _bentoTile(
                                  Icons.star,
                                  level == 4
                                      ? _primary
                                      : level == 5
                                          ? _tertiary
                                          : _secondary,
                                  '$xp',
                                  'Total XP',
                                  level)),
                          const SizedBox(width: 8),
                          Expanded(
                              child: _bentoTile(
                                  Icons.verified,
                                  level == 3
                                      ? _secondary
                                      : level == 5
                                          ? _tertiary
                                          : _primary,
                                  '${store.done.length}/${placementQuestions.length}',
                                  'questions done',
                                  level)),
                        ],
                      ),
                      // Zip: card gap 12 + footer pt-0.5.
                      const SizedBox(height: 14),
                      // Footer
                      Row(
                        children: [
                          const Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text('fynn.r1shabh.me',
                                  maxLines: 1,
                                  style: TextStyle(
                                      color: _onVariant,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500)),
                            ),
                          ),
                          const Spacer(),
                          const SizedBox(width: 8),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(tag,
                                  maxLines: 1,
                                  style: TextStyle(
                                      color: level == 4
                                          ? _primary
                                          : level == 5
                                              ? _tertiary
                                              : _secondary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      letterSpacing: 0.6)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _bentoTile(IconData icon, Color iconColor, String value, String label,
      [int level = 0]) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _glass(
          zipShadow: level >= 1 && level <= 5,
          borderColor: switch (level) {
            2 => const Color(0xFF93C5FD).withValues(alpha: 0.22),
            3 => const Color(0xFF47E266).withValues(alpha: 0.22),
            4 => const Color(0xFFC4B5FD).withValues(alpha: 0.24),
            5 => const Color(0xFFFFD76E).withValues(alpha: 0.28),
            _ => null,
          }),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFF33353A).withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: const Color(0xFF414755).withValues(alpha: 0.4)),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: _onSurface,
                        fontSize: 19,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.3)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(label,
                      maxLines: 1,
                      style: const TextStyle(color: _onVariant, fontSize: 12)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Exact zip card background: .lvl-theme-1 / .lvl-theme-2 radial
/// gradients plus the .holo-sheen diagonal. Static, as in the zips.
class _ZipCardBgPainter extends CustomPainter {
  const _ZipCardBgPainter(this.level);
  final int level;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
        rect,
        Paint()
          ..color = switch (level) {
            2 => const Color(0xFF090F17),
            3 => const Color(0xFF08120E),
            4 => const Color(0xFF0D0B18),
            5 => const Color(0xFF0D0B07),
            _ => const Color(0xFF0C0E13),
          });
    // Elliptical radial gradient: scale the canvas so a circle
    // shader becomes the CSS ellipse (rx, ry) at (cx, cy), fading
    // to transparent at [stop] of the ray.
    void glow(
        double cx, double cy, double rx, double ry, Color color, double stop) {
      canvas.save();
      canvas.translate(cx * size.width, cy * size.height);
      canvas.scale(rx * size.width, ry * size.height);
      final paint = Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          1,
          [color, color.withValues(alpha: 0)],
          [0, stop],
        );
      canvas.drawCircle(Offset.zero, 1, paint);
      canvas.restore();
    }

    // Center circle glow, top-right ellipse, bottom-left ellipse —
    // colours/alphas exactly as each zip's .lvl-theme-N.
    final diag = sqrt(size.width * size.width + size.height * size.height);
    if (level == 5) {
      glow(0.50, 0.26, diag / size.width, diag / size.height,
          const Color(0xFFFFCC4D).withValues(alpha: 0.38), 0.45);
      glow(0.88, 0.08, 0.92, 0.58,
          const Color(0xFFFFBE30).withValues(alpha: 0.46), 0.56);
      glow(0.10, 0.88, 0.75, 0.50,
          const Color(0xFFFF9132).withValues(alpha: 0.24), 0.58);
    } else if (level == 4) {
      glow(0.50, 0.27, diag / size.width, diag / size.height,
          const Color(0xFFA78BFA).withValues(alpha: 0.36), 0.45);
      glow(0.88, 0.08, 0.90, 0.55,
          const Color(0xFF8B5CF6).withValues(alpha: 0.44), 0.56);
      glow(0.10, 0.88, 0.75, 0.50,
          const Color(0xFF6366F1).withValues(alpha: 0.30), 0.58);
    } else if (level == 3) {
      glow(0.50, 0.28, diag / size.width, diag / size.height,
          const Color(0xFF47E266).withValues(alpha: 0.30), 0.45);
      glow(0.88, 0.08, 0.90, 0.55,
          const Color(0xFF47E266).withValues(alpha: 0.34), 0.56);
      glow(0.10, 0.88, 0.75, 0.50,
          const Color(0xFF00D4FF).withValues(alpha: 0.22), 0.58);
    } else if (level == 2) {
      glow(0.50, 0.27, diag / size.width, diag / size.height,
          const Color(0xFF007AFF).withValues(alpha: 0.28), 0.46);
      glow(0.88, 0.08, 0.90, 0.55,
          const Color(0xFF38BDF8).withValues(alpha: 0.34), 0.56);
      glow(0.10, 0.88, 0.75, 0.50,
          const Color(0xFF2DD4BF).withValues(alpha: 0.24), 0.58);
    } else {
      glow(0.50, 0.28, diag / size.width, diag / size.height,
          const Color(0xFFFF9500).withValues(alpha: 0.24), 0.46);
      glow(0.88, 0.08, 0.90, 0.55,
          const Color(0xFFFF9500).withValues(alpha: 0.36), 0.56);
      glow(0.10, 0.88, 0.75, 0.50,
          const Color(0xFFFFB595).withValues(alpha: 0.22), 0.58);
    }
    // .holo-sheen: linear-gradient(125deg, tint 11-14%, transparent
    // 28%, tint 6-9% 46%, transparent 62%, white 4-5%)
    final sheen = Paint()
      ..shader = ui.Gradient.linear(
        Offset(size.width * 0.08, 0),
        Offset(size.width * 0.92, size.height),
        level == 5
            ? [
                const Color(0xFFFFD76E).withValues(alpha: 0.20),
                Colors.white.withValues(alpha: 0),
                const Color(0xFFFFB446).withValues(alpha: 0.14),
                Colors.white.withValues(alpha: 0),
                Colors.white.withValues(alpha: 0.08),
              ]
            : level == 4
                ? [
                    const Color(0xFFC4B5FD).withValues(alpha: 0.18),
                    Colors.white.withValues(alpha: 0),
                    const Color(0xFF818CF8).withValues(alpha: 0.14),
                    Colors.white.withValues(alpha: 0),
                    Colors.white.withValues(alpha: 0.06),
                  ]
                : level == 3
                    ? [
                        const Color(0xFF47E266).withValues(alpha: 0.12),
                        Colors.white.withValues(alpha: 0),
                        const Color(0xFF00D4FF).withValues(alpha: 0.09),
                        Colors.white.withValues(alpha: 0),
                        Colors.white.withValues(alpha: 0.05),
                      ]
                    : level == 2
                        ? [
                            const Color(0xFF60A5FA).withValues(alpha: 0.14),
                            Colors.white.withValues(alpha: 0),
                            const Color(0xFF2DD4BF).withValues(alpha: 0.09),
                            Colors.white.withValues(alpha: 0),
                            Colors.white.withValues(alpha: 0.05),
                          ]
                        : [
                            Colors.white.withValues(alpha: 0.11),
                            Colors.white.withValues(alpha: 0),
                            Colors.white.withValues(alpha: 0.06),
                            Colors.white.withValues(alpha: 0),
                            Colors.white.withValues(alpha: 0.04),
                          ],
        level == 5
            ? const [0, 0.25, 0.45, 0.62, 1]
            : level == 4
                ? const [0, 0.26, 0.45, 0.62, 1]
                : const [0, 0.28, 0.46, 0.62, 1],
      );
    canvas.drawRect(rect, sheen);
  }

  @override
  bool shouldRepaint(_ZipCardBgPainter oldDelegate) =>
      oldDelegate.level != level;
}

/// Zip orbital ring: 1.5px dashed circle (L1 white 30%, L2 blue-300 48%).
class _DashedRingPainter extends CustomPainter {
  const _DashedRingPainter([this.level = 0]);
  final int level;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = switch (level) {
        2 => const Color(0xFF93C5FD).withValues(alpha: 0.48),
        3 => const Color(0xFF47E266).withValues(alpha: 0.52),
        4 => const Color(0xFFC4B5FD).withValues(alpha: 0.62),
        5 => const Color(0xFFFFD25F).withValues(alpha: 0.72),
        _ => Colors.white.withValues(alpha: 0.30),
      }
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final rect = Offset.zero & size;
    const dash = 6.0;
    const gap = 5.0;
    final circumference = 3.14159 * size.width;
    var start = 0.0;
    while (start < circumference) {
      canvas.drawArc(rect, start / (size.width / 2), dash / (size.width / 2),
          false, paint);
      start += dash + gap;
    }
  }

  @override
  bool shouldRepaint(_DashedRingPainter oldDelegate) =>
      oldDelegate.level != level;
}

/// Zip poster-grid, center-masked: L1 22px white dots+lines,
/// L2 26px blue lines only. Other levels keep the L1 grid.
class _PosterGridPainter extends CustomPainter {
  const _PosterGridPainter([this.level = 0]);
  final int level;
  @override
  void paint(Canvas canvas, Size size) {
    if (level == 5) {
      // Zip .sunburst-rays: conic wedges 8deg gold 8% / 16deg clear
      // from 50% 26%, masked solid to 12% fading by 66%.
      final center = Offset(size.width / 2, size.height * 0.26);
      final diag = sqrt(size.width * size.width + size.height * size.height);
      final rect = Rect.fromCircle(center: center, radius: diag);
      for (var deg = 0; deg < 360; deg += 24) {
        for (double r0 = 0; r0 < diag; r0 += 36) {
          final fade = ((0.66 - (r0 + 18) / diag) / 0.54).clamp(0.0, 1.0);
          if (fade <= 0) break;
          canvas.save();
          canvas.clipPath(Path()
            ..addOval(Rect.fromCircle(center: center, radius: r0 + 36))
            ..addOval(Rect.fromCircle(center: center, radius: r0))
            ..fillType = PathFillType.evenOdd);
          canvas.drawArc(
              rect,
              deg * pi / 180,
              8 * pi / 180,
              true,
              Paint()
                ..color =
                    const Color(0xFFFFD76E).withValues(alpha: 0.08 * fade));
          canvas.restore();
        }
      }
      return;
    }
    if (level == 4) {
      // Zip .prism-beams: 115deg repeating lines every 28px +
      // 24px dot grid, violet, ellipse-masked at 50% 34%.
      double fadeAt(double x, double y) {
        final dx = (x - size.width / 2) / (size.width * 0.46);
        final dy = (y - size.height * 0.34) / (size.height * 0.41);
        final d = sqrt(dx * dx + dy * dy);
        return ((1 - d) / 0.6).clamp(0.0, 1.0);
      }

      for (double x = 0; x < size.width; x += 24) {
        for (double y = 0; y < size.height; y += 24) {
          final fade = fadeAt(x, y);
          if (fade <= 0) continue;
          canvas.drawCircle(
              Offset(x, y),
              1,
              Paint()
                ..color =
                    const Color(0xFFC4B5FD).withValues(alpha: 0.16 * fade));
        }
      }
      // Diagonal beams: lines at 115deg spaced 28px, drawn in
      // segments so the mask fade applies along each beam.
      final dir = Offset(cos(115 * pi / 180), sin(115 * pi / 180));
      final normal = Offset(-dir.dy, dir.dx);
      final center = Offset(size.width / 2, size.height / 2);
      final diag = sqrt(size.width * size.width + size.height * size.height);
      for (double o = -diag; o < diag; o += 28) {
        for (double t = -diag; t < diag; t += 24) {
          final a = center + normal * o + dir * t;
          final b = center + normal * o + dir * (t + 24);
          final fade = fadeAt(a.dx, a.dy);
          if (fade <= 0) continue;
          canvas.drawLine(
              a,
              b,
              Paint()
                ..strokeWidth = 1
                ..color =
                    const Color(0xFFC4B5FD).withValues(alpha: 0.06 * fade));
        }
      }
      return;
    }
    if (level == 3) {
      // Zip .matrix-rings: repeating radial rings every 27px from
      // 50% 28%, green 8%, masked solid to 18% fading by 64%.
      final center = Offset(size.width / 2, size.height * 0.28);
      final diag = sqrt(size.width * size.width + size.height * size.height);
      for (double r = 27; r < diag; r += 27) {
        final fade = ((0.64 - r / diag) / 0.46).clamp(0.0, 1.0);
        if (fade <= 0) break;
        canvas.drawCircle(
            center,
            r,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1
              ..color = const Color(0xFF47E266).withValues(alpha: 0.08 * fade));
      }
      return;
    }
    // Zip mask-image: radial ellipse 90% 80% at 50% 34%, solid to
    // 35%, transparent at the edge — applies to dots and lines alike.
    double fadeAt(double x, double y) {
      final dx = (x - size.width / 2) / (size.width * 0.45);
      final dy = (y - size.height * 0.34) / (size.height * 0.40);
      final d = sqrt(dx * dx + dy * dy);
      return ((1 - d) / 0.65).clamp(0.0, 1.0);
    }

    final step = level == 2 ? 26.0 : 22.0;
    for (double x = 0; x < size.width; x += step) {
      for (double y = 0; y < size.height; y += step) {
        final fade = fadeAt(x + step / 2, y + step / 2);
        if (fade <= 0) continue;
        final line = Paint()
          ..color = level == 2
              ? const Color(0xFF60A5FA).withValues(alpha: 0.08 * fade)
              : Colors.white.withValues(alpha: 0.03 * fade)
          ..strokeWidth = 1;
        canvas.drawLine(Offset(x, y), Offset(x, y + step), line);
        canvas.drawLine(Offset(x, y), Offset(x + step, y), line);
        if (level != 2) {
          canvas.drawCircle(Offset(x, y), 1,
              Paint()..color = Colors.white.withValues(alpha: 0.14 * fade));
        }
      }
    }
  }

  @override
  bool shouldRepaint(_PosterGridPainter oldDelegate) =>
      oldDelegate.level != level;
}

class _ShareProgressPageState extends State<ShareProgressPage> {
  final _boundaryKey = GlobalKey();
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    Gamification.refreshXp();
  }

  @override
  Widget build(BuildContext context) {
    final store = PracticeStore.instance;
    final year = DateTime.now().year;
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) => ValueListenableBuilder<int>(
        valueListenable: Gamification.xpNotifier,
        builder: (context, xp, _) {
          final level = Gamification.levelForXp(xp);
          final t = _CardTheme.forLevel(level);
          return Scaffold(
            // Zip page: plain dark background, glow lives on the card.
            backgroundColor: const Color(0xFF111318),
            body: SafeArea(
              // Whole page (card + social row) always fits the screen:
              // on short phones it scales down instead of cutting the
              // social row off at the bottom / needing a scroll.
              child: LayoutBuilder(
                builder: (context, constraints) => FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: constraints.maxWidth,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: GestureDetector(
                              onTap: () => Navigator.of(context).pop(),
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Colors.white.withValues(alpha: 0.10),
                                      Colors.white.withValues(alpha: 0.03),
                                    ],
                                  ),
                                  border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.16)),
                                ),
                                child: const Icon(Icons.close,
                                    color: Color(0xFFE2E2E9), size: 20),
                              ),
                            ),
                          ),
                          // Zip main gap-12 (level 1 exact page).
                          SizedBox(height: 12),
                          const Text(
                            'Share your progress and keep\npreparing next year!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: Color(0xFFE2E2E9),
                                fontSize: 22,
                                height: 1.27,
                                letterSpacing: -0.3,
                                fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Show off your $year prep milestones',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: Color(0xFFC1C6D7), fontSize: 12),
                          ),
                          const SizedBox(height: 12),
                          RepaintBoundary(
                            key: _boundaryKey,
                            child: LevelShareCard(),
                          ),
                          // Zip: gap 12 + social row pt-4.
                          SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _SocialCircle(
                                  kind: 'whatsapp', theme: t, onTap: _share),
                              const SizedBox(width: 16),
                              _SocialCircle(
                                  kind: 'instagram', theme: t, onTap: _share),
                              const SizedBox(width: 16),
                              _SocialCircle(
                                  kind: 'linkedin', theme: t, onTap: _share),
                              const SizedBox(width: 16),
                              _SocialCircle(
                                  kind: 'share', theme: t, onTap: _share),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _share() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final boundary = _boundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('Card is not on screen yet.');
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) throw StateError('Could not encode the card.');
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/fynn-progress.png');
      await file.writeAsBytes(byteData.buffer.asUint8List());
      await Share.shareXFiles([XFile(file.path)],
          text: 'My Fynn placement prep progress — join me!');
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not share right now. $error')));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }
}

class _SocialCircle extends StatelessWidget {
  const _SocialCircle(
      {required this.kind, required this.theme, required this.onTap});
  final String kind;
  final _CardTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Widget inner;
    switch (kind) {
      case 'whatsapp':
        inner = Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: const Color(0xFF25D366)),
          child: const Stack(alignment: Alignment.center, children: [
            Icon(Icons.chat_bubble, color: Colors.white, size: 19),
            Icon(Icons.call, color: Color(0xFF25D366), size: 10),
          ]),
        );
      case 'instagram':
        inner = Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              begin: Alignment.bottomLeft,
              end: Alignment.topRight,
              colors: [
                Color(0xFFFEDA75),
                Color(0xFFFA7E1E),
                Color(0xFFD62976),
                Color(0xFF962FBF),
                Color(0xFF4F5BD5),
              ],
            ),
          ),
          child: const Icon(Icons.camera_alt_outlined,
              color: Colors.white, size: 16),
        );
      case 'linkedin':
        inner = Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: const Color(0xFF0A66C2)),
          child: const Center(
            child: Text('in',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    height: 1)),
          ),
        );
      default:
        inner = const Icon(Icons.share, color: Color(0xFFE2E2E9), size: 20);
    }
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.10),
              Colors.white.withValues(alpha: 0.03),
            ],
          ),
          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        ),
        child: Center(child: inner),
      ),
    );
  }
}
