import 'dart:math';

import 'package:family_quiz/core/bank/bank_models.dart';

/// Draws questions without repeats, per (category, tier) scope.
///
/// Every mode needs the same behaviour, so it lives here once: draw a question
/// from a shuffled pool, never hand out the same id twice, and only fall back to
/// repeats once the pool is exhausted (a 12x3 board needs 36 questions from
/// 120 — repeats should never happen by accident).
class QuestionDeck {
  QuestionDeck({required this.bank, int? seed}) : _random = Random(seed);

  final QuestionBank bank;
  final Random _random;

  final Map<String, List<Question>> _pools = <String, List<Question>>{};
  final Set<String> _drawn = <String>{};

  /// Ids already handed out.
  Set<String> get drawn => Set<String>.unmodifiable(_drawn);

  int get drawnCount => _drawn.length;

  /// Questions left in the scope, ignoring repeats.
  int remaining({String? category, Tier? tier}) {
    final List<Question> pool = _poolFor(category, tier);
    return pool.where((Question question) => !_drawn.contains(question.id)).length;
  }

  /// Draws one question, or null when the scope has no questions at all.
  Question? draw({String? category, Tier? tier}) {
    final String key = _key(category, tier);
    List<Question> pool = _poolFor(category, tier);
    List<Question> fresh = pool
        .where((Question question) => !_drawn.contains(question.id))
        .toList();
    if (fresh.isEmpty) {
      // Pool exhausted: reshuffle the same scope and allow repeats rather than
      // dead-ending the game.
      _pools[key] = List<Question>.of(bank.questions(category: category, tier: tier))
        ..shuffle(_random);
      pool = _pools[key]!;
      fresh = pool.where((Question question) => !_drawn.contains(question.id)).toList();
      if (fresh.isEmpty) {
        _drawn.clear();
        fresh = List<Question>.of(pool);
      }
      if (fresh.isEmpty) {
        return null;
      }
    }
    final Question picked = fresh[_random.nextInt(fresh.length)];
    _drawn.add(picked.id);
    return picked;
  }

  /// Forgets what was drawn (new game, same deck).
  void reset() {
    _drawn.clear();
    _pools.clear();
  }

  List<Question> _poolFor(String? category, Tier? tier) {
    return _pools.putIfAbsent(_key(category, tier), () {
      return List<Question>.of(bank.questions(category: category, tier: tier))..shuffle(_random);
    });
  }

  String _key(String? category, Tier? tier) => '${category ?? '*'}|${tier?.wireKey ?? '*'}';
}
