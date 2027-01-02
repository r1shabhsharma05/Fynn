import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/question_bank.dart';
import '../features/question_packs.dart';
import 'mock_results.dart';

class PracticeStore extends ChangeNotifier {
  PracticeStore._();
  static final instance = PracticeStore._();

  static const _bookmarksKey = 'fynn_bookmarks_v1';
  static const _doneKey = 'fynn_done_v1';
  static const _reviseKey = 'fynn_revise_v1';
  static const _activityKey = 'fynn_activity_v1';
  static const _revisionKey = 'fynn_revision_v1';
  static const _doneTodayKey = 'fynn_done_today_v1';

  final Set<String> bookmarks = {};
  final Set<String> done = {};
  final Set<String> revise = {};
  // Days the app was opened, stored as 'yyyy-MM-dd' keys.
  // Drives the daily activity graph on the home screen.
  final Set<String> activityDays = {};

  // Spaced-repetition queue (Anki-style): question id -> entry.
  // Wrong/skipped in mock or quiz, or manually marked revise, lands here
  // due tomorrow. Self-rating drives the gap: Again +1d, Good +3/+7/+14d
  // then it leaves the queue, Easy jumps a stage.
  final Map<String, RevisionEntry> revisionQueue = {};
  // A failed write must not restore a card from before a progress reset/load.
  int _revisionEpoch = 0;

  // Questions marked done today ('yyyy-MM-dd:count'), for the home
  // prep card's "Today x/5". Stale dates read as 0.
  String _doneTodayRaw = '';
  int get doneToday {
    final parts = _doneTodayRaw.split(':');
    if (parts.length != 2 || parts[0] != dateKey(DateTime.now())) return 0;
    return int.tryParse(parts[1]) ?? 0;
  }

  static String dateKey(DateTime day) =>
      '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

  static DateTime? parseKey(String key) => DateTime.tryParse(key);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    // Drop stale IDs (bank edits, downgrades) so counts can never
    // exceed the bank size.
    final validIds = {
      ...placementQuestions.map((q) => q.id),
      ...QuestionPackStore.instance.questions.map((q) => q.id),
    };
    bookmarks
      ..clear()
      ..addAll((prefs.getStringList(_bookmarksKey) ?? const [])
          .where(validIds.contains));
    done
      ..clear()
      ..addAll(
          (prefs.getStringList(_doneKey) ?? const []).where(validIds.contains));
    revise
      ..clear()
      ..addAll((prefs.getStringList(_reviseKey) ?? const [])
          .where(validIds.contains));
    activityDays
      ..clear()
      // Only real yyyy-MM-dd calendar dates count; corrupt keys can
      // never inflate the streak.
      ..addAll((prefs.getStringList(_activityKey) ?? const [])
          .where((k) => parseKey(k) != null && dateKey(parseKey(k)!) == k));
    _doneTodayRaw = prefs.getString(_doneTodayKey) ?? '';
    _revisionEpoch++;
    revisionQueue.clear();
    final rawRevision = prefs.getString(_revisionKey);
    if (rawRevision != null) {
      try {
        final decoded = jsonDecode(rawRevision) as Map<String, dynamic>;
        decoded.forEach((id, value) {
          final entry = value as Map<String, dynamic>;
          revisionQueue[id] = RevisionEntry(
            dueKey: entry['due'] as String,
            stage: entry['stage'] as int,
          );
        });
      } catch (_) {
        // Corrupt queue data must never block app start.
        revisionQueue.clear();
      }
    }
    // Cloud restore reloads the store mid-session; screens listening
    // to the store must repaint with the merged streak/progress.
    notifyListeners();
  }

  Future<bool> _saveRevision() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.setString(
      _revisionKey,
      jsonEncode({
        for (final e in revisionQueue.entries)
          e.key: {'due': e.value.dueKey, 'stage': e.value.stage},
      }),
    );
  }

  /// Days until the next review after a "Good" rating at [stage].
  /// Stage 0 -> 3, stage 1 -> 7, stage 2 -> 14, stage 3 -> done (null).
  static int? revisionGapDays(int stage) =>
      stage == 0 ? 3 : stage == 1 ? 7 : stage == 2 ? 14 : null;

  /// Next (stage, gapDays) for a self-rating; gapDays null = graduate.
  /// Again always resets to stage 0 due tomorrow (+1d).
  /// Easy skips one stage: stage 0 -> stage 2 in 7d, 1 -> 3 in 14d,
  /// 2+ graduates.
  static (int, int?) nextRevision(int stage, RevisionRating rating) {
    switch (rating) {
      case RevisionRating.again:
        return (0, 1);
      case RevisionRating.good:
        final gap = revisionGapDays(stage);
        return gap == null ? (stage, null) : (stage + 1, gap);
      case RevisionRating.easy:
        if (stage <= 0) return (2, 7);
        if (stage == 1) return (3, 14);
        return (stage, null);
    }
  }

  static String _dayKey(DateTime day, int addDays) =>
      dateKey(DateTime(day.year, day.month, day.day + addDays));

  /// Add (or reset) a question in the revision queue, due tomorrow.
  Future<void> enqueueRevision(String id, {DateTime? now}) async {
    revisionQueue[id] =
        RevisionEntry(dueKey: _dayKey(now ?? DateTime.now(), 1), stage: 0);
    notifyListeners();
    await _saveRevision();
  }

  Future<void> removeRevision(String id) async {
    if (revisionQueue.remove(id) == null) return;
    notifyListeners();
    await _saveRevision();
  }

  /// Ids due today or overdue, oldest due first.
  List<String> dueRevisionIds({DateTime? now}) {
    final today = dateKey(now ?? DateTime.now());
    final due = revisionQueue.entries
        .where((e) => e.value.dueKey.compareTo(today) <= 0)
        .toList()
      ..sort((a, b) => a.value.dueKey.compareTo(b.value.dueKey));
    return due.map((e) => e.key).toList(growable: false);
  }

  int get dueRevisionCount => dueRevisionIds().length;

  /// Apply a self-rating: reschedule, or graduate out of the queue.
  Future<void> rateRevision(String id, RevisionRating rating,
      {DateTime? now}) async {
    final entry = revisionQueue[id];
    if (entry == null) return;
    final epoch = _revisionEpoch;
    final (stage, gap) = nextRevision(entry.stage, rating);
    final nextEntry = gap == null
        ? null
        : RevisionEntry(
            dueKey: _dayKey(now ?? DateTime.now(), gap),
            stage: stage,
          );
    final removedMark = nextEntry == null && revise.remove(id);
    if (nextEntry == null) {
      revisionQueue.remove(id);
    } else {
      revisionQueue[id] = nextEntry;
    }
    notifyListeners();

    try {
      if (removedMark) {
        final prefs = await SharedPreferences.getInstance();
        if (!await prefs.setStringList(_reviseKey, revise.toList())) {
          throw StateError('Could not save revision mark.');
        }
      }
      if (!await _saveRevision()) {
        throw StateError('Could not save revision rating.');
      }
    } catch (_) {
      // Retry must start from the original rating, not advance it again.
      // Do not restore a card that has since been changed or reset.
      if (epoch == _revisionEpoch && identical(revisionQueue[id], nextEntry)) {
        revisionQueue[id] = entry;
        if (removedMark) revise.add(id);
        notifyListeners();

        // SharedPreferences updates its cache before the platform write.
        // Restore the previous values, including a partially saved graduation.
        // Storage may still be unavailable; preserve the original failure.
        if (removedMark) {
          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setStringList(_reviseKey, revise.toList());
          } catch (_) {}
        }
        try {
          await _saveRevision();
        } catch (_) {}
      }
      rethrow;
    }
  }

  /// Reviewed correctly ("Good").
  Future<void> markRevisionGotIt(String id, {DateTime? now}) =>
      rateRevision(id, RevisionRating.good, now: now);

  /// Still weak ("Again"): back to stage 0, due tomorrow.
  Future<void> markRevisionStillWeak(String id, {DateTime? now}) =>
      rateRevision(id, RevisionRating.again, now: now);

  bool openedOn(DateTime day) => activityDays.contains(dateKey(day));

  /// Record today's app open. Returns true when today was added.
  Future<bool> recordAppOpen() async {
    final key = dateKey(DateTime.now());
    if (!activityDays.add(key)) return false;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_activityKey, activityDays.toList());
    return true;
  }

  DateTime? get lastOpenDate {
    DateTime? last;
    for (final key in activityDays) {
      final day = parseKey(key);
      if (day != null && (last == null || day.isAfter(last))) last = day;
    }
    return last;
  }

  int get daysSinceLastOpen {
    final last = lastOpenDate;
    if (last == null) return 0;
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day)
        .difference(DateTime(last.year, last.month, last.day))
        .inDays;
  }

  int openedCountInMonth(int year, int month) {
    var count = 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    for (final key in activityDays) {
      final day = parseKey(key);
      if (day != null &&
          day.year == year &&
          day.month == month &&
          !day.isAfter(today)) {
        count++;
      }
    }
    return count;
  }

  int openedCountBetween(DateTime from, DateTime to) {
    final start = DateTime(from.year, from.month, from.day);
    final end = DateTime(to.year, to.month, to.day);
    var count = 0;
    for (final key in activityDays) {
      final day = parseKey(key);
      if (day != null && !day.isBefore(start) && !day.isAfter(end)) count++;
    }
    return count;
  }

  /// Consecutive-day streak ending today (or yesterday, when today is not opened yet).
  int get currentStreak => streakOn(DateTime.now());

  /// Accurate streak as of [now] (local calendar days): consecutive
  /// active days ending today, or yesterday when today is not active
  /// yet. A missed day resets it; future-dated activity (clock moved)
  /// never counts. Calendar-date steps, so DST/timezone shifts and
  /// month/year boundaries cannot skip or double a day.
  int streakOn(DateTime now) {
    var streak = 0;
    // Calendar-date steps, not 24h steps, so DST can never skip a date.
    var day = DateTime(now.year, now.month, now.day);
    if (!openedOn(day)) day = DateTime(day.year, day.month, day.day - 1);
    while (openedOn(day)) {
      streak++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return streak;
  }

  static int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

  /// Longest run of consecutive opened days, ever.
  int get longestStreak {
    final days = activityDays
        .map(parseKey)
        .whereType<DateTime>()
        .map((d) => DateTime(d.year, d.month, d.day))
        .toSet()
        .toList()
      ..sort();
    var best = 0, run = 0;
    DateTime? prev;
    for (final day in days) {
      run = (prev != null &&
              DateTime.utc(day.year, day.month, day.day)
                      .difference(DateTime.utc(prev.year, prev.month, prev.day))
                      .inDays ==
                  1)
          ? run + 1
          : 1;
      if (run > best) best = run;
      prev = day;
    }
    return best;
  }

  Future<void> toggleBookmark(String id) async {
    bookmarks.contains(id) ? bookmarks.remove(id) : bookmarks.add(id);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_bookmarksKey, bookmarks.toList());
  }

  Future<void> toggleDone(String id) async {
    final adding = !done.contains(id);
    adding ? done.add(id) : done.remove(id);
    final today = doneToday + (adding ? 1 : -1);
    _doneTodayRaw =
        '${dateKey(DateTime.now())}:${today < 0 ? 0 : today}';
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_doneKey, done.toList());
    await prefs.setString(_doneTodayKey, _doneTodayRaw);
  }

  Future<void> toggleRevise(String id) async {
    final marking = !revise.contains(id);
    marking ? revise.add(id) : revise.remove(id);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_reviseKey, revise.toList());
    // Manually marked revise questions join the spaced queue; unmarking
    // takes them out again.
    if (marking) {
      await enqueueRevision(id);
    } else {
      await removeRevision(id);
    }
  }

  Future<void> resetProgress() async {
    done.clear();
    _doneTodayRaw = '';
    revise.clear();
    _revisionEpoch++;
    revisionQueue.clear();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_doneKey);
    await prefs.remove(_doneTodayKey);
    await prefs.remove(_reviseKey);
    await prefs.remove(_revisionKey);
    // XP counters reset with progress, else level survives a "reset".
    await prefs.remove('fynn_quiz_done_v1');
    await prefs.remove('fynn_streak_milestones_v1');
    await MockResults.clearAll();
  }
}

class RevisionEntry {
  const RevisionEntry({required this.dueKey, required this.stage});

  /// 'yyyy-MM-dd' day this question is next due.
  final String dueKey;

  /// 0 = newly queued, 1 = Good once, 2 = Good twice / Easy once,
  /// 3 = last stage before graduating.
  final int stage;
}

/// Anki-style self-rating after revealing a revision answer.
enum RevisionRating { again, good, easy }
