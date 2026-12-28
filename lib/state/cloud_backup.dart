import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'gamification.dart';
import 'practice_store.dart';
import 'user_data.dart';

/// Optional Firebase cloud backup.
///
/// Login is NEVER required: skipping keeps the app fully offline with
/// local data, exactly as before. Signing in with Google adds:
///  * a unique username (claimed in Firestore, first come first served)
///  * backup of profile / photo / streak / XP / progress / bookmarks
///  * restore + merge on a new install or new phone
///
/// Everything degrades gracefully: when Firebase config is absent
/// (no google-services.json / no --dart-define values yet) or the
/// network is down, every call returns a calm failure and the app
/// keeps working offline. Nothing here ever throws into the UI.
///
/// Firestore layout:
///  users/{uid}        -> {username, schema, updatedAt, data:{prefs}}
///  usernames/{lower}  -> {uid, createdAt}   (unique claim)
class CloudBackup {
  CloudBackup._();

  static const schemaVersion = 1;

  /// UID that owns the local user data on this phone. Set on first
  /// sign-in; never backed up. If a different account signs in, the
  /// previous account's local data is cleared before any merge or
  /// upload, so one user's profile/progress can never land in
  /// another user's cloud backup.
  static const ownerUidKey = 'fynn_cloud_owner_uid_v1';

  /// True when local data belongs to a different account than [uid].
  /// No owner yet (offline-only use) is not foreign: the first
  /// sign-in adopts the existing local data, as before.
  static bool isForeignData(String? ownerUid, String uid) =>
      ownerUid != null && ownerUid.isNotEmpty && ownerUid != uid;

  /// Web client ID (OAuth) from Firebase console -> Authentication ->
  /// Google -> Web SDK configuration. Passed at build time; empty
  /// until Rishabh registers the Android app. See docs/FIREBASE_SETUP.md.
  static const _serverClientId =
      String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

  /// True only when Firebase actually initialized (config present).
  static bool get isAvailable => Firebase.apps.isNotEmpty;

  static User? get currentUser =>
      isAvailable ? FirebaseAuth.instance.currentUser : null;

  static bool get isSignedIn => currentUser != null;

  /// UI-facing status: signed-in email or null. Leaf-level updates.
  static final ValueNotifier<String?> accountEmail =
      ValueNotifier<String?>(null);
  static final ValueNotifier<DateTime?> lastBackupAt =
      ValueNotifier<DateTime?>(null);

  static bool _googleReady = false;

  /// Call once after Firebase init (main). Safe when unavailable.
  static void refreshStatus() {
    accountEmail.value = currentUser?.email;
  }

  /// Username claim key: case-insensitive, spaces become underscore
  /// so "Rishabh HX" and "rishabh_hx" cannot both exist.
  static String normalizeUsername(String raw) =>
      raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');

  // ------------------------------------------------------------------
  // Pure merge logic (unit-tested, no Firebase needed)
  // ------------------------------------------------------------------

  /// Merge cloud prefs into local prefs without ever losing data:
  ///  * string lists (done, bookmarks, activity/streak days...) union
  ///  * ints (XP sources, best scores...) keep the larger value
  ///  * strings/bools/doubles: local wins when present (update-safe),
  ///    cloud fills the gaps (new install restore)
  /// Returns the merged map to write back.
  static Map<String, Object?> mergePrefs(
    Map<String, Object?> local,
    Map<String, Object?> cloud,
  ) {
    final merged = Map<String, Object?>.of(local);
    for (final entry in cloud.entries) {
      final key = entry.key;
      final cloudValue = entry.value;
      final localValue = merged[key];
      if (cloudValue is List) {
        final union = <String>{
          if (localValue is List) ...localValue.map((e) => '$e'),
          ...cloudValue.map((e) => '$e'),
        };
        merged[key] = union.toList();
      } else if (cloudValue is int && localValue is int) {
        merged[key] = cloudValue > localValue ? cloudValue : localValue;
      } else if (localValue == null ||
          (localValue is String && localValue.isEmpty)) {
        merged[key] = cloudValue;
      }
      // Otherwise local value wins — an update/newer edit is never
      // overwritten by an older cloud snapshot.
    }
    return merged;
  }

  /// Keys worth backing up: every DataGuard-protected key plus the
  /// per-question reminder labels. Pack questions are re-downloadable
  /// and can be large, so they stay out of the 1 MB Firestore doc.
  static bool isBackupKey(String key) =>
      (DataGuard.protectedKeys.contains(key) &&
          key != 'fynn_pack_questions_v1') ||
      key.startsWith('fynn_remind_label_');

  /// Firestore documents cap at 1 MiB. The profile photo is a small
  /// base64 jpeg; include it only while the whole payload stays
  /// comfortably under the cap, otherwise back up everything else.
  static const maxPayloadBytes = 900 * 1024;

  static Map<String, Object?> buildPayload(Map<String, Object?> prefs) {
    final data = <String, Object?>{
      for (final e in prefs.entries)
        if (isBackupKey(e.key)) e.key: e.value,
    };
    var size = 0;
    for (final v in data.values) {
      size += v is String ? v.length : 64;
    }
    if (size > maxPayloadBytes) {
      data.remove(UserProfile.photoKey);
    }
    return data;
  }

  // ------------------------------------------------------------------
  // Auth
  // ------------------------------------------------------------------

  /// Google sign-in -> Firebase Auth. Returns null on success or a
  /// user-readable error. Cancel is not an error message.
  static Future<String?> signInWithGoogle() async {
    if (!isAvailable) {
      return 'Cloud backup is not set up yet. You can keep using Fynn offline.';
    }
    try {
      if (!_googleReady) {
        await GoogleSignIn.instance.initialize(
          serverClientId: _serverClientId.isEmpty ? null : _serverClientId,
        );
        _googleReady = true;
      }
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        return 'Google sign-in did not return a token. Try again.';
      }
      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final result =
          await FirebaseAuth.instance.signInWithCredential(credential);
      refreshStatus();
      // Account isolation first: if this phone's local data belongs
      // to a previous account, clear it before claiming a username,
      // merging cloud data or uploading anything under the new UID.
      final uid = result.user?.uid;
      if (uid != null) await isolateLocalDataForAccount(uid);
      // First sign-in: claim the existing local username (if free),
      // then merge cloud <-> local so nothing is lost either way.
      final localName = UserProfile.username.value;
      if (localName != null && localName.isNotEmpty) {
        await claimUsername(localName);
      }
      await restoreAndMerge();
      await backupNow();
      return null;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      return 'Google sign-in failed. Check your connection and try again.';
    } catch (_) {
      return 'Sign-in failed. Check your connection and try again.';
    }
  }

  /// Make local data safe for [uid] before any merge/upload.
  /// Same account or first sign-in: data stays, owner tag is set.
  /// Different account: every user-data key and the DataGuard
  /// snapshot (which would resurrect it) are cleared, in-memory
  /// stores reload empty, and the new account starts clean — its
  /// own cloud backup then restores on top. Returns true when
  /// previous-account data was cleared.
  static Future<bool> isolateLocalDataForAccount(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final owner = prefs.getString(ownerUidKey);
    if (!isForeignData(owner, uid)) {
      await prefs.setString(ownerUidKey, uid);
      return false;
    }
    for (final key in prefs.getKeys().toList()) {
      if (isBackupKey(key) || key == DataGuard.backupKey) {
        await prefs.remove(key);
      }
    }
    await prefs.setString(ownerUidKey, uid);
    await UserProfile.load();
    await PracticeStore.instance.load();
    await Gamification.refreshXp();
    return true;
  }

  static Future<void> signOut() async {
    _debounce?.cancel();
    // Local data and its owner tag stay: the same account signing
    // back in keeps everything, a different account triggers the
    // isolation clear in signInWithGoogle before any upload.
    try {
      if (_googleReady) await GoogleSignIn.instance.signOut();
    } catch (_) {}
    try {
      if (isAvailable) await FirebaseAuth.instance.signOut();
    } catch (_) {}
    refreshStatus();
  }

  // ------------------------------------------------------------------
  // Unique username
  // ------------------------------------------------------------------

  /// True = free (or already yours), false = taken by someone else,
  /// null = cannot check (offline / not signed in / not set up).
  static Future<bool?> isUsernameAvailable(String raw) async {
    final user = currentUser;
    if (user == null) return null;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('usernames')
          .doc(normalizeUsername(raw))
          .get();
      if (!doc.exists) return true;
      return doc.data()?['uid'] == user.uid;
    } catch (_) {
      return null;
    }
  }

  /// Claim [raw] for the signed-in user in a transaction, so two
  /// users can never grab the same name at the same moment.
  /// Returns true when the name is yours, false when taken,
  /// null when it could not be checked (offline / signed out).
  static Future<bool?> claimUsername(String raw) async {
    final user = currentUser;
    if (user == null) return null;
    final key = normalizeUsername(raw);
    if (key.length < 2) return false;
    try {
      final db = FirebaseFirestore.instance;
      final ref = db.collection('usernames').doc(key);
      return await db.runTransaction<bool>((tx) async {
        final snap = await tx.get(ref);
        if (snap.exists) return snap.data()?['uid'] == user.uid;
        tx.set(ref, {
          'uid': user.uid,
          'createdAt': FieldValue.serverTimestamp(),
        });
        return true;
      });
    } catch (_) {
      return null;
    }
  }

  // ------------------------------------------------------------------
  // Backup / restore
  // ------------------------------------------------------------------

  static Future<Map<String, Object?>> _readLocalPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final data = <String, Object?>{};
    for (final key in prefs.getKeys()) {
      final value = prefs.get(key);
      if (value is String || value is int || value is double || value is bool) {
        data[key] = value;
      } else if (value is List<String>) {
        data[key] = value;
      }
    }
    return data;
  }

  /// Upload the current local data. Quiet no-op when signed out,
  /// offline or not set up. Returns true when the backup landed.
  static Future<bool> backupNow() async {
    final user = currentUser;
    if (user == null) return false;
    // Never upload another account's local data under this UID,
    // even if a debounced backup fires after an account switch.
    final prefs = await SharedPreferences.getInstance();
    if (isForeignData(prefs.getString(ownerUidKey), user.uid)) return false;
    await prefs.setString(ownerUidKey, user.uid);
    try {
      final payload = buildPayload(await _readLocalPrefs());
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'username': UserProfile.username.value,
        'email': user.email,
        'schema': schemaVersion,
        'updatedAt': FieldValue.serverTimestamp(),
        'data': payload,
      }, SetOptions(merge: true));
      lastBackupAt.value = DateTime.now();
      return true;
    } catch (_) {
      return false; // offline: Firestore retries on its own when back
    }
  }

  /// Download the cloud backup and merge it into local data
  /// (union/max/local-wins — see [mergePrefs]), then reload the
  /// in-memory stores so streak/XP/progress update everywhere.
  /// Returns true when a cloud backup was found and merged.
  static Future<bool> restoreAndMerge() async {
    final user = currentUser;
    if (user == null) return false;
    // Merging into another account's local data would mix the two
    // users; sign-in isolation must run first.
    final ownerPrefs = await SharedPreferences.getInstance();
    if (isForeignData(ownerPrefs.getString(ownerUidKey), user.uid)) {
      return false;
    }
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final cloudData = doc.data()?['data'];
      if (cloudData is! Map) return false;
      final cloud = <String, Object?>{
        for (final e in cloudData.entries)
          if (isBackupKey('${e.key}')) '${e.key}': e.value,
      };
      final merged = mergePrefs(await _readLocalPrefs(), cloud);
      final prefs = await SharedPreferences.getInstance();
      for (final entry in merged.entries) {
        if (!isBackupKey(entry.key)) continue;
        final value = entry.value;
        if (value is String) {
          await prefs.setString(entry.key, value);
        } else if (value is int) {
          await prefs.setInt(entry.key, value);
        } else if (value is double) {
          await prefs.setDouble(entry.key, value);
        } else if (value is bool) {
          await prefs.setBool(entry.key, value);
        } else if (value is List) {
          await prefs.setStringList(
              entry.key, value.map((e) => '$e').toList());
        }
      }
      await DataGuard.writeBackup();
      await UserProfile.load();
      await PracticeStore.instance.load();
      await Gamification.refreshXp();
      return true;
    } catch (_) {
      return false;
    }
  }

  static Timer? _debounce;

  /// Fire-and-forget backup, debounced. Call on app pause/resume;
  /// signed-out and offline users pay nothing.
  static void backupSoon() {
    if (!isSignedIn) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 3), () => backupNow());
  }
}
