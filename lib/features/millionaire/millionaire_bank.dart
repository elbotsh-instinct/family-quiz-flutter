import 'dart:convert';
import 'dart:math';

import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:flutter/foundation.dart';

/// Where the mode's bank lives inside the app. One string, read by the loader
/// and by the tests, so a moved file is one edit.
const String kMillionaireBankAsset = 'assets/bank/ml/questions.json';

/// A Millionaire bank that cannot be played: wrong envelope, a row that breaks
/// one of the mode's own rules, or a tier too thin to fill its five rungs.
///
/// Loud on purpose. The web mode refuses a bad bank rather than playing a
/// half-filled ladder, and the app does the same: a run built on a bank that
/// failed a rule is a run nobody can trust.
class MillionaireBankFormatException implements Exception {
  const MillionaireBankFormatException(this.message);

  final String message;

  @override
  String toString() => 'MillionaireBankFormatException($message)';
}

/// One Millionaire question, exactly as the bank writes it.
///
/// Six fields and no more: `q`, `ch`, `a`, `ai`, `hint`, `id`. The web mode's
/// strict validator is the contract, so this model refuses the same rows it
/// refuses: an id that is not `mNN-NNNN`, four choices that are not four
/// distinct non-empty strings, and `ch[ai]` that is not `a`.
@immutable
class MillionaireQuestion {
  const MillionaireQuestion({
    required this.id,
    required this.prompt,
    required this.choices,
    required this.correctIndex,
    required this.category,
    required this.tier,
    this.hint,
  });

  final String id;
  final String prompt;
  final List<String> choices;
  final int correctIndex;
  final String category;

  /// Wire key of the tier the row came from: `easy`, `medium` or `hard`.
  final String tier;

  /// The bank's own hint. Every row in m44 has one, but the model does not
  /// assume it: a missing hint is a lifeline that says so, not a crash.
  final String? hint;

  String get answer => choices[correctIndex];

  bool get hasHint => hint != null && hint!.trim().isNotEmpty;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'q': prompt,
    'ch': choices,
    'ai': correctIndex,
    'a': answer,
    'hint': hint ?? '',
    'cat': category,
    'tier': tier,
  };

  /// Reads one stored question back. Used by the saved run, not by the bank
  /// parser: a stored question is already validated and only has to survive a
  /// restart.
  static MillionaireQuestion fromJson(Object? raw) {
    if (raw is! Map) {
      throw const MillionaireBankFormatException('stored question is not an object');
    }
    final Object? choices = raw['ch'];
    if (raw['id'] is! String || raw['q'] is! String || choices is! List || raw['ai'] is! int) {
      throw const MillionaireBankFormatException('stored question is missing a field');
    }
    final List<String> list = choices.map((Object? value) => '$value').toList(growable: false);
    final int index = raw['ai']! as int;
    if (list.length != 4 || index < 0 || index > 3) {
      throw const MillionaireBankFormatException('stored question has a broken choice list');
    }
    return MillionaireQuestion(
      id: raw['id']! as String,
      prompt: raw['q']! as String,
      choices: list,
      correctIndex: index,
      category: '${raw['cat'] ?? ''}',
      tier: '${raw['tier'] ?? 'easy'}',
      hint: raw['hint'] is String && (raw['hint']! as String).trim().isNotEmpty
          ? raw['hint']! as String
          : null,
    );
  }

  @override
  bool operator ==(Object other) => other is MillionaireQuestion && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'MillionaireQuestion($id, $category/$tier)';
}

/// The Millionaire question bank: a version and thirteen categories of rows in
/// three tiers.
///
/// Same envelope as the family bank (`{"version","cats"}`), different content:
/// this file is the mode's own (`ml/questions.json`), never the family bank,
/// and it is bundled in the app so a night with no network still plays.
@immutable
class MillionaireBank {
  MillionaireBank({
    required this.version,
    required List<String> categories,
    required Map<String, List<MillionaireQuestion>> byTier,
  }) : categories = List<String>.unmodifiable(categories),
       byTier = Map<String, List<MillionaireQuestion>>.unmodifiable(
         <String, List<MillionaireQuestion>>{
           for (final String tier in const <String>['easy', 'medium', 'hard'])
             tier: List<MillionaireQuestion>.unmodifiable(
               byTier[tier] ?? const <MillionaireQuestion>[],
             ),
         },
       );

  /// The version string is the only thing that moves a cached copy, so it is
  /// read from the file and shown, never written down twice.
  final String version;

  final List<String> categories;

  /// Rows per tier, pooled across categories: a round takes five from each tier
  /// wherever they come from, exactly as the web mode deals.
  final Map<String, List<MillionaireQuestion>> byTier;

  int countIn(String tier) => byTier[tier]?.length ?? 0;

  int get total =>
      byTier.values.fold(0, (int sum, List<MillionaireQuestion> rows) => sum + rows.length);

  static const int _questionsPerTier = 5;

  /// Parses and validates. Throws [MillionaireBankFormatException] on the first
  /// row that breaks a rule, naming the row, because a bank that is one row
  /// short of the mode's contract is a bank to fix, not to play around.
  static MillionaireBank parse(String json) {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException catch (error) {
      throw MillionaireBankFormatException('الملف مش JSON صالح: ${error.message}');
    }
    if (decoded is! Map<String, Object?>) {
      throw const MillionaireBankFormatException('الجذر لازم يكون object فيه version و cats');
    }
    final Object? version = decoded['version'];
    if (version is! String || version.trim().isEmpty) {
      throw const MillionaireBankFormatException('مفيش version في بنك المليونير');
    }
    final Object? cats = decoded['cats'];
    if (cats is! List || cats.isEmpty) {
      throw const MillionaireBankFormatException('مفيش cats أو القايمة فاضية');
    }

    final List<String> names = <String>[];
    final Map<String, List<MillionaireQuestion>> byTier = <String, List<MillionaireQuestion>>{
      'easy': <MillionaireQuestion>[],
      'medium': <MillionaireQuestion>[],
      'hard': <MillionaireQuestion>[],
    };
    final Set<String> seenIds = <String>{};
    final RegExp idShape = RegExp(r'^m\d{2}-\d{4}$');

    for (final Object? rawCat in cats) {
      if (rawCat is! Map) {
        throw const MillionaireBankFormatException('تصنيف مش object');
      }
      final Object? name = rawCat['name'];
      if (name is! String || name.trim().isEmpty) {
        throw const MillionaireBankFormatException('تصنيف من غير اسم');
      }
      names.add(name);
      for (final String tier in const <String>['easy', 'medium', 'hard']) {
        final Object? rows = rawCat[tier];
        if (rows is! List) {
          throw MillionaireBankFormatException('التصنيف «$name» ناقصه «$tier»');
        }
        for (final Object? raw in rows) {
          final MillionaireQuestion question = _parseRow(
            raw,
            category: name,
            tier: tier,
            idShape: idShape,
          );
          if (!seenIds.add(question.id)) {
            throw MillionaireBankFormatException('السؤال ${question.id} مكرر');
          }
          byTier[tier]!.add(question);
        }
      }
    }

    for (final String tier in byTier.keys) {
      if (byTier[tier]!.length < _questionsPerTier) {
        throw MillionaireBankFormatException(
          'المستوى «$tier» فيه ${byTier[tier]!.length} سؤال، وأقل حاجة $_questionsPerTier',
        );
      }
    }

    return MillionaireBank(version: version, categories: names, byTier: byTier);
  }

  static MillionaireQuestion _parseRow(
    Object? raw, {
    required String category,
    required String tier,
    required RegExp idShape,
  }) {
    if (raw is! Map) {
      throw MillionaireBankFormatException('صف مش object في «$category»');
    }
    final Object? id = raw['id'];
    if (id is! String || !idShape.hasMatch(id)) {
      throw MillionaireBankFormatException('رقم سؤال مش على الشكل mNN-NNNN في «$category»: $id');
    }
    final Object? prompt = raw['q'];
    if (prompt is! String || prompt.trim().isEmpty) {
      throw MillionaireBankFormatException('السؤال $id من غير نص');
    }
    final Object? choices = raw['ch'];
    if (choices is! List || choices.length != 4) {
      throw MillionaireBankFormatException('السؤال $id مش فيه ٤ اختيارات');
    }
    final List<String> texts = <String>[];
    for (final Object? choice in choices) {
      if (choice is! String || choice.trim().isEmpty) {
        throw MillionaireBankFormatException('السؤال $id فيه اختيار فاضي');
      }
      texts.add(choice);
    }
    if (texts.map((String text) => text.trim()).toSet().length != 4) {
      throw MillionaireBankFormatException('السؤال $id فيه اختيارات مكررة');
    }
    final Object? index = raw['ai'];
    if (index is! int || index < 0 || index > 3) {
      throw MillionaireBankFormatException('السؤال $id فيه ai مش من ٠ لـ ٣');
    }
    final Object? answer = raw['a'];
    if (answer is! String || texts[index] != answer) {
      throw MillionaireBankFormatException('السؤال $id: الإجابة مش مطابقة للاختيار رقم $index');
    }
    final Object? hint = raw['hint'];
    return MillionaireQuestion(
      id: id,
      prompt: prompt,
      choices: List<String>.unmodifiable(texts),
      correctIndex: index,
      category: category,
      tier: tier,
      hint: hint is String && hint.trim().isNotEmpty ? hint : null,
    );
  }

  /// Deals one run: five rows from each tier, no id repeated while the tier has
  /// fresh rows left.
  ///
  /// [seen] carries the ids the player has already met, and is extended with
  /// the ids this deal takes. A tier whose fresh rows run short is forgotten and
  /// dealt from the whole pool again, which is the web mode's own rule and the
  /// reason a family that plays every night still gets questions.
  MillionaireRound deal({Random? random, Set<String>? seen}) {
    final Random rng = random ?? Random();
    final Set<String> used = seen ?? <String>{};
    final List<MillionaireQuestion> round = <MillionaireQuestion>[];
    for (final String tier in const <String>['easy', 'medium', 'hard']) {
      final List<MillionaireQuestion> pool = byTier[tier]!;
      List<MillionaireQuestion> fresh = pool
          .where((MillionaireQuestion row) => !used.contains(row.id))
          .toList();
      if (fresh.length < _questionsPerTier) {
        used.removeAll(pool.map((MillionaireQuestion row) => row.id));
        fresh = List<MillionaireQuestion>.of(pool);
      }
      fresh.shuffle(rng);
      final List<MillionaireQuestion> picked = fresh
          .take(_questionsPerTier)
          .toList(growable: false);
      used.addAll(picked.map((MillionaireQuestion row) => row.id));
      round.addAll(picked);
    }
    return MillionaireRound(questions: round);
  }
}

/// The fifteen questions of one run, in rung order.
@immutable
class MillionaireRound {
  MillionaireRound({required List<MillionaireQuestion> questions})
    : questions = List<MillionaireQuestion>.unmodifiable(questions) {
    if (this.questions.length != kMillionaireRungCount) {
      throw MillionaireBankFormatException(
        'الجولة لازم $kMillionaireRungCount سؤال، اتجاب ${this.questions.length}',
      );
    }
  }

  final List<MillionaireQuestion> questions;

  /// The question on a rung, counted from 1. Null outside the ladder.
  MillionaireQuestion? at(int rung) {
    if (rung < 1 || rung > questions.length) {
      return null;
    }
    return questions[rung - 1];
  }

  /// Swaps the question on [rung] for a spare from the same tier, for «غيّر
  /// السؤال». Returns a new round; the old one is never mutated under a screen.
  MillionaireRound replaceAt(int rung, MillionaireQuestion replacement) {
    final List<MillionaireQuestion> next = List<MillionaireQuestion>.of(questions);
    next[rung - 1] = replacement;
    return MillionaireRound(questions: next);
  }
}
