/// Question-pack OTA: extra questions fetched as one small JSON file,
/// cached on device, merged append-only over the built-in bank.
///
/// Manual trigger only — nothing here runs on app start. The fetch is
/// injected so tests never touch the network; the default fetcher uses
/// dart:io, so no new dependency is needed.
///
/// Pack format:
/// {"version": 2, "questions": [{"id": "p2_1", "section": "6",
///   "difficulty": "easy", "question": "...",
///   "answerEnglish": "...", "answerHinglish": "..."}]}
///
/// A pack is a cumulative snapshot: a newer pack replaces the cached
/// one. Ids must be new (e.g. "p1_1") and never collide with the
/// built-in bank ids q1..q892.

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:shared_preferences/shared_preferences.dart';

import '../data/question_bank.dart';

/// Where the latest pack is published (the Fynn landing site).
const questionPackUrl = 'https://fynn-vercal-app.pages.dev/packs/latest.json';

class PackData {
  const PackData({required this.version, required this.questions});

  final int version;
  final List<PlacementQuestion> questions;
}

const _difficulties = {'easy', 'medium', 'hard'};

/// Built-in bank ids look like q1..q892; a pack may never reuse that
/// shape, even for numbers the bank has not reached yet.
final _bankIdPattern = RegExp(r'^q\d+$');
final _idPattern = RegExp(r'^[A-Za-z0-9_-]+$');

/// Parse and validate a pack.
///
/// Throws [FormatException] when the envelope itself is broken (not
/// JSON, not an object, missing/non-positive version, questions not a
/// list). Individual malformed rows are skipped, as are rows whose id
/// duplicates an earlier row or appears in [existingIds] (pass the
/// built-in bank ids) — one bad row never sinks the whole pack.
PackData parsePack(String json, {Set<String> existingIds = const {}}) {
  final Object? decoded;
  try {
    decoded = jsonDecode(json);
  } on FormatException {
    throw const FormatException('Question pack is not valid JSON.');
  }
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('Question pack must be a JSON object.');
  }
  final version = decoded['version'];
  if (version is! int || version < 1) {
    throw const FormatException(
        'Question pack version must be a positive integer.');
  }
  final rows = decoded['questions'];
  if (rows is! List) {
    throw const FormatException('Question pack questions must be a list.');
  }
  return PackData(
    version: version,
    questions: _parseRows(rows, existingIds),
  );
}

/// [parsePack] on a background isolate: pack JSON can be large, and
/// decoding + validating it must never block a frame. The sync
/// [parsePack] stays for tests and tiny payloads.
Future<PackData> parsePackAsync(String json,
        {Set<String> existingIds = const {}}) =>
    Isolate.run(() => parsePack(json, existingIds: existingIds));

List<PlacementQuestion> _parseRows(
    List<dynamic> rows, Set<String> existingIds) {
  final seen = <String>{};
  final questions = <PlacementQuestion>[];
  for (final row in rows) {
    final question = _parseRow(row);
    if (question == null) continue;
    if (existingIds.contains(question.id)) continue;
    if (!seen.add(question.id)) continue;
    questions.add(question);
  }
  return questions;
}

PlacementQuestion? _parseRow(Object? row) {
  if (row is! Map<String, dynamic>) return null;
  String? field(String name) {
    final value = row[name];
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  final id = field('id');
  final section = field('section');
  final difficulty = field('difficulty');
  final question = field('question');
  final answerEnglish = field('answerEnglish');
  final answerHinglish = field('answerHinglish');
  if (id == null ||
      section == null ||
      difficulty == null ||
      question == null ||
      answerEnglish == null ||
      answerHinglish == null) {
    return null;
  }
  if (!_idPattern.hasMatch(id) || _bankIdPattern.hasMatch(id)) return null;
  final sectionIndex = int.tryParse(section);
  if (sectionIndex == null ||
      sectionIndex < 0 ||
      sectionIndex >= placementSections.length) {
    return null;
  }
  if (!_difficulties.contains(difficulty)) return null;
  return PlacementQuestion(
    id: id,
    section: section,
    difficulty: difficulty,
    question: question,
    answerEnglish: answerEnglish,
    answerHinglish: answerHinglish,
  );
}

/// Append-only merge: existing questions keep their order and win on
/// id clashes; pack questions with a fresh id are appended in order.
List<PlacementQuestion> mergeQuestions(
  List<PlacementQuestion> existing,
  List<PlacementQuestion> pack,
) {
  final seen = existing.map((q) => q.id).toSet();
  return [
    ...existing,
    for (final question in pack)
      if (seen.add(question.id)) question,
  ];
}

Map<String, String> _questionToJson(PlacementQuestion q) => {
      'id': q.id,
      'section': q.section,
      'difficulty': q.difficulty,
      'question': q.question,
      'answerEnglish': q.answerEnglish,
      'answerHinglish': q.answerHinglish,
    };

enum PackUpdateResult { updated, upToDate, failed }

class PackUpdateOutcome {
  const PackUpdateOutcome({
    required this.result,
    required this.version,
    required this.message,
  });

  final PackUpdateResult result;

  /// Pack version now cached (unchanged on upToDate/failed).
  final int version;

  /// Short user-facing line, e.g. "5 new questions added (pack v2)."
  final String message;
}

/// Fetches [url] and returns the response body. Injected in tests.
typedef PackHttpGet = Future<String> Function(Uri url);

Future<String> _defaultHttpGet(Uri url) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final request = await client.getUrl(url);
    final response = await request.close().timeout(const Duration(seconds: 20));
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('Pack download failed (HTTP ${response.statusCode}).',
          uri: url);
    }
    return await response.transform(utf8.decoder).join();
  } finally {
    client.close(force: true);
  }
}

/// On-device cache for the downloaded pack. Call [load] once, then
/// [checkForUpdates] only from an explicit user action.
class QuestionPackStore {
  QuestionPackStore();

  /// Shared instance: loaded in main(), read by the question bank,
  /// updated from Settings.
  static final instance = QuestionPackStore();

  static const versionKey = 'fynn_pack_version_v1';
  static const questionsKey = 'fynn_pack_questions_v1';

  // A backup must not silently drop questions that have saved progress.
  static Future<bool> validBackupRows(String raw) => Isolate.run(() {
        final rows = jsonDecode(raw);
        return rows is List && rows.every((row) => _parseRow(row) != null);
      });

  int _generation = 0;
  int _version = 0;
  List<PlacementQuestion> _questions = const [];

  int get version => _version;
  List<PlacementQuestion> get questions => _questions;

  /// Read the cached pack. A corrupt cache reads as "no pack" instead
  /// of crashing; the next successful update overwrites it.
  Future<void> load() async {
    final generation = ++_generation;
    final prefs = await SharedPreferences.getInstance();
    if (generation != _generation) return;
    final version = prefs.get(versionKey);
    _version = version is int ? version : 0;
    _questions = const [];
    final raw = prefs.get(questionsKey);
    if (raw is! String || raw.isEmpty) return;
    try {
      final existingIds = placementQuestions.map((q) => q.id).toSet();
      final questions = await Isolate.run(() {
        final rows = jsonDecode(raw);
        return rows is List
            ? _parseRows(rows, existingIds)
            : const <PlacementQuestion>[];
      });
      // An update or another load may have finished while this was parsing.
      if (generation == _generation) _questions = questions;
    } on FormatException {
      // The old cache was cleared above. Do not clear a newer update.
    }
  }

  /// Fetch the latest pack; save it only when its version is newer
  /// than the cached one. Network/parse failures leave the cache
  /// untouched and report [PackUpdateResult.failed].
  Future<PackUpdateOutcome> checkForUpdates({PackHttpGet? httpGet}) async {
    final PackData pack;
    try {
      final body = await (httpGet ?? _defaultHttpGet)(
        Uri.parse(questionPackUrl),
      );
      pack = await parsePackAsync(
        body,
        existingIds: placementQuestions.map((q) => q.id).toSet(),
      );
    } catch (_) {
      return PackUpdateOutcome(
        result: PackUpdateResult.failed,
        version: _version,
        message: 'Could not check for new questions. '
            'Check your internet and try again.',
      );
    }

    if (pack.version <= _version) {
      return PackUpdateOutcome(
        result: PackUpdateResult.upToDate,
        version: _version,
        message: 'You already have the latest questions (pack v$_version).',
      );
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(versionKey, pack.version);
    await prefs.setString(
      questionsKey,
      jsonEncode(pack.questions.map(_questionToJson).toList()),
    );
    _generation++;
    _version = pack.version;
    _questions = pack.questions;
    return PackUpdateOutcome(
      result: PackUpdateResult.updated,
      version: _version,
      message: pack.questions.isEmpty
          ? 'Question pack updated to v$_version.'
          : '${pack.questions.length} new questions added (pack v$_version).',
    );
  }
}
