import 'package:flutter/foundation.dart';

/// Difficulty tier. Points follow the game's own rules: 10 / 20 / 30.
enum Tier {
  easy('easy', 10, 'سهل'),
  medium('medium', 20, 'متوسط'),
  hard('hard', 30, 'صعب');

  const Tier(this.wireKey, this.points, this.label);

  /// Key used in bank.json.
  final String wireKey;

  /// Score for answering this tier correctly.
  final int points;

  /// Arabic label for UI.
  final String label;

  static Tier? fromWireKey(String key) {
    for (final Tier tier in Tier.values) {
      if (tier.wireKey == key) {
        return tier;
      }
    }
    return null;
  }
}

/// How a question is presented. Derived from the data, never stored, so the
/// bank file stays in the exact shape the HTML game already writes.
enum QuestionFormat {
  /// Prompt plus a list of choices.
  standard,

  /// "من أنا": no prompt, three clues, free-text answer.
  whoAmI,

  /// One image, choices underneath (flags, landmarks).
  picture,

  /// Images joined by operators to build a word (صور وكلمة).
  pictureChain,
}

/// An image reference from the bank.
@immutable
class BankImage {
  const BankImage({required this.path, this.alt});

  final String path;
  final String? alt;

  @override
  String toString() => 'BankImage($path)';
}

/// One question, immutable and self-describing.
@immutable
class Question {
  const Question({
    required this.id,
    required this.category,
    required this.tier,
    required this.answer,
    this.prompt,
    this.clues = const <String>[],
    this.choices = const <String>[],
    this.hint,
    this.explanation,
    this.images = const <BankImage>[],
    this.operators = const <String>[],
    this.raw = const <String, Object?>{},
  });

  final String id;
  final String category;
  final Tier tier;

  /// Question text. Null for "من أنا" questions, which use [clues] instead.
  final String? prompt;

  final List<String> clues;
  final List<String> choices;

  /// The correct answer, as text. Always matches one of [choices] when there
  /// are choices.
  final String answer;

  /// Optional lifeline hint. Null or empty when the bank has none.
  final String? hint;

  /// Optional "why" / "fix" text from the bank, shown after the answer.
  final String? explanation;

  final List<BankImage> images;

  /// Operators between images, e.g. `['+']` for صور وكلمة.
  final List<String> operators;

  /// The untouched source map, for fields this model does not name yet.
  final Map<String, Object?> raw;

  QuestionFormat get format {
    if (images.isNotEmpty) {
      return operators.isEmpty ? QuestionFormat.picture : QuestionFormat.pictureChain;
    }
    if (prompt == null && clues.isNotEmpty) {
      return QuestionFormat.whoAmI;
    }
    return QuestionFormat.standard;
  }

  bool get hasChoices => choices.isNotEmpty;
  bool get hasHint => hint != null && hint!.isNotEmpty;
  bool get isPicture => images.isNotEmpty;

  /// True when the two options are the verdict words themselves, as every
  /// «صح أم خطأ» item in the bank is.
  ///
  /// The question text already names both answers ("صح أم خطأ؟ ..."), so the
  /// choices lifeline has nothing to reveal on these items: buying it would
  /// halve the points to show «صح» and «خطأ», which the player can already see
  /// in the prompt. The options are drawn free instead, and the lifeline is not
  /// offered at all. Matched on the options rather than the category name, so
  /// the rule follows the item and not the shelf it sits on.
  bool get optionsAreVerdicts =>
      choices.length == 2 && choices.contains(_trueWord) && choices.contains(_falseWord);

  static const String _trueWord = 'صح';
  static const String _falseWord = 'خطأ';

  @override
  bool operator ==(Object other) => other is Question && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Question($id, $category/${tier.wireKey}, $format)';
}

/// A bank category (دين، جغرافيا، ...) with its questions split by tier.
@immutable
class BankCategory {
  BankCategory({required this.name, required Map<Tier, List<Question>> byTier})
    : byTier = Map<Tier, List<Question>>.unmodifiable(<Tier, List<Question>>{
        for (final Tier tier in Tier.values)
          tier: List<Question>.unmodifiable(byTier[tier] ?? const <Question>[]),
      });

  final String name;
  final Map<Tier, List<Question>> byTier;

  List<Question> questionsIn(Tier tier) => byTier[tier] ?? const <Question>[];

  int countIn(Tier tier) => questionsIn(tier).length;

  int get total => byTier.values.fold(0, (int sum, List<Question> list) => sum + list.length);

  /// Tiers that actually have questions, in easy→hard order.
  List<Tier> get availableTiers =>
      Tier.values.where((Tier tier) => countIn(tier) > 0).toList(growable: false);

  bool get isEmpty => total == 0;

  @override
  String toString() => 'BankCategory($name, $total)';
}

/// A parsed question bank: the read-only contract every mode draws from.
@immutable
class QuestionBank {
  QuestionBank({
    required this.version,
    required List<BankCategory> categories,
    required List<Question> allQuestions,
    List<String> warnings = const <String>[],
    this.origin = 'bank',
  }) : categories = List<BankCategory>.unmodifiable(categories),
       allQuestions = List<Question>.unmodifiable(allQuestions),
       warnings = List<String>.unmodifiable(warnings),
       _byId = <String, Question>{
         for (final Question question in allQuestions) question.id: question,
       },
       _byName = <String, BankCategory>{
         for (final BankCategory category in categories) category.name: category,
       };

  /// Content version of the bank file, e.g. `v441c`.
  final String version;

  final List<BankCategory> categories;
  final List<Question> allQuestions;

  /// Non-fatal problems found while parsing (skipped rows, odd data).
  final List<String> warnings;

  /// Where the bank came from (asset path, file path), for the home footer.
  final String origin;

  final Map<String, Question> _byId;
  final Map<String, BankCategory> _byName;

  int get totalQuestions => allQuestions.length;
  int get categoryCount => categories.length;
  bool get isEmpty => allQuestions.isEmpty;

  BankCategory? category(String name) => _byName[name];

  Question? byId(String id) => _byId[id];

  List<String> get categoryNames =>
      categories.map((BankCategory category) => category.name).toList(growable: false);

  /// The core lookup: questions filtered by category name and/or tier.
  /// Both filters are optional; with neither you get the whole bank.
  List<Question> questions({String? category, Tier? tier}) {
    if (category == null && tier == null) {
      return allQuestions;
    }
    final BankCategory? found = category == null ? null : _byName[category];
    if (category != null && found == null) {
      return const <Question>[];
    }
    if (found != null && tier != null) {
      return found.questionsIn(tier);
    }
    if (found != null) {
      return found.byTier.values.expand((List<Question> list) => list).toList(growable: false);
    }
    return allQuestions.where((Question question) => question.tier == tier).toList(growable: false);
  }

  @override
  String toString() => 'QuestionBank($version, $categoryCount cats, $totalQuestions q)';
}
