import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/question_packs.dart';
import 'daily_goal.dart';
import 'practice_store.dart';

/// Username profile + update-safe data guard.
///
/// Every piece of user data lives under a stable `fynn_*_v1` key and is
/// never cleared on app update. On top of that, [DataGuard] keeps a
/// versioned backup snapshot of all protected keys: if an update (or a
/// corrupted prefs file) ever drops a key, startup restores the missing
/// keys from the snapshot. Existing keys are never overwritten.
class UserProfile {
  UserProfile._();

  static const usernameKey = 'fynn_username_v1';
  static const emailKey = 'fynn_email_v1';
  static const photoKey = 'fynn_profile_photo_v1'; // small base64 jpeg
  static const memberSinceKey = 'fynn_member_since_v1';
  static const collegeKey = 'fynn_college_v1';
  static const branchKey = 'fynn_branch_v1';
  static const yearKey = 'fynn_year_v1';
  static const linkedinKey = 'fynn_linkedin_v1';
  static const githubKey = 'fynn_github_v1';
  static const statusKey = 'fynn_profile_status_v1';
  static const tracksKey = 'fynn_target_tracks_v1';
  static const avatarKey = 'fynn_profile_avatar_v1'; // cat|fox|owl|cat2|cat5

  /// Cached profile for widgets; loaded at startup, updated on save.
  static final ValueNotifier<String?> username = ValueNotifier<String?>(null);
  static final ValueNotifier<String?> email = ValueNotifier<String?>(null);
  static final ValueNotifier<String?> photoBase64 =
      ValueNotifier<String?>(null);
  static final ValueNotifier<String?> college = ValueNotifier<String?>(null);
  static final ValueNotifier<String?> branch = ValueNotifier<String?>(null);
  static final ValueNotifier<String?> year = ValueNotifier<String?>(null);
  static final ValueNotifier<String?> linkedin = ValueNotifier<String?>(null);
  static final ValueNotifier<String?> github = ValueNotifier<String?>(null);
  static final ValueNotifier<String?> status = ValueNotifier<String?>(null);
  static final ValueNotifier<List<String>> tracks =
      ValueNotifier<List<String>>(const []);
  static final ValueNotifier<String?> avatar = ValueNotifier<String?>(null);
  static final ValueNotifier<DateTime?> memberSince =
      ValueNotifier<DateTime?>(null);

  /// Asset for a chosen profile avatar id (5 selectable options).
  static String avatarAsset(String? id) => switch (id) {
        'fox' => 'assets/profile-fox.jpg',
        'owl' => 'assets/profile-owl.jpg',
        'cat2' => 'assets/cat-level2.webp',
        'cat5' => 'assets/cat-level5.webp',
        _ => 'assets/profile-cat.jpg',
      };

  static bool get hasUsername => (username.value ?? '').isNotEmpty;

  /// 2–20 chars, letters/numbers/space/dot/underscore/hyphen.
  static String? validate(String raw) {
    final name = raw.trim();
    if (name.length < 2) return 'Please enter at least 2 characters.';
    if (name.length > 20) return 'Keep it under 20 characters.';
    if (!RegExp(r'^[A-Za-z0-9 _.\-]+$').hasMatch(name)) {
      return 'Use letters, numbers, space, dot or underscore.';
    }
    return null;
  }

  /// Email is optional; empty is fine, non-empty must look real.
  static String? validateEmail(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) {
      return 'Enter a valid email, or leave it empty.';
    }
    return null;
  }

  /// Profile links optional; accept full URL or bare handle path.
  static String? validateLink(String raw) {
    final v = raw.trim();
    if (v.isEmpty) return null;
    if (v.contains(' ')) return 'Link cannot contain spaces.';
    return null;
  }

  static Uri? linkUri(String raw, String host) {
    var v = raw.trim();
    if (v.isEmpty) return null;
    if (!v.startsWith('http')) {
      v = v.startsWith(host) ? 'https://$v' : 'https://$host/${v.replaceFirst(RegExp(r'^@'), '')}';
    }
    return Uri.tryParse(v);
  }

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(usernameKey)?.trim();
    username.value = (saved == null || saved.isEmpty) ? null : saved;
    final savedEmail = prefs.getString(emailKey)?.trim();
    email.value =
        (savedEmail == null || savedEmail.isEmpty) ? null : savedEmail;
    final photo = prefs.getString(photoKey);
    photoBase64.value = (photo == null || photo.isEmpty) ? null : photo;
    memberSince.value = DateTime.tryParse(prefs.getString(memberSinceKey) ?? '');
    for (final (key, notifier) in [
      (collegeKey, college),
      (branchKey, branch),
      (yearKey, year),
      (linkedinKey, linkedin),
      (githubKey, github),
      (statusKey, status),
      (avatarKey, avatar),
    ]) {
      final v = prefs.getString(key)?.trim();
      notifier.value = (v == null || v.isEmpty) ? null : v;
    }
    tracks.value = prefs.getStringList(tracksKey) ?? const [];
    if (hasUsername && memberSince.value == null) {
      await _ensureMemberSince(prefs);
    }
  }

  /// Member-since = profile creation. For users from before profiles,
  /// use their earliest activity day so the date stays honest.
  static Future<void> _ensureMemberSince(SharedPreferences prefs) async {
    final activity = prefs.getStringList('fynn_activity_v1') ?? const [];
    final days = activity.map(DateTime.tryParse).whereType<DateTime>().toList()
      ..sort();
    final since = days.isEmpty ? DateTime.now() : days.first;
    await prefs.setString(memberSinceKey, since.toIso8601String());
    memberSince.value = since;
  }

  static Future<void> save(String raw) async {
    final name = raw.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(usernameKey, name);
    username.value = name;
    if (memberSince.value == null) await _ensureMemberSince(prefs);
    await DataGuard.writeBackup();
  }

  static Future<void> saveEmail(String raw) async {
    final value = raw.trim();
    final prefs = await SharedPreferences.getInstance();
    if (value.isEmpty) {
      await prefs.remove(emailKey);
      email.value = null;
    } else {
      await prefs.setString(emailKey, value);
      email.value = value;
    }
    await DataGuard.writeBackup();
  }

  static Future<void> saveField(String key, ValueNotifier<String?> notifier, String raw) async {
    final value = raw.trim();
    final prefs = await SharedPreferences.getInstance();
    if (value.isEmpty) {
      await prefs.remove(key);
      notifier.value = null;
    } else {
      await prefs.setString(key, value);
      notifier.value = value;
    }
    await DataGuard.writeBackup();
  }

  static Future<void> saveTracks(List<String> values) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(tracksKey, values);
    tracks.value = List.of(values);
    await DataGuard.writeBackup();
  }

  static Future<void> savePhoto(String? base64Jpeg) async {
    final prefs = await SharedPreferences.getInstance();
    if (base64Jpeg == null || base64Jpeg.isEmpty) {
      await prefs.remove(photoKey);
      photoBase64.value = null;
    } else {
      await prefs.setString(photoKey, base64Jpeg);
      photoBase64.value = base64Jpeg;
    }
    await DataGuard.writeBackup();
  }
}

class DataGuard {
  DataGuard._();

  static const backupKey = 'fynn_backup_snapshot_v1';
  static const schemaVersion = 1;
  static const _reminderIdsKey = 'fynn_remind_ids_v1';

  // The notifications plugin accepts signed 32-bit IDs.
  static int? reminderId(Object? value) {
    final id = value is String ? int.tryParse(value, radix: 10) : null;
    return id != null && id == id.toSigned(32) ? id : null;
  }

  /// All user-data keys that must survive every update. Add new user
  /// keys here when they are created — never rename an existing key.
  static const protectedKeys = <String>[
    UserProfile.usernameKey,
    UserProfile.emailKey,
    UserProfile.photoKey,
    UserProfile.memberSinceKey,
    UserProfile.collegeKey,
    UserProfile.branchKey,
    UserProfile.yearKey,
    UserProfile.linkedinKey,
    UserProfile.githubKey,
    UserProfile.statusKey,
    UserProfile.tracksKey,
    UserProfile.avatarKey,
    'fynn_done_v1', // completed questions / progress
    'fynn_done_today_v1', // today's done count (home prep card)
    'fynn_bookmarks_v1',
    'fynn_revise_v1',
    'fynn_activity_v1', // streak days
    'fynn_revision_v1', // spaced-repetition queue
    'fynn_quiz_done_v1', // XP source
    'fynn_aptitude_best_v1',
    'fynn_mock_results_v1',
    'fynn_mocks_done_v1',
    'fynn_mock_best_v1',
    'fynn_resume_checklist_v1',
    'fynn_drive_company_v1',
    'fynn_drive_date_v1',
    'fynn_notifications_enabled_v1',
    _reminderIdsKey,
    'fynn_streak_shown_v1',
    'fynn_streak_milestones_v1', // claimed +50 XP streak milestones
    DailyGoal.prefsKey, // daily question goal
    'fynn_reminder_time_v1', // daily reminder time (HH:mm)
    'fynn_voice_hinglish_v1', // voice mock language
    QuestionPackStore.versionKey,
    QuestionPackStore.questionsKey,
  ];

  /// Dynamic keys (per-question reminder labels).
  static bool _isProtected(String key) =>
      protectedKeys.contains(key) || key.startsWith('fynn_remind_label_');

  /// Snapshot every protected key currently present. Called on startup,
  /// on resume and after username save — cheap, one JSON string.
  static Future<void> writeBackup() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = <String, Object?>{};
      for (final key in prefs.getKeys()) {
        if (!_isProtected(key)) continue;
        final value = prefs.get(key);
        if (value is String || value is int || value is double || value is bool) {
          data[key] = value;
        } else if (value is List<String>) {
          data[key] = value;
        }
      }
      if (data.isEmpty) return; // never overwrite a backup with nothing
      await prefs.setString(
        backupKey,
        jsonEncode({
          'schema': schemaVersion,
          'savedAt': DateTime.now().toIso8601String(),
          'data': data,
        }),
      );
    } catch (_) {
      // Backup is a safety net; it must never break the app.
    }
  }

  /// Restore protected keys that are missing but exist in the snapshot.
  /// Returns how many keys were restored. Never overwrites live data,
  /// so a newer value always wins over the backup.
  static Future<int> restoreMissing() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(backupKey);
      if (raw == null) return 0;
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['data'] is! Map) return 0;
      var restored = 0;
      for (final entry in (decoded['data'] as Map).entries) {
        final key = '${entry.key}';
        if (!_isProtected(key) || prefs.containsKey(key)) continue;
        final value = entry.value;
        if (value is String) {
          await prefs.setString(key, value);
        } else if (value is int) {
          await prefs.setInt(key, value);
        } else if (value is double) {
          await prefs.setDouble(key, value);
        } else if (value is bool) {
          await prefs.setBool(key, value);
        } else if (value is List) {
          await prefs.setStringList(
              key, value.map((e) => '$e').toList());
        } else {
          continue;
        }
        restored++;
      }
      return restored;
    } catch (_) {
      return 0;
    }
  }

  /// Local JSON progress file (Settings Export): every protected key.
  static Future<Uint8List> exportBytes() async => utf8.encode(await exportJson());

  static Future<String> exportJson() async {
    final prefs = await SharedPreferences.getInstance();
    final data = <String, Object?>{};
    for (final key in prefs.getKeys()) {
      if (!_isProtected(key)) continue;
      final value = prefs.get(key);
      if (value is String || value is int || value is double || value is bool) {
        data[key] = value;
      } else if (value is List<String>) {
        data[key] = value;
      }
    }
    return jsonEncode({
      'schema': schemaVersion,
      'savedAt': DateTime.now().toIso8601String(),
      'data': data,
    });
  }

  static Future<void> _importQueue = Future.value();

  /// Settings Import: write a Fynn backup JSON back. Only protected
  /// keys are accepted; returns how many keys were restored, or -1
  /// when the text is not a valid Fynn backup.
  static Future<int> importJson(String raw) {
    // Complete both the writes and the reloads before another import can
    // replace the pack that PracticeStore uses to filter progress.
    final next = _importQueue.then((_) => _restore(raw));
    _importQueue = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  static Future<int> _restore(String raw) async {
    final restored = await _importPreferences(raw);
    if (restored <= 0) return restored;

    // PracticeStore drops IDs outside the loaded pack. Match startup order
    // before the next edit can write that filtered progress back to disk.
    await UserProfile.load();
    await QuestionPackStore.instance.load();
    await PracticeStore.instance.load();
    await DailyGoal.load();
    return restored;
  }

  // Match the typed preference readers before changing any saved progress.
  static bool _validPreference(String key, Object? value) => switch (key) {
        QuestionPackStore.versionKey ||
        DailyGoal.prefsKey ||
        'fynn_quiz_done_v1' ||
        'fynn_mocks_done_v1' => value is int,
        'fynn_mock_best_v1' => value is double,
        'fynn_notifications_enabled_v1' ||
        'fynn_voice_hinglish_v1' => value is bool,
        UserProfile.tracksKey ||
        'fynn_done_v1' ||
        'fynn_bookmarks_v1' ||
        'fynn_revise_v1' ||
        'fynn_activity_v1' ||
        'fynn_aptitude_best_v1' ||
        'fynn_mock_results_v1' ||
        'fynn_resume_checklist_v1' ||
        'fynn_streak_milestones_v1' => value is List && value.every((v) => v is String),
        _reminderIdsKey => value is List && value.every((v) => reminderId(v) != null),
        _ => value is String,
      };

  static Future<int> _importPreferences(String raw) async {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['data'] is! Map) return -1;
      final data = decoded['data'] as Map;
      for (final entry in data.entries) {
        final key = entry.key as String;
        if (_isProtected(key) && !_validPreference(key, entry.value)) return -1;
      }
      final rows = data[QuestionPackStore.questionsKey];
      if (rows is String && !await QuestionPackStore.validBackupRows(rows)) {
        return -1;
      }
      final prefs = await SharedPreferences.getInstance();
      var restored = 0;
      for (final entry in data.entries) {
        final key = '${entry.key}';
        if (!_isProtected(key)) continue;
        final value = entry.value;
        if (key == _reminderIdsKey && value is List) {
          // Importing a list cannot unschedule this device's pending reminders.
          // Keep their IDs so turning notifications off can still cancel them.
          final existing = prefs.get(key);
          final ids = {
            if (existing is List)
              ...existing.whereType<String>().where((v) => reminderId(v) != null),
            ...value.map((id) => '$id'),
          };
          await prefs.setStringList(key, ids.toList());
        } else if (value is String) {
          await prefs.setString(key, value);
        } else if (value is int) {
          await prefs.setInt(key, value);
        } else if (value is double) {
          await prefs.setDouble(key, value);
        } else if (value is bool) {
          await prefs.setBool(key, value);
        } else if (value is List) {
          await prefs.setStringList(key, value.map((e) => '$e').toList());
        } else {
          continue;
        }
        restored++;
      }
      if (restored > 0) await writeBackup();
      return restored;
    } catch (_) {
      return -1;
    }
  }

  /// Startup sequence: restore anything missing, then refresh snapshot.
  static Future<void> guardOnStartup() async {
    await restoreMissing();
    await writeBackup();
  }
}
