import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'data/question_bank.dart';
import 'screens/companies_screen.dart';
import 'screens/home_screen.dart';
import 'screens/question_bank_screen.dart';
import 'screens/roadmap_screen.dart';
import 'screens/streak_screens.dart';
import 'screens/tools_screen.dart';
import 'screens/username_screen.dart';
import 'features/question_packs.dart';
import 'features/app_update.dart';
import 'state/cloud_backup.dart';
import 'state/daily_goal.dart';
import 'state/notification_router.dart';
import 'state/notifications.dart';
import 'state/gamification.dart';
import 'state/practice_store.dart';
import 'state/question_of_day.dart';
import 'state/user_data.dart';
import 'widgets/glass_button.dart';

const _background = Color(0xFF050505);
const _surface = Color(0xFF111113);
const _raised = Color(0xFF19191C);
const _border = Color(0xFF303034);
const _silver = Color(0xFFD8D8DC);
const _muted = Color(0xFF99999F);
const _white = Color(0xFFF6F6F7);

class PlacementPrepApp extends StatelessWidget {
  const PlacementPrepApp({super.key, this.analyticsObserver});

  /// Firebase screen-tracking observer. Null when analytics is off
  /// (local builds, tests, or no config) — never required.
  final NavigatorObserver? analyticsObserver;

  @override
  Widget build(BuildContext context) => MaterialApp(
        navigatorKey: fynnNavigatorKey,
        title: 'Fynn',
        debugShowCheckedModeBanner: false,
        navigatorObservers: [
          if (analyticsObserver != null) analyticsObserver!,
        ],
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          scaffoldBackgroundColor: _background,
          colorScheme: const ColorScheme.dark(
              primary: _silver,
              secondary: _muted,
              surface: _surface,
              onSurface: _white),
          appBarTheme: const AppBarTheme(
              foregroundColor: _white, backgroundColor: _background),
          fontFamily: 'Roboto',
        ),
        home: const _FynnExperience(),
      );
}

class _FynnExperience extends StatefulWidget {
  const _FynnExperience();
  @override
  State<_FynnExperience> createState() => _FynnExperienceState();
}

class _FynnExperienceState extends State<_FynnExperience>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2600))
      ..forward();
    Gamification.refreshXp();
    _maybeAskUsername();
  }

  bool _precached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precached) return;
    _precached = true;
    // Decode splash logo + header avatar at display size before
    // first paint needs them (no full-res decode on the UI thread).
    precacheImage(
        const ResizeImage(AssetImage('assets/fynn-logo.webp'),
            width: 264, height: 264),
        context);
    precacheImage(
        ResizeImage(
            AssetImage(UserProfile.avatarAsset(UserProfile.avatar.value)),
            width: 72,
            height: 72),
        context);
  }

  // Username first: new users on first launch, existing users once
  // after the update that adds it. Nothing else is touched.
  Future<void> _maybeAskUsername() async {
    await Future<void>.delayed(const Duration(milliseconds: 2750));
    if (!mounted) return;
    if (!UserProfile.hasUsername) await UserProfile.load();
    if (!mounted) return;
    if (!UserProfile.hasUsername) {
      final store = PracticeStore.instance;
      await Navigator.of(context).push(MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'username'),
        fullscreenDialog: true,
        builder: (_) => UsernameScreen(
            hasProgress: store.done.isNotEmpty || store.currentStreak > 0),
      ));
    }
    _maybeShowStreak(skipDelay: true);
  }

  // Streak celebration on app open, once per day only — Continue
  // dismisses it and it stays away until tomorrow.
  Future<void> _maybeShowStreak({bool skipDelay = false}) async {
    if (!skipDelay) {
      await Future<void>.delayed(const Duration(milliseconds: 2750));
    }
    if (!mounted || PracticeStore.instance.currentStreak < 1) return;
    final prefs = await SharedPreferences.getInstance();
    final today = PracticeStore.dateKey(DateTime.now());
    if (prefs.getString('fynn_streak_shown_v1') == today) return;
    await prefs.setString('fynn_streak_shown_v1', today);
    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: 'streak'),
      fullscreenDialog: true,
      builder: (_) => const StreakCelebrationScreen(),
    ));
  }

  // Android may keep the process alive in recents overnight, so main()
  // does not rerun the next day. Record the open on every resume too,
  // otherwise today never lands in activityDays and the streak stalls.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      PracticeStore.instance.recordAppOpen();
      DataGuard.writeBackup();
      scheduleQuestionOfDayNotifications();
    }
    if (state == AppLifecycleState.paused) {
      // Optional cloud backup; no-op when signed out or offline.
      CloudBackup.backupSoon();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Stack(fit: StackFit.expand, children: [
          FadeTransition(
            opacity: CurvedAnimation(
                parent: _controller,
                curve: const Interval(.82, 1, curve: Curves.easeOut)),
            child: SlideTransition(
              position: Tween<Offset>(
                      begin: const Offset(0, .035), end: Offset.zero)
                  .animate(CurvedAnimation(
                      parent: _controller,
                      curve:
                          const Interval(.82, 1, curve: Curves.easeOutCubic))),
              child: const _MainShell(),
            ),
          ),
          IgnorePointer(
            child: FadeTransition(
              opacity: Tween<double>(begin: 1, end: 0).animate(CurvedAnimation(
                  parent: _controller,
                  curve: const Interval(.78, .98, curve: Curves.easeInOut))),
              child: _SplashScreen(controller: _controller),
            ),
          ),
        ]),
      );
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen({required this.controller});
  final AnimationController controller;

  @override
  Widget build(BuildContext context) {
    final mark = CurvedAnimation(
        parent: controller,
        curve: const Interval(.12, .61, curve: Curves.easeInOutCubic));
    final word = CurvedAnimation(
        parent: controller,
        curve: const Interval(.53, .74, curve: Curves.easeOut));
    return Container(
      color: _background,
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          FadeTransition(
              opacity: mark,
              child: ScaleTransition(
                  scale: Tween<double>(begin: .92, end: 1).animate(mark),
                  child: ClipRRect(
                      borderRadius: BorderRadius.circular(28),
                      child: Image.asset('assets/fynn-logo.webp',
                          width: 132,
                          height: 132,
                          cacheWidth: 264,
                          cacheHeight: 264,
                          fit: BoxFit.cover)))),
          const SizedBox(height: 17),
          FadeTransition(
              opacity: word,
              child: const Text('Fynn',
                  style: TextStyle(
                      color: _white,
                      fontSize: 27,
                      letterSpacing: 4,
                      fontWeight: FontWeight.w500))),
        ]),
      ),
    );
  }
}

class _MainShell extends StatefulWidget {
  const _MainShell();
  @override
  State<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<_MainShell> {
  int _tab = 0;

  // Floating iOS 26 Liquid Glass bottom tab bar from Home_Screen.zip:
  // glass pill container, selected tab on a brighter glass pill.
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF0B0E14),
        extendBody: true,
        // IndexedStack keeps every tab's State (and scroll offset)
        // alive across switches; PageStorageKeys also restore
        // scroll if a tab is ever rebuilt from scratch.
        body: IndexedStack(
          index: _tab,
          children: [
            HomeScreen(
                key: const PageStorageKey('tab-home'),
                onSettings: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        settings: const RouteSettings(name: 'settings'),
                        builder: (_) => const _SettingsPage()))),
            QuestionBankScreen(
                key: const PageStorageKey('tab-questions'),
                title: 'Questions',
                showBackButton: false,
                showSections: true,
                onSettings: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        settings: const RouteSettings(name: 'settings'),
                        builder: (_) => const _SettingsPage()))),
            RoadmapScreen(
                key: const PageStorageKey('tab-roadmap'),
                onSettings: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        settings: const RouteSettings(name: 'settings'),
                        builder: (_) => const _SettingsPage()))),
            CompaniesScreen(
                key: const PageStorageKey('tab-company'),
                onSettings: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        settings: const RouteSettings(name: 'settings'),
                        builder: (_) => const _SettingsPage()))),
            ToolsScreen(
                key: const PageStorageKey('tab-tools'),
                onSettings: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        settings: const RouteSettings(name: 'settings'),
                        builder: (_) => const _SettingsPage()))),
          ],
        ),
        bottomNavigationBar: RepaintBoundary(
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Color(0xCC0B0E14),
                  Color(0xFF0B0E14)
                ],
              ),
            ),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: SafeArea(
              top: false,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: const Alignment(-0.6, -1),
                    end: const Alignment(0.6, 1),
                    colors: [
                      Colors.white.withValues(alpha: 0.13),
                      Colors.white.withValues(alpha: 0.04),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(999),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.20)),
                  boxShadow: const [
                    BoxShadow(
                        color: Color(0x5C000000),
                        blurRadius: 36,
                        offset: Offset(0, 16)),
                  ],
                ),
                padding: const EdgeInsets.all(4),
                child: Row(children: [
                  for (final (index, icon, label) in [
                    (0, Icons.home_rounded, 'Home'),
                    (1, Icons.quiz_rounded, 'Questions'),
                    (2, Icons.route_rounded, 'Roadmap'),
                    (3, Icons.apartment_rounded, 'Company'),
                    (4, Icons.grid_view_rounded, 'Tools'),
                  ])
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => _tab = index),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          decoration: _tab == index
                              ? BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.white.withValues(alpha: 0.20),
                                      Colors.white.withValues(alpha: 0.08),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.28)),
                                )
                              : null,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(icon,
                                size: 18,
                                color: _tab == index
                                    ? Colors.white
                                    : const Color(0xFFC1C6D7)),
                            const SizedBox(height: 2),
                            // 5 tabs: long labels scale down a touch
                            // instead of wrapping to a second line.
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(label,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: _tab == index
                                          ? Colors.white
                                          : const Color(0xFFC1C6D7))),
                            ),
                          ]),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        ),
      );
}

class _MockInterviewScreen extends StatefulWidget {
  const _MockInterviewScreen();
  @override
  State<_MockInterviewScreen> createState() => _MockInterviewScreenState();
}

class _MockInterviewScreenState extends State<_MockInterviewScreen> {
  late final List<PlacementQuestion> _sessionQuestions;
  final List<int> _ratings = [];
  int _index = 0;
  bool _showAnswer = false;
  bool _hinglish = false;

  @override
  void initState() {
    super.initState();
    final pool = placementQuestions.toList()..shuffle(Random());
    _sessionQuestions = pool.take(min(5, pool.length)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final question = _sessionQuestions[_index];
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
          title: const Text('Quick mock interview'),
          backgroundColor: _background),
      body: SafeArea(
          child: ListView(
              padding: const EdgeInsets.fromLTRB(21, 12, 21, 28),
              children: [
            Row(children: [
              Expanded(
                  child: Text(
                      'QUESTION ${_index + 1} OF ${_sessionQuestions.length}',
                      style: const TextStyle(
                          color: _muted,
                          fontSize: 10,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w700))),
              Text('${(_index / _sessionQuestions.length * 100).round()}%',
                  style: const TextStyle(color: _silver, fontSize: 11))
            ]),
            const SizedBox(height: 10),
            ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                    value: (_index + 1) / _sessionQuestions.length,
                    minHeight: 4,
                    backgroundColor: _raised,
                    valueColor: const AlwaysStoppedAnimation<Color>(_silver))),
            const SizedBox(height: 29),
            AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                child: Text(question.question,
                    key: ValueKey(question.id),
                    style: const TextStyle(
                        color: _white,
                        fontSize: 23,
                        height: 1.3,
                        fontWeight: FontWeight.w600))),
            const SizedBox(height: 13),
            Text(
                '${placementSections[int.parse(question.section)].name}  ·  ${question.difficulty.toUpperCase()}',
                style: const TextStyle(
                    color: _muted, fontSize: 10, letterSpacing: .4)),
            const SizedBox(height: 27),
            if (!_showAnswer)
              OutlinedButton.icon(
                  onPressed: () => setState(() => _showAnswer = true),
                  icon: const Icon(Icons.visibility_outlined),
                  label: const Text('Reveal sample answer'),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: _white,
                      side: const BorderSide(color: _border),
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14))))
            else ...[
              Row(children: [
                const Expanded(
                    child: Text('SAMPLE ANSWER',
                        style: TextStyle(
                            color: _muted,
                            fontSize: 10,
                            letterSpacing: 1.3,
                            fontWeight: FontWeight.w700))),
                _LanguageMini(
                    label: 'EN',
                    active: !_hinglish,
                    onTap: () => setState(() => _hinglish = false)),
                const SizedBox(width: 6),
                _LanguageMini(
                    label: 'HI',
                    active: _hinglish,
                    onTap: () => setState(() => _hinglish = true))
              ]),
              const SizedBox(height: 10),
              Container(
                  key: ValueKey(_hinglish),
                  padding: const EdgeInsets.all(17),
                  decoration: BoxDecoration(
                      color: _surface,
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(color: _border)),
                  child: Text(
                      _hinglish
                          ? question.answerHinglish
                          : question.answerEnglish,
                      style: const TextStyle(
                          color: _silver, fontSize: 13, height: 1.6))),
              const SizedBox(height: 24),
              const Text('RATE YOUR ANSWER',
                  style: TextStyle(
                      color: _muted,
                      fontSize: 10,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 11),
              Row(
                  children: List.generate(
                      5,
                      (i) => Expanded(
                          child: Padding(
                              padding: EdgeInsets.only(right: i == 4 ? 0 : 8),
                              child: _RatingButton(
                                  value: i + 1, onTap: _saveRating))))),
              const SizedBox(height: 8),
              const Text('1 = needs work     ·     5 = interview ready',
                  style: TextStyle(color: _muted, fontSize: 10)),
            ],
          ])),
    );
  }

  void _saveRating(int rating) {
    _ratings.add(rating);
    if (_index + 1 == _sessionQuestions.length) {
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
          settings: const RouteSettings(name: 'mock_scorecard'),
          builder: (_) => _MockScorecardScreen(
              questions: _sessionQuestions, ratings: _ratings)));
      return;
    }
    setState(() {
      _index++;
      _showAnswer = false;
      _hinglish = false;
    });
  }
}

class _LanguageMini extends StatelessWidget {
  const _LanguageMini(
      {required this.label, required this.active, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
      onTap: onTap,
      child: Container(
          width: 34,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: active ? _raised : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: active ? _muted : _border)),
          child: Text(label,
              style: TextStyle(
                  color: active ? _white : _muted,
                  fontSize: 10,
                  fontWeight: FontWeight.w600))));
}

class _RatingButton extends StatelessWidget {
  const _RatingButton({required this.value, required this.onTap});
  final int value;
  final ValueChanged<int> onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
      height: 45,
      child: OutlinedButton(
          onPressed: () => onTap(value),
          style: OutlinedButton.styleFrom(
              foregroundColor: _silver,
              side: const BorderSide(color: _border),
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12))),
          child: Text('$value',
              style:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))));
}

class _MockScorecardScreen extends StatelessWidget {
  const _MockScorecardScreen({required this.questions, required this.ratings});
  final List<PlacementQuestion> questions;
  final List<int> ratings;
  @override
  Widget build(BuildContext context) {
    final total = ratings.fold<int>(0, (sum, value) => sum + value);
    final average = ratings.isEmpty ? 0.0 : total / ratings.length;
    return Scaffold(
        backgroundColor: _background,
        appBar: AppBar(title: const Text('Mock scorecard')),
        body: ListView(padding: const EdgeInsets.all(21), children: [
          Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [_raised, _surface]),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _border)),
              child: Column(children: [
                const Icon(Icons.auto_graph_rounded, color: _silver, size: 26),
                const SizedBox(height: 12),
                Text(average.toStringAsFixed(1),
                    style: const TextStyle(
                        color: _white,
                        fontSize: 42,
                        fontWeight: FontWeight.w600)),
                const Text('AVERAGE SELF-RATING / 5',
                    style: TextStyle(
                        color: _muted, fontSize: 9, letterSpacing: 1.5))
              ])),
          const SizedBox(height: 24),
          const Text('SESSION REVIEW',
              style: TextStyle(
                  color: _muted,
                  fontSize: 10,
                  letterSpacing: 1.5,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          ...List.generate(
              questions.length,
              (i) => Container(
                  margin: const EdgeInsets.only(bottom: 9),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: _surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _border)),
                  child: Row(children: [
                    Expanded(
                        child: Text(questions[i].question,
                            style: const TextStyle(
                                color: _white, fontSize: 12.5, height: 1.35))),
                    const SizedBox(width: 10),
                    Text('${ratings[i]}/5',
                        style: const TextStyle(
                            color: _silver,
                            fontSize: 13,
                            fontWeight: FontWeight.w700))
                  ]))),
          const SizedBox(height: 12),
          SizedBox(
              height: 49,
              child: GlassButton(
                  onPressed: () =>
                      Navigator.of(context).popUntil((route) => route.isFirst),
                  style: FilledButton.styleFrom(
                      backgroundColor: _silver,
                      foregroundColor: _background,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14))),
                  child: const Text('Back to home'))),
        ]));
  }
}

/// Settings, exact design from setting_screen.zip — every metric,
/// colour and row copied from the zip HTML: ambient canvas, capsule
/// header, APP PREFERENCES / PROGRESS / ABOUT, icon circles, daily
/// reminder time, backup export/import, tap-again reset, grouped
/// About card, mono footer. Nothing added that the zip does not
/// have; every row is real.
class _SettingsPage extends StatefulWidget {
  const _SettingsPage();

  @override
  State<_SettingsPage> createState() => _SettingsScreen();
}

class _SettingsScreen extends State<_SettingsPage> {
  int _imports = 0;

  // These cards read saved preferences in initState. Recreate just the
  // cards after import, preserving the backup status and scroll position.
  Widget _preference(Widget card) => KeyedSubtree(
        key: ValueKey((card.runtimeType, _imports)),
        child: card,
      );

  static const _bg = Color(0xFF111318);
  static const _onSurface = Color(0xFFE2E2E9);
  static const _variant = Color(0xFFC1C6D7);
  static const _outline = Color(0xFF8B90A0);
  static const _primary = Color(0xFFADC6FF);
  static const _secondary = Color(0xFF47E266);
  static const _error = Color(0xFFFFB4AB);
  static const _accent = Color(0xFF007AFF);

  /// .liquid-glass-card
  static BoxDecoration _glass([double radius = 24]) => BoxDecoration(
        gradient: LinearGradient(
          begin: const Alignment(-0.6, -1),
          end: const Alignment(0.6, 1),
          colors: [
            Colors.white.withValues(alpha: 0.07),
            Colors.white.withValues(alpha: 0.02),
          ],
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: _primary.withValues(alpha: 0.18)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.32),
              blurRadius: 36,
              offset: const Offset(0, 16)),
        ],
      );

  /// .liquid-glass-subtle
  static BoxDecoration _subtle([double radius = 999]) => BoxDecoration(
        gradient: LinearGradient(
          begin: const Alignment(-0.6, -1),
          end: const Alignment(0.6, 1),
          colors: [
            Colors.white.withValues(alpha: 0.09),
            Colors.white.withValues(alpha: 0.03),
          ],
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.24),
              blurRadius: 16,
              offset: const Offset(0, 6)),
        ],
      );

  /// .liquid-glass-chip-active
  static BoxDecoration _chipActive() => BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xEB0058BC), Color(0xFA004493)],
        ),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _primary.withValues(alpha: 0.50)),
        boxShadow: [
          BoxShadow(
              color: const Color(0xFF004493).withValues(alpha: 0.38),
              blurRadius: 18,
              offset: const Offset(0, 6)),
        ],
      );

  static Widget _section(String label) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(label,
            style: const TextStyle(
                color: _variant,
                fontSize: 12,
                height: 16 / 12,
                letterSpacing: 0.6,
                fontWeight: FontWeight.w500)),
      );

  /// 36px glass icon circle, 15px icon (zip w-9 h-9 / text-title-md).
  static Widget _iconCircle(IconData icon, [Color color = _primary]) =>
      Container(
        width: 36,
        height: 36,
        decoration: _subtle(),
        child: Icon(icon, color: color, size: 15),
      );

  static const _rowText = TextStyle(color: _onSurface, fontSize: 14, height: 20 / 14);

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _bg,
        body: Stack(children: [
          // .ambient-canvas
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -1.1),
                  radius: 1.1,
                  colors: [Color(0x24007AFF), Colors.transparent],
                  stops: [0, 0.6],
                ),
              ),
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(-0.6, 0.9),
                  radius: 0.9,
                  colors: [Color(0x1447E266), Colors.transparent],
                  stops: [0, 0.5],
                ),
              ),
            ),
          ),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Floating capsule header.
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: const Alignment(-0.6, -1),
                      end: const Alignment(0.6, 1),
                      colors: [
                        Colors.white.withValues(alpha: 0.10),
                        Colors.white.withValues(alpha: 0.03),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(999),
                    border:
                        Border.all(color: _primary.withValues(alpha: 0.20)),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: 0.30),
                          blurRadius: 28,
                          offset: const Offset(0, 12)),
                    ],
                  ),
                  child: Row(children: [
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: _subtle(),
                        child: const Icon(Icons.arrow_back,
                            color: _onSurface, size: 15),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text('Settings',
                          style: TextStyle(
                              color: _onSurface,
                              fontSize: 15,
                              height: 20 / 15,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.1)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF33353A).withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                            color: const Color(0xFF414755)
                                .withValues(alpha: 0.4)),
                      ),
                      // Keep in sync with pubspec version.
                      child: const Text('v1.7.0',
                          style: TextStyle(
                              color: _variant,
                              fontSize: 12,
                              height: 16 / 12,
                              letterSpacing: 0.6,
                              fontWeight: FontWeight.w500)),
                    ),
                  ]),
                ),
                const SizedBox(height: 16),
                _section('APP PREFERENCES'),
                const SizedBox(height: 8),
                // Offline status row.
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  decoration: _glass(),
                  child: Row(children: [
                    _iconCircle(Icons.cloud_off_outlined, _secondary),
                    const SizedBox(width: 12),
                    const Expanded(
                        child: Text('Questions available offline',
                            style: _rowText)),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: _secondary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                            color: _secondary.withValues(alpha: 0.35)),
                      ),
                      child: const Text('READY',
                          style: TextStyle(
                              color: _secondary,
                              fontSize: 12,
                              height: 16 / 12,
                              fontWeight: FontWeight.w500)),
                    ),
                  ]),
                ),
                const SizedBox(height: 8),
                _preference(const _NotificationSettings()),
                const SizedBox(height: 8),
                _preference(const _DailyGoalSettings()),
                const SizedBox(height: 8),
                _preference(const _VoiceLanguageSettings()),
                const SizedBox(height: 8),
                _preference(const _PackUpdateSettings()),
                const SizedBox(height: 16),
                _section('PROGRESS'),
                const SizedBox(height: 8),
                _BackupSettings(onRestored: () => setState(() => _imports++)),
                const SizedBox(height: 8),
                const _ResetSettings(),
                const SizedBox(height: 16),
                _section('ABOUT'),
                const SizedBox(height: 8),
                // Grouped card, divided rows.
                Container(
                  decoration: _glass(),
                  child: Column(children: [
                    _aboutRow(Icons.share_outlined, 'Share Fynn', () {
                      Share.share(
                          'Preparing for placement interviews? Try Fynn — 892 interview questions with simple English + Hinglish answers, works offline. Download: https://fynn.r1shabh.me');
                    }),
                    _divider(),
                    _aboutRow(Icons.flag_outlined, 'Report a question', () {
                      Share.share(
                          'Report a question in Fynn: (write the question and what is wrong)');
                    }),
                    _divider(),
                    _aboutRow(Icons.lock_outline_rounded, 'Privacy Policy',
                        () {
                      launchUrl(Uri.parse('https://fynn.r1shabh.me/privacy'),
                          mode: LaunchMode.externalApplication);
                    }),
                  ]),
                ),
                // Version footer.
                const Padding(
                  padding: EdgeInsets.fromLTRB(4, 20, 4, 20),
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Fynn v1.7.0',
                            style: TextStyle(
                                color: _variant,
                                fontSize: 12,
                                height: 16 / 12,
                                fontWeight: FontWeight.w500)),
                        Text('fynn.r1shabh.me',
                            style: TextStyle(
                                color: _outline,
                                fontSize: 12,
                                height: 16 / 12,
                                fontWeight: FontWeight.w500)),
                      ]),
                ),
              ],
            ),
          ),
        ]),
      );

  static Widget _divider() => Container(
      height: 1, color: const Color(0xFF414755).withValues(alpha: 0.3));

  static Widget _aboutRow(IconData icon, String label, VoidCallback onTap) =>
      InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Row(children: [
            Icon(icon, color: _primary, size: 15),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: _rowText)),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right_rounded,
                color: _variant, size: 15),
          ]),
        ),
      );
}

/// Notifications switch + daily reminder time, one zip card.
/// Reminder row hides when notifications are off (zip behaviour).
class _NotificationSettings extends StatefulWidget {
  const _NotificationSettings();
  @override
  State<_NotificationSettings> createState() => _NotificationSettingsState();
}

class _NotificationSettingsState extends State<_NotificationSettings> {
  bool _enabled = true;
  int _hour = 20;
  int _minute = 0;

  @override
  void initState() {
    super.initState();
    notificationsEnabled().then((v) {
      if (mounted) setState(() => _enabled = v);
    });
    reminderTime().then(((int, int) t) {
      if (mounted) {
        setState(() {
          _hour = t.$1;
          _minute = t.$2;
        });
      }
    });
  }

  String get _timeLabel =>
      '${_hour.toString().padLeft(2, '0')}:${_minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: _SettingsScreen._glass(),
        child: Column(children: [
          Row(children: [
            _SettingsScreen._iconCircle(Icons.notifications_outlined),
            const SizedBox(width: 12),
            const Expanded(
                child: Text('Notifications', style: _SettingsScreen._rowText)),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () async {
                final v = !_enabled;
                setState(() => _enabled = v);
                await setNotificationsEnabled(v);
                if (v) {
                  await requestNotificationPermission();
                  await scheduleQuestionOfDayNotifications();
                  await scheduleEngagementNotifications();
                }
              },
              child: Container(
                width: 48,
                height: 28,
                padding: const EdgeInsets.all(4),
                alignment:
                    _enabled ? Alignment.centerRight : Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: _enabled
                      ? _SettingsScreen._accent
                      : const Color(0xFF33353A),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                      color: _enabled
                          ? _SettingsScreen._primary.withValues(alpha: 0.4)
                          : const Color(0xFF414755)),
                ),
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(color: Colors.black26, blurRadius: 2)
                    ],
                  ),
                ),
              ),
            ),
          ]),
          if (_enabled) ...[
            const SizedBox(height: 12),
            Container(
                height: 1,
                color: const Color(0xFF414755).withValues(alpha: 0.3)),
            const SizedBox(height: 8),
            Row(children: [
              const Icon(Icons.schedule_outlined,
                  color: _SettingsScreen._variant, size: 14),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Daily reminder',
                    style: TextStyle(
                        color: _SettingsScreen._variant,
                        fontSize: 12,
                        height: 16 / 12)),
              ),
              GestureDetector(
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(hour: _hour, minute: _minute),
                  );
                  if (!mounted || picked == null) return;
                  setState(() {
                    _hour = picked.hour;
                    _minute = picked.minute;
                  });
                  await setReminderTime(picked.hour, picked.minute);
                  await scheduleEngagementNotifications();
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: _SettingsScreen._subtle(),
                  child: Text(_timeLabel,
                      style: const TextStyle(
                          color: _SettingsScreen._onSurface,
                          fontSize: 12,
                          height: 16 / 12,
                          fontWeight: FontWeight.w500)),
                ),
              ),
            ]),
          ],
        ]),
      );
}

/// Daily question goal chips (zip 5/10/15), persisted to the same
/// key My Journey uses.
class _DailyGoalSettings extends StatefulWidget {
  const _DailyGoalSettings();
  @override
  State<_DailyGoalSettings> createState() => _DailyGoalSettingsState();
}

class _DailyGoalSettingsState extends State<_DailyGoalSettings> {
  int _goal = DailyGoal.defaultGoal;
  @override
  void initState() {
    super.initState();
    DailyGoal.load().then((v) {
      if (mounted) {
        setState(() => _goal = v);
      }
    });
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: _SettingsScreen._glass(),
        child: Row(children: [
          _SettingsScreen._iconCircle(Icons.track_changes_outlined),
          const SizedBox(width: 12),
          const Expanded(
              child: Text('Daily goal', style: _SettingsScreen._rowText)),
          const SizedBox(width: 8),
          for (final value in DailyGoal.options) ...[
            if (value != DailyGoal.options.first) const SizedBox(width: 4),
            GestureDetector(
              onTap: () async {
                setState(() => _goal = value);
                await DailyGoal.save(value);
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: _goal == value
                    ? _SettingsScreen._chipActive()
                    : _SettingsScreen._subtle(),
                child: Text('$value',
                    style: TextStyle(
                        color: _goal == value
                            ? Colors.white
                            : _SettingsScreen._variant,
                        fontSize: 12,
                        height: 16 / 12,
                        fontWeight: FontWeight.w500)),
              ),
            ),
          ],
        ]),
      );
}

/// Voice mock answer language (zip Hinglish/English chips),
/// persisted; voice mock reads it on open.
class _VoiceLanguageSettings extends StatefulWidget {
  const _VoiceLanguageSettings();
  @override
  State<_VoiceLanguageSettings> createState() => _VoiceLanguageSettingsState();
}

class _VoiceLanguageSettingsState extends State<_VoiceLanguageSettings> {
  bool _hinglish = false;
  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) {
        setState(
            () => _hinglish = p.getBool('fynn_voice_hinglish_v1') ?? false);
      }
    });
  }

  Widget _chip(String label, bool selected) => GestureDetector(
        onTap: () async {
          setState(() => _hinglish = label == 'Hinglish');
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('fynn_voice_hinglish_v1', _hinglish);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: selected
              ? _SettingsScreen._chipActive()
              : _SettingsScreen._subtle(),
          child: Text(label,
              style: TextStyle(
                  color:
                      selected ? Colors.white : _SettingsScreen._variant,
                  fontSize: 12,
                  height: 16 / 12,
                  fontWeight: FontWeight.w500)),
        ),
      );

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: _SettingsScreen._glass(),
        child: Row(children: [
          _SettingsScreen._iconCircle(Icons.mic_none_rounded),
          const SizedBox(width: 12),
          const Expanded(
              child: Text('Voice mock', style: _SettingsScreen._rowText)),
          const SizedBox(width: 8),
          _chip('Hinglish', _hinglish),
          const SizedBox(width: 4),
          _chip('English', !_hinglish),
        ]),
      );
}

/// Updates card (zip). Internet is used only when tapped; the
/// status line updates in place, like the zip script.
class _PackUpdateSettings extends StatefulWidget {
  const _PackUpdateSettings();
  @override
  State<_PackUpdateSettings> createState() => _PackUpdateSettingsState();
}

class _PackUpdateSettingsState extends State<_PackUpdateSettings> {
  bool _checking = false;
  AppUpdateInfo? _update;
  String? _status;

  String get _desc =>
      _status ??
      'Pack v${QuestionPackStore.instance.version} installed. Tap below to get new questions. Internet is used only when you tap.';

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: _SettingsScreen._glass(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _SettingsScreen._iconCircle(Icons.system_update_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Updates',
                        style: TextStyle(
                            color: _SettingsScreen._onSurface,
                            fontSize: 15,
                            height: 20 / 15,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.1)),
                    const SizedBox(height: 4),
                    Text(_desc,
                        style: const TextStyle(
                            color: _SettingsScreen._variant,
                            fontSize: 12,
                            height: 16 / 12)),
                  ]),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            GestureDetector(
              onTap: _checking
                  ? null
                  : () async {
                      setState(() {
                        _checking = true;
                        _status = null;
                      });
                      final update = await checkAppUpdate();
                      final outcome =
                          await QuestionPackStore.instance.checkForUpdates();
                      if (!mounted) return;
                      setState(() {
                        _checking = false;
                        _update = (update != null && update.updateAvailable)
                            ? update
                            : null;
                        _status = update == null
                            ? 'Could not check for updates. ${outcome.message}'
                            : update.updateAvailable
                                ? 'Version ${update.latestVersion} is available. ${outcome.message}'
                                : 'You are on the latest version. ${outcome.message}';
                      });
                    },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: _SettingsScreen._subtle(),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.refresh_rounded,
                      color: _SettingsScreen._primary, size: 14),
                  const SizedBox(width: 8),
                  Text(_checking ? 'Checking…' : 'Check for update',
                      style: const TextStyle(
                          color: _SettingsScreen._onSurface,
                          fontSize: 12,
                          height: 16 / 12,
                          fontWeight: FontWeight.w500)),
                ]),
              ),
            ),
            if (_update != null) ...[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => launchUrl(Uri.parse(_update!.downloadUrl),
                    mode: LaunchMode.externalApplication),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: _SettingsScreen._chipActive(),
                  child: Text('Update to v${_update!.latestVersion}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          height: 16 / 12,
                          fontWeight: FontWeight.w500)),
                ),
              ),
            ],
          ]),
        ]),
      );
}

/// Backup & restore (zip): local JSON progress file. Export shares
/// the file, Import reads a pasted backup back in.
class _BackupSettings extends StatefulWidget {
  const _BackupSettings({required this.onRestored});
  final VoidCallback onRestored;

  @override
  State<_BackupSettings> createState() => _BackupSettingsState();
}

class _BackupSettingsState extends State<_BackupSettings> {
  String _status = 'Local JSON progress file';

  Widget _button(String label, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: _SettingsScreen._subtle(),
          child: Text(label,
              style: const TextStyle(
                  color: _SettingsScreen._onSurface,
                  fontSize: 12,
                  height: 16 / 12,
                  fontWeight: FontWeight.w500)),
        ),
      );

  Future<void> _export() async {
    final json = await DataGuard.exportJson();
    if (!mounted) return;
    setState(() => _status = 'Backup JSON ready');
    await Share.shareXFiles(
      [XFile.fromData(Uint8List.fromList(json.codeUnits), name: 'fynn-backup.json', mimeType: 'application/json')],
      text: 'Fynn progress backup',
    );
  }

  Future<void> _import() async {
    setState(() => _status = 'Select a Fynn backup JSON');
    final controller = TextEditingController();
    final raw = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _surface,
        title: const Text('Import backup'),
        content: TextField(
          controller: controller,
          maxLines: 6,
          decoration: const InputDecoration(
              hintText: 'Paste your Fynn backup JSON here'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('Import')),
        ],
      ),
    );
    if (raw == null || raw.trim().isEmpty || !mounted) return;
    final restored = await DataGuard.importJson(raw.trim());
    if (restored > 0) {
      if (await notificationsEnabled()) {
        await scheduleQuestionOfDayNotifications();
        // Reads the restored drive target and reminder time.
        await scheduleEngagementNotifications();
      } else {
        await setNotificationsEnabled(false);
      }
    }
    if (!mounted) return;
    if (restored > 0) widget.onRestored();
    setState(() => _status = restored > 0
        ? 'Backup restored'
        : 'That is not a valid Fynn backup');
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: _SettingsScreen._glass(),
        child: Row(children: [
          _SettingsScreen._iconCircle(Icons.save_alt_outlined),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Backup & restore',
                      style: _SettingsScreen._rowText),
                  Text(_status,
                      style: const TextStyle(
                          color: _SettingsScreen._variant,
                          fontSize: 12,
                          height: 16 / 12)),
                ]),
          ),
          const SizedBox(width: 8),
          _button('Export', _export),
          const SizedBox(width: 6),
          _button('Import', _import),
        ]),
      );
}

/// Reset (zip): centred red row, tap again to confirm.
class _ResetSettings extends StatefulWidget {
  const _ResetSettings();
  @override
  State<_ResetSettings> createState() => _ResetSettingsState();
}

class _ResetSettingsState extends State<_ResetSettings> {
  bool _confirmPending = false;
  bool _cleared = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () async {
          if (!_confirmPending) {
            setState(() {
              _confirmPending = true;
              _cleared = false;
            });
          } else {
            await PracticeStore.instance.resetProgress();
            if (!mounted) return;
            setState(() {
              _confirmPending = false;
              _cleared = true;
            });
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: _SettingsScreen._glass(),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.restart_alt_rounded,
                color: _SettingsScreen._error, size: 15),
            const SizedBox(width: 8),
            Text(
                _cleared
                    ? 'Marks cleared'
                    : _confirmPending
                        ? 'Tap again to confirm reset'
                        : 'Reset completed and revise marks',
                style: const TextStyle(
                    color: _SettingsScreen._error,
                    fontSize: 12,
                    height: 16 / 12,
                    fontWeight: FontWeight.w500)),
          ]),
        ),
      );
}
