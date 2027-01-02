import 'dart:math';

import 'package:flutter/material.dart';

import '../widgets/perf_glass.dart';

import '../data/question_bank.dart';
import '../state/daily_goal.dart';
import '../state/gamification.dart';
import '../state/practice_store.dart';
import '../state/question_of_day.dart';
import '../state/study_plan.dart';
import '../state/user_data.dart';
import '../widgets/answer_check.dart';
import '../widgets/notifications_sheet.dart';
import '../widgets/scroll_reveal.dart';
import 'gamification_screen.dart';
import 'plan_screen.dart';
import 'profile_screen.dart';
import 'question_bank_screen.dart';
import 'streak_screens.dart';

// Exact recreation of Rishabh's Home_Screen.zip (Fynn Home —
// LiquidGlass): floating glass pill header (profile corner, bell,
// tune), glass search, YOUR PREPARATION card, Bookmarks/Revise
// split pills, QUESTION OF THE DAY card, Quick mock card, target
// drive + continue practice strip, DAILY ACTIVITY 7-day strip,
// floating glass tab bar
// (in app.dart shell), plus the zip's QoD / mock / profile /
// notifications sheets. Real app data wired into every element;
// nothing added beyond the design.
const _bg = Color(0xFF0B0E14);
const _onSurface = Color(0xFFE2E2E9);
const _variant = Color(0xFFC1C6D7);
const _primary = Color(0xFFADC6FF);
const _primaryContainer = Color(0xFF4B8EFF);
const _secondary = Color(0xFF47E266);
const _tertiary = Color(0xFFFFB595);
const _outlineVariant = Color(0xFF414755);
const _surfaceHighest = Color(0xFF33353A);

BoxDecoration _glass({double radius = 24, bool subtle = false}) =>
    BoxDecoration(
      gradient: LinearGradient(
        begin: const Alignment(-0.6, -1),
        end: const Alignment(0.6, 1),
        colors: [
          Colors.white.withValues(alpha: subtle ? 0.10 : 0.13),
          Colors.white.withValues(alpha: subtle ? 0.03 : 0.04),
        ],
      ),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
          color: Colors.white.withValues(alpha: subtle ? 0.16 : 0.20)),
      boxShadow: const [
        BoxShadow(
            color: Color(0x5C000000), blurRadius: 36, offset: Offset(0, 16)),
      ],
    );

BoxDecoration _pill() => BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: 0.20),
          Colors.white.withValues(alpha: 0.08),
        ],
      ),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
      boxShadow: const [
        BoxShadow(
            color: Color(0x42000000), blurRadius: 18, offset: Offset(0, 6)),
      ],
    );

BoxDecoration _cta({double radius = 999}) => BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xEB0058BC), Color(0xF5004493)],
      ),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: const Color(0x73ADC6FF)),
      boxShadow: const [
        BoxShadow(
            color: Color(0x73004493), blurRadius: 28, offset: Offset(0, 10)),
      ],
    );

/// Ambient blue/sky/green glow background from the zip, shared by
/// the home body and the shell's floating tab bar area.
class HomeAmbientBackground extends StatelessWidget {
  const HomeAmbientBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          color: _bg,
          gradient: RadialGradient(
            center: Alignment(-0.7, -0.95),
            radius: 1.1,
            colors: [Color(0x47007AFF), Colors.transparent],
          ),
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0.85, -0.7),
              radius: 1.0,
              colors: [Color(0x2938BDF8), Colors.transparent],
            ),
          ),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, 1.05),
                radius: 1.1,
                colors: [Color(0x1F30D158), Colors.transparent],
              ),
            ),
            child: child,
          ),
        ),
      );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onSettings});
  final VoidCallback onSettings;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _store = PracticeStore.instance;
  final _search = TextEditingController();
  bool _notifUnread = true;
  bool _streakLabel = false;

  @override
  void initState() {
    super.initState();
    DailyGoal.load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toast(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.check_circle_rounded, color: _secondary, size: 18),
        const SizedBox(width: 8),
        Flexible(
            child: Text(message,
                style: const TextStyle(color: _onSurface, fontSize: 12))),
      ]),
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xE62A2E38),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      margin: const EdgeInsets.fromLTRB(48, 0, 48, 96),
      duration: const Duration(milliseconds: 2200),
    ));

  void _openSaved({bool bookmarks = false}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
        settings: RouteSettings(name: bookmarks ? 'bookmarks' : 'revise'),
        builder: (_) => QuestionBankScreen(
            title: bookmarks ? 'Bookmarks' : 'Revise questions',
            onlyBookmarks: bookmarks,
            onlyRevise: !bookmarks),
      ));

  void _openSearch(String query) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'questions_search'),
        builder: (_) =>
            QuestionBankScreen(title: 'Questions', initialSearch: query.trim()),
      ));

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _bg,
        body: HomeAmbientBackground(
          child: SafeArea(
            bottom: false,
            child: AnimatedBuilder(
              animation: _store,
              // Fill the viewport: extra height is shared between the
              // section gaps so the activity card sits just above the
              // floating nav with no dead space; taller content (small
              // screens) still scrolls with the same 12px gaps.
              builder: (context, _) => CustomScrollView(
                key: const PageStorageKey('home-scroll'),
                physics: const SmoothScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    sliver: SliverFillRemaining(
                      hasScrollBody: false,
                      child: Column(children: [
                        RepaintBoundary(child: _header()),
                        const Spacer(),
                        const SizedBox(height: 12),
                        _searchBar(),
                        const Spacer(),
                        const SizedBox(height: 12),
                        RevealOnScroll(
                            child: RepaintBoundary(child: _preparationCard())),
                        const Spacer(),
                        const SizedBox(height: 12),
                        Row(children: [
                          Expanded(
                              child: _splitPill(
                                  icon: Icons.bookmarks_rounded,
                                  iconColor: _primary,
                                  label: 'Bookmarks',
                                  count: _store.bookmarks.length,
                                  onTap: () => _openSaved(bookmarks: true))),
                          const SizedBox(width: 12),
                          Expanded(
                              child: _splitPill(
                                  icon: Icons.replay_rounded,
                                  iconColor: _secondary,
                                  label: 'Revise',
                                  count: _store.revise.length,
                                  onTap: () => _openSaved())),
                        ]),
                        const Spacer(),
                        const SizedBox(height: 12),
                        RevealOnScroll(delayMs: 60, child: _qotdCard()),
                        const Spacer(),
                        const SizedBox(height: 12),
                        RevealOnScroll(delayMs: 90, child: _quickMockCard()),
                        const Spacer(),
                        const SizedBox(height: 12),
                        RevealOnScroll(
                            delayMs: 120, child: _driveContinueStrip()),
                        const Spacer(),
                        const SizedBox(height: 12),
                        RevealOnScroll(delayMs: 150, child: _activityCard()),
                        // Small clearance inside the fill so the card
                        // ends right above the floating nav.
                        SizedBox(
                            height: 16 + MediaQuery.paddingOf(context).bottom),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  // ---- Header: floating glass pill, profile corner + bell + tune.
  Widget _header() => glassCard(
        Container(
          decoration: _pill(),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: _openProfile,
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Row(children: [
                    _avatar(36, dot: true),
                    const SizedBox(width: 8),
                    Flexible(
                      child: ValueListenableBuilder<String?>(
                        valueListenable: UserProfile.username,
                        builder: (_, name, __) => Text(
                          (name == null || name.isEmpty) ? 'Rishabh' : name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: _onSurface,
                              fontSize: 15,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
            _headerIcon(
              icon: Icons.share_rounded,
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  settings: const RouteSettings(name: 'share_progress'),
                  builder: (_) => const ShareProgressPage())),
            ),
            const SizedBox(width: 4),
            _headerIcon(
              icon: Icons.notifications_rounded,
              dot: _notifUnread,
              onTap: _showNotificationsSheet,
            ),
            const SizedBox(width: 4),
            _headerIcon(icon: Icons.tune_rounded, onTap: widget.onSettings),
          ]),
        ),
        999,
      );

  Widget _avatar(double size, {bool dot = false}) => Stack(children: [
        ValueListenableBuilder<String?>(
          valueListenable: UserProfile.photoBase64,
          builder: (_, photo, __) => ValueListenableBuilder<String?>(
            valueListenable: UserProfile.avatar,
            builder: (_, avatar, ___) => Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border:
                    Border.all(color: _outlineVariant.withValues(alpha: 0.6)),
                image: DecorationImage(
                  fit: BoxFit.cover,
                  image: avatarProvider(photo, avatar, size),
                ),
              ),
            ),
          ),
        ),
        if (dot)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: _secondary,
                shape: BoxShape.circle,
                border: Border.all(color: _bg, width: 2),
              ),
            ),
          ),
      ]);

  Widget _headerIcon(
          {required IconData icon,
          required VoidCallback onTap,
          bool dot = false}) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: _surfaceHighest.withValues(alpha: 0.55),
            shape: BoxShape.circle,
            border: Border.all(color: _outlineVariant.withValues(alpha: 0.45)),
          ),
          child: Stack(alignment: Alignment.center, children: [
            Icon(icon, color: _onSurface, size: 18),
            if (dot)
              const Positioned(
                top: 6,
                right: 8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                      color: _primaryContainer, shape: BoxShape.circle),
                  child: SizedBox(width: 8, height: 8),
                ),
              ),
          ]),
        ),
      );

  // ---- Search pill.
  Widget _searchBar() => glassCard(
        Container(
          decoration: _glass(radius: 999, subtle: true),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(children: [
            const Icon(Icons.search_rounded, color: _variant, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _search,
                onSubmitted: _openSearch,
                textInputAction: TextInputAction.search,
                style: const TextStyle(color: _onSurface, fontSize: 14),
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: 'Search DSA, SQL, companies...',
                  hintStyle: TextStyle(color: _variant, fontSize: 14),
                ),
              ),
            ),
          ]),
        ),
        999,
      );

  // ---- YOUR PREPARATION card.
  Widget _preparationCard() {
    final done = _store.done.length;
    final total = placementQuestions.length;
    final progress = total == 0 ? 0.0 : done / total;
    return glassCard(
      Container(
        decoration: _glass(),
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(
              child: Text('YOUR PREPARATION',
                  style: TextStyle(
                      color: _variant,
                      fontSize: 12,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w500)),
            ),
            ValueListenableBuilder<int>(
              valueListenable: Gamification.xpNotifier,
              builder: (context, xp, _) {
                return InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          settings: const RouteSettings(name: 'gamification'),
                          builder: (_) => const GamificationScreen())),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: _surfaceHighest.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                          color: _outlineVariant.withValues(alpha: 0.35)),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.emoji_events_rounded,
                          color: _secondary, size: 14),
                      const SizedBox(width: 4),
                      Text('Lvl ${Gamification.levelForXp(xp)} · $xp XP',
                          style: const TextStyle(
                              color: _onSurface,
                              fontSize: 12,
                              fontWeight: FontWeight.w500)),
                    ]),
                  ),
                );
              },
            ),
          ]),
          const SizedBox(height: 8),
          Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text('${(progress * 100).round()}%',
                    style: const TextStyle(
                        color: _onSurface,
                        fontSize: 26,
                        height: 1.2,
                        fontWeight: FontWeight.w700)),
                const SizedBox(width: 8),
                Expanded(
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      ValueListenableBuilder<int>(
                        valueListenable: DailyGoal.notifier,
                        builder: (_, goal, __) => Text(
                            'Today ${DailyGoal.cappedProgress(_store.doneToday, goal)}/$goal',
                            style: const TextStyle(
                                color: _secondary,
                                fontSize: 12,
                                fontFeatures: [FontFeature.tabularFigures()])),
                      ),
                      Text('$done of $total Qs',
                          style: const TextStyle(
                              color: _variant,
                              fontSize: 12,
                              fontFeatures: [FontFeature.tabularFigures()])),
                    ],
                  ),
                ),
              ]),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: max(progress, 0.02),
              minHeight: 8,
              backgroundColor: _surfaceHighest.withValues(alpha: 0.65),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(_primaryContainer),
            ),
          ),
        ]),
      ),
      24,
    );
  }

  // ---- Bookmarks / Revise split pills.
  Widget _splitPill(
          {required IconData icon,
          required Color iconColor,
          required String label,
          required int count,
          required VoidCallback onTap}) =>
      glassCard(
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(24),
            child: Container(
              decoration: _glass(subtle: true),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(children: [
                Icon(icon, color: iconColor, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(label,
                      style: const TextStyle(
                          color: _onSurface,
                          fontSize: 15,
                          fontWeight: FontWeight.w600)),
                ),
                Text('$count',
                    style: const TextStyle(color: _variant, fontSize: 12)),
              ]),
            ),
          ),
        ),
        24,
      );

  // ---- QUESTION OF THE DAY card.
  Widget _qotdCard() {
    final question = questionOfTheDay();
    return glassCard(
      Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showQotdSheet(question),
          borderRadius: BorderRadius.circular(24),
          child: Container(
            decoration: _glass(),
            padding: const EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Expanded(
                  child: Text('QUESTION OF THE DAY',
                      style: TextStyle(
                          color: _variant,
                          fontSize: 12,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w500)),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: _surfaceHighest.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                        color: _outlineVariant.withValues(alpha: 0.4)),
                  ),
                  child: Text(question.difficulty.toUpperCase(),
                      style: const TextStyle(
                          color: _onSurface,
                          fontSize: 12,
                          fontWeight: FontWeight.w500)),
                ),
              ]),
              const SizedBox(height: 4),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child:
                      Icon(Icons.lightbulb_rounded, color: _primary, size: 18),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(question.question,
                      style: const TextStyle(
                          color: _onSurface,
                          fontSize: 15,
                          height: 1.35,
                          fontWeight: FontWeight.w600)),
                ),
                const SizedBox(width: 12),
                const Icon(Icons.arrow_forward_rounded,
                    color: _onSurface, size: 18),
              ]),
              Padding(
                padding: const EdgeInsets.only(left: 26, top: 2),
                child: Text(placementSections[int.parse(question.section)].name,
                    style: const TextStyle(color: _variant, fontSize: 12)),
              ),
            ]),
          ),
        ),
      ),
      24,
    );
  }

  // ---- Quick mock card.
  Widget _quickMockCard() => glassCard(
        Container(
          decoration: _glass(),
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(children: [
                      Icon(Icons.play_arrow_rounded, color: _primary, size: 18),
                      SizedBox(width: 4),
                      Flexible(
                        child: Text('Quick mock',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: _onSurface,
                                fontSize: 17,
                                fontWeight: FontWeight.w600)),
                      ),
                    ]),
                    const SizedBox(height: 2),
                    const Text('5 random Qs · rate answers',
                        style: TextStyle(color: _variant, fontSize: 12)),
                  ]),
            ),
            const SizedBox(width: 12),
            InkWell(
              onTap: _showMockSheet,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                decoration: _cta(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.play_arrow_rounded, color: Colors.white, size: 18),
                  SizedBox(width: 4),
                  Text('Start',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ]),
        ),
        24,
      );

  // ---- Target drive + continue practice strip (updated zip).
  // Real data: saved drive target (company + days left) and the
  // section with the most progress that is not finished yet. No
  // drive set -> honest "Set drive date", never a fake company.
  Widget _driveContinueStrip() {
    // Continue section: most done, still incomplete; fresh users
    // start at HR & Introduction like the design.
    var section = 0, sectionDone = 0, sectionTotal = 0;
    for (var i = 0; i < placementSections.length; i++) {
      final qs = placementQuestions.where((q) => q.section == '$i');
      final d = qs.where((q) => _store.done.contains(q.id)).length;
      if (i == 0) {
        sectionDone = d;
        sectionTotal = qs.length;
      }
      if (d > sectionDone && d < qs.length) {
        section = i;
        sectionDone = d;
        sectionTotal = qs.length;
      }
    }
    final sectionName =
        placementSections[section].name.replaceAll('& Introduction', '& Intro');
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: FutureBuilder<DriveTarget?>(
            future: DriveTargetStore.load(),
            builder: (context, snapshot) {
              final drive = snapshot.data;
              final days = drive?.daysLeft() ?? -1;
              final hasDrive = drive != null && days >= 0;
              return _stripCard(
                eyebrow: hasDrive
                    ? '$days ${days == 1 ? 'DAY' : 'DAYS'} LEFT'
                    : 'NO DRIVE SET',
                eyebrowColor: _tertiary,
                title: hasDrive
                    ? (drive.company?.name ?? 'Target drive')
                    : 'Set drive date',
                icon: Icons.event_rounded,
                iconColor: _tertiary,
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    settings: const RouteSettings(name: 'drive_plan'),
                    builder: (_) => const DrivePlanScreen())),
              );
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _stripCard(
            eyebrow: 'CONTINUE · $sectionDone/$sectionTotal',
            eyebrowColor: _primary,
            title: sectionName,
            icon: Icons.play_circle_filled_rounded,
            iconColor: _primary,
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                settings: const RouteSettings(name: 'continue_section'),
                builder: (_) => QuestionBankScreen(
                    sectionId: '$section',
                    title: placementSections[section].name))),
          ),
        ),
      ]),
    );
  }

  Widget _stripCard(
          {required String eyebrow,
          required Color eyebrowColor,
          required String title,
          required IconData icon,
          required Color iconColor,
          required VoidCallback onTap}) =>
      glassCard(
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(24),
            child: Container(
              decoration: _glass(subtle: true, radius: 24),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(children: [
                Expanded(
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(eyebrow,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: eyebrowColor,
                                fontSize: 12,
                                letterSpacing: 0.8,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ])),
                        const SizedBox(height: 2),
                        Text(title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: _onSurface,
                                fontSize: 15,
                                fontWeight: FontWeight.w600)),
                      ]),
                ),
                const SizedBox(width: 8),
                Icon(icon, color: iconColor, size: 20),
              ]),
            ),
          ),
        ),
        24,
      );

  // ---- DAILY ACTIVITY 7-day strip (real current week).
  Widget _activityCard() {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    final days = [for (var i = 0; i < 7; i++) monday.add(Duration(days: i))];
    final opened = days.where(_store.openedOn).length;
    final today = DateTime(now.year, now.month, now.day);
    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return glassCard(
      Container(
        decoration: _glass(),
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Row(children: [
            Expanded(
              child: Row(children: [
                const Flexible(
                  child: Text('DAILY ACTIVITY',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: _variant,
                          fontSize: 12,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w500)),
                ),
                const SizedBox(width: 8),
                Text('$opened / 7 days',
                    style: const TextStyle(color: _secondary, fontSize: 12)),
              ]),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => setState(() => _streakLabel = !_streakLabel),
              child: Container(
                decoration: _pill(),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(
                      _streakLabel
                          ? '${_store.currentStreak}d streak'
                          : 'This week',
                      style: const TextStyle(color: _onSurface, fontSize: 12)),
                  const SizedBox(width: 4),
                  const Icon(Icons.expand_more_rounded,
                      color: _onSurface, size: 14),
                ]),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            for (var i = 0; i < 7; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  // Tap only shows the date — activity is real data,
                  // clicking never marks a day active.
                  onTap: () {
                    const months = [
                      'Jan',
                      'Feb',
                      'Mar',
                      'Apr',
                      'May',
                      'Jun',
                      'Jul',
                      'Aug',
                      'Sep',
                      'Oct',
                      'Nov',
                      'Dec'
                    ];
                    _toast(
                        '${months[days[i].month - 1]} ${days[i].day}, ${days[i].year}');
                  },
                  child: Container(
                    decoration:
                        (_store.openedOn(days[i]) && !days[i].isAfter(today))
                            ? _cta(radius: 24)
                            : BoxDecoration(
                                color: _surfaceHighest.withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(24),
                              ),
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(children: [
                      Text(letters[i],
                          style: TextStyle(
                              color: (_store.openedOn(days[i]) &&
                                      !days[i].isAfter(today))
                                  ? Colors.white
                                  : _variant,
                              fontSize: 12)),
                      const SizedBox(height: 2),
                      Text('${days[i].day}',
                          style: TextStyle(
                              color: (_store.openedOn(days[i]) &&
                                      !days[i].isAfter(today))
                                  ? Colors.white
                                  : (days[i].isAfter(today)
                                      ? _variant
                                      : _onSurface),
                              fontSize: 12,
                              fontWeight: FontWeight.w500)),
                    ]),
                  ),
                ),
              ),
            ],
          ]),
        ]),
      ),
      24,
    );
  }

  // ---- Sheets (zip layout, real data).
  Future<void> _sheet(Widget child) => showModalBottomSheet<void>(
        context: context,
        sheetAnimationStyle: fynnSheetAnimation,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: Colors.black.withValues(alpha: 0.6),
        builder: (_) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: blurredSheet(
            Container(
              decoration: _glass(),
              padding: const EdgeInsets.all(20),
              child: child,
            ),
            24,
          ),
        ),
      );

  Widget _sheetHeader(String label, {Color color = _primary}) => Row(children: [
        Expanded(
          child: Text(label,
              style: TextStyle(
                  color: color,
                  fontSize: 12,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w500)),
        ),
        InkWell(
          onTap: () => Navigator.of(context).pop(),
          child: const Icon(Icons.close_rounded, color: _variant, size: 18),
        ),
      ]);

  // Teacher flow: question first, type answer + submit for a keyword
  // score (English/Hinglish dono), reveal anytime, correct answer with
  // English/Hinglish toggle. Answer never opens directly.
  void _showQotdSheet(PlacementQuestion question) {
    _sheet(Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sheetHeader('QUESTION OF THE DAY'),
        const SizedBox(height: 12),
        Text(question.question,
            style: const TextStyle(
                color: _onSurface,
                fontSize: 17,
                height: 1.3,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Text(placementSections[int.parse(question.section)].name,
            style: const TextStyle(color: _variant, fontSize: 12)),
        const SizedBox(height: 16),
        TypedAnswerCheck(
          question: question,
          onScored: (percent) async {
            if (percent >= 0 &&
                percent < 50 &&
                !_store.revise.contains(question.id)) {
              await _store.toggleRevise(question.id);
            }
          },
        ),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () async {
                if (!_store.bookmarks.contains(question.id)) {
                  await _store.toggleBookmark(question.id);
                }
                if (mounted) {
                  Navigator.of(context).pop();
                  _toast('Saved to Bookmarks');
                }
              },
              child: Container(
                decoration: _pill(),
                padding: const EdgeInsets.symmetric(vertical: 12),
                alignment: Alignment.center,
                child: const Text('Bookmark',
                    style: TextStyle(color: _onSurface, fontSize: 12)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () async {
                if (!_store.done.contains(question.id)) {
                  await _store.toggleDone(question.id);
                }
                if (mounted) {
                  Navigator.of(context).pop();
                  _toast('+10 XP earned');
                }
              },
              child: Container(
                decoration: _cta(),
                padding: const EdgeInsets.symmetric(vertical: 12),
                alignment: Alignment.center,
                child: const Text('Mark done (+10 XP)',
                    style: TextStyle(color: Colors.white, fontSize: 12)),
              ),
            ),
          ),
        ]),
      ],
    ));
  }

  void _showMockSheet() {
    final pool = placementQuestions.toList()..shuffle(Random());
    final questions = pool.take(min(5, pool.length)).toList();
    var index = 0;
    final scores = <int>[];
    _sheet(StatefulBuilder(
      builder: (context, setSheetState) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sheetHeader('MOCK · ${index + 1} OF ${questions.length}'),
          const SizedBox(height: 12),
          Text(questions[index].question,
              style: const TextStyle(
                  color: _onSurface,
                  fontSize: 17,
                  height: 1.3,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 16),
          TypedAnswerCheck(
            key: ValueKey('mock-${questions[index].id}-$index'),
            question: questions[index],
            onScored: (percent) async {
              if (percent >= 0) scores.add(percent);
              if ((percent < 50) &&
                  !_store.revise.contains(questions[index].id)) {
                await _store.toggleRevise(questions[index].id);
              }
            },
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () async {
                  if (!_store.revise.contains(questions[index].id)) {
                    await _store.toggleRevise(questions[index].id);
                  }
                  if (!context.mounted) return;
                  if (index + 1 >= questions.length) {
                    Navigator.of(context).pop();
                    _toast(scores.isEmpty
                        ? 'Mock session complete'
                        : 'Mock complete · avg score ${(scores.reduce((a, b) => a + b) / scores.length).round()}%');
                  } else {
                    setSheetState(() => index++);
                  }
                },
                child: Container(
                  decoration: _pill(),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  alignment: Alignment.center,
                  child: const Text('Skip',
                      style: TextStyle(color: _onSurface, fontSize: 14)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () {
                  if (index + 1 >= questions.length) {
                    Navigator.of(context).pop();
                    _toast(scores.isEmpty
                        ? 'Mock session complete'
                        : 'Mock complete · avg score ${(scores.reduce((a, b) => a + b) / scores.length).round()}%');
                  } else {
                    setSheetState(() => index++);
                  }
                },
                child: Container(
                  decoration: _cta(),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  alignment: Alignment.center,
                  child: Text(
                      index + 1 >= questions.length
                          ? 'Finish'
                          : 'Next question',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ]),
        ],
      ),
    ));
  }

  void _openProfile() {
    Navigator.of(context).push(MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'profile'),
        builder: (_) => const ProfileScreen()));
  }

  void _showNotificationsSheet() {
    setState(() => _notifUnread = false);
    showNotificationsSheet(context,
        onOpenQod: () => _showQotdSheet(questionOfTheDay()));
  }
}
