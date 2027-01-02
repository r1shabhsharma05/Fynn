import 'package:flutter/material.dart';

import '../data/aptitude_bank.dart';
import '../data/question_bank.dart';
import '../state/practice_store.dart';
import '../widgets/glass_button.dart';

const _background = Color(0xFF050505);
const _surface = Color(0xFF111113);
const _raised = Color(0xFF19191C);
const _border = Color(0xFF303034);
const _silver = Color(0xFFD8D8DC);
const _muted = Color(0xFF99999F);
const _white = Color(0xFFF6F6F7);
const _green = Color(0xFF3FB950);

/// One due question, normalised across the placement bank and the
/// aptitude bank so the session UI stays single-path.
class _RevisionItem {
  const _RevisionItem({
    required this.id,
    required this.meta,
    required this.question,
    required this.answer,
  });

  final String id;
  final String meta;
  final String question;
  final String answer;
}

List<_RevisionItem> _dueItems(PracticeStore store) {
  final placementById = {for (final q in placementQuestions) q.id: q};
  final aptitudeById = {for (final q in aptitudeQuestions) q.id: q};
  final items = <_RevisionItem>[];
  for (final id in store.dueRevisionIds()) {
    final placement = placementById[id];
    if (placement != null) {
      items.add(_RevisionItem(
        id: id,
        meta:
            '${placementSections[int.parse(placement.section)].name}  ·  ${placement.difficulty.toUpperCase()}',
        question: placement.question,
        answer: placement.answerEnglish,
      ));
      continue;
    }
    final aptitude = aptitudeById[id];
    if (aptitude != null) {
      items.add(_RevisionItem(
        id: id,
        meta: 'Aptitude  ·  ${aptitude.difficulty.toUpperCase()}',
        question: aptitude.question,
        answer:
            'Correct: ${aptitude.options[aptitude.correctIndex]}\n\n${aptitude.explanationEnglish}',
      ));
    }
  }
  return items;
}

/// Spaced revision session: question, reveal answer, rate yourself.
/// Again = tomorrow, Good = +3/+7/+14 days then out, Easy jumps a stage.
class RevisionScreen extends StatefulWidget {
  const RevisionScreen({super.key});

  @override
  State<RevisionScreen> createState() => _RevisionScreenState();
}

class _RevisionScreenState extends State<RevisionScreen> {
  final _store = PracticeStore.instance;
  late List<_RevisionItem> _items;
  int _index = 0;
  bool _showAnswer = false;
  bool _ratingInProgress = false;
  int _gotIt = 0;

  @override
  void initState() {
    super.initState();
    _items = _dueItems(_store);
  }

  Future<void> _rate(RevisionRating rating) async {
    if (_ratingInProgress || !_showAnswer || _index >= _items.length) return;
    final item = _items[_index];
    setState(() => _ratingInProgress = true);
    try {
      await _store.rateRevision(item.id, rating);
      if (!mounted) return;
      setState(() {
        if (rating != RevisionRating.again) _gotIt++;
        _index++;
        _showAnswer = false;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Could not save your rating. Please try again.')),
      );
    } finally {
      if (mounted) setState(() => _ratingInProgress = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final done = _index >= _items.length;
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text('Revise today'),
        backgroundColor: _background,
      ),
      body: SafeArea(
        child: done ? _buildDone() : _buildQuestion(_items[_index]),
      ),
    );
  }

  Widget _buildDone() => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.check_circle_rounded, color: _green, size: 40),
            const SizedBox(height: 16),
            Text(
              _items.isEmpty
                  ? 'Nothing due today.'
                  : 'Revision done. $_gotIt of ${_items.length} solid.',
              style: const TextStyle(
                  color: _white, fontSize: 21, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            const Text(
              'Again comes back tomorrow. Good returns after 3, 7, then 14 days. Easy moves straight ahead.',
              style: TextStyle(color: _muted, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 49,
              width: double.infinity,
              child: GlassButton(
                onPressed: () => Navigator.of(context).maybePop(),
                style: FilledButton.styleFrom(
                  backgroundColor: _silver,
                  foregroundColor: _background,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('Back to home',
                    style: TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      );

  Widget _buildQuestion(_RevisionItem item) => ListView(
        padding: const EdgeInsets.fromLTRB(21, 12, 21, 28),
        children: [
          Text(
            'QUESTION ${_index + 1} OF ${_items.length}',
            style: const TextStyle(
                color: _muted,
                fontSize: 10,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (_index + 1) / _items.length,
              minHeight: 4,
              backgroundColor: _raised,
              valueColor: const AlwaysStoppedAnimation<Color>(_green),
            ),
          ),
          const SizedBox(height: 29),
          Text(item.question,
              style: const TextStyle(
                  color: _white,
                  fontSize: 23,
                  height: 1.3,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 13),
          Text(item.meta,
              style: const TextStyle(
                  color: _muted, fontSize: 10, letterSpacing: .4)),
          const SizedBox(height: 27),
          if (!_showAnswer)
            OutlinedButton.icon(
              onPressed: () => setState(() => _showAnswer = true),
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('Show answer'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _white,
                side: const BorderSide(color: _border),
                minimumSize: const Size.fromHeight(49),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            )
          else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: _border),
              ),
              child: Text(item.answer,
                  style: const TextStyle(
                      color: _silver, fontSize: 13, height: 1.6)),
            ),
            const SizedBox(height: 24),
            Row(children: [
              Expanded(
                  child: OutlinedButton(
                      onPressed: _ratingInProgress
                          ? null
                          : () => _rate(RevisionRating.again),
                      style: OutlinedButton.styleFrom(
                          foregroundColor: _white,
                          side: const BorderSide(color: _border),
                          minimumSize: const Size.fromHeight(49),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14))),
                      child: const Text('Again · 1d'))),
              const SizedBox(width: 8),
              Expanded(
                  child: GlassButton(
                      onPressed: _ratingInProgress
                          ? null
                          : () => _rate(RevisionRating.good),
                      style: FilledButton.styleFrom(
                          backgroundColor: _silver,
                          foregroundColor: _background,
                          minimumSize: const Size.fromHeight(49),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14))),
                      child: const Text('Good',
                          style: TextStyle(fontWeight: FontWeight.w600)))),
              const SizedBox(width: 8),
              Expanded(
                  child: OutlinedButton(
                      onPressed: _ratingInProgress
                          ? null
                          : () => _rate(RevisionRating.easy),
                      style: OutlinedButton.styleFrom(
                          foregroundColor: _green,
                          side: const BorderSide(color: _green),
                          minimumSize: const Size.fromHeight(49),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14))),
                      child: const Text('Easy'))),
            ]),
          ],
        ],
      );
}
