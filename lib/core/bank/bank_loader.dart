import 'dart:convert';

import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:flutter/foundation.dart';

/// Thrown when a bank file cannot be read at all (bad JSON, no categories).
class BankFormatException implements Exception {
  const BankFormatException(this.message, {this.origin});

  final String message;
  final String? origin;

  @override
  String toString() => 'BankFormatException(${origin ?? 'bank'}): $message';
}

/// Parses bank JSON into a [QuestionBank].
///
/// The file shape is the one the HTML game already ships and must stay
/// byte-compatible with it:
///
/// ```json
/// {
///   "version": "v441c",
///   "cats": [
///     {
///       "name": "دين",
///       "easy":   [{"q": "...", "ch": ["..."], "a": "...", "hint": "", "id": "c01-0001"}],
///       "medium": [ ... ],
///       "hard":   [ ... ]
///     }
///   ]
/// }
/// ```
///
/// Parsing is strict about the envelope (version + cats) and forgiving about
/// individual rows: a broken question is skipped and reported in
/// [QuestionBank.warnings] instead of taking the whole bank down mid-game.
abstract final class BankLoader {
  static Future<QuestionBank> load(BankSource source) async {
    final String raw = await source.read();
    return parse(raw, origin: source.label);
  }

  static QuestionBank parse(String json, {String origin = 'bank'}) {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException catch (error) {
      throw BankFormatException('الملف مش JSON صالح: ${error.message}', origin: origin);
    }
    if (decoded is! Map<String, Object?>) {
      throw BankFormatException('الجذر لازم يكون object فيه version و cats', origin: origin);
    }

    final Object? cats = decoded['cats'];
    if (cats is! List || cats.isEmpty) {
      throw BankFormatException('مفيش cats أو القايمة فاضية', origin: origin);
    }

    final List<String> warnings = <String>[];
    final String version = _readVersion(decoded['version'], warnings);
    final List<BankCategory> categories = <BankCategory>[];
    final List<Question> all = <Question>[];
    final Set<String> seenIds = <String>{};
    int skippedRows = 0;
    int answerNotInChoices = 0;

    for (final Object? rawCategory in cats) {
      if (rawCategory is! Map<String, Object?>) {
        skippedRows++;
        continue;
      }
      final String name = _asString(rawCategory['name'])?.trim() ?? '';
      if (name.isEmpty) {
        skippedRows++;
        continue;
      }
      final Map<Tier, List<Question>> byTier = <Tier, List<Question>>{};
      final Set<String> categoryIds = <String>{};
      for (final Tier tier in Tier.values) {
        final Object? rows = rawCategory[tier.wireKey];
        final List<Question> questions = <Question>[];
        if (rows is List) {
          for (final Object? row in rows) {
            if (row is! Map<String, Object?>) {
              skippedRows++;
              continue;
            }
            final Question? question = _readQuestion(
              row,
              category: name,
              tier: tier,
              warnings: warnings,
              skipped: () => skippedRows++,
            );
            if (question == null) {
              continue;
            }
            // Held here, not added to the bank, until the category itself is
            // accepted: a category dropped for being empty or a repeat must not
            // leave its questions behind in allQuestions.
            if (!categoryIds.add(question.id)) {
              warnings.add('سؤال مكرر بنفس الـ id اتشال: ${question.id}');
              continue;
            }
            if (question.hasChoices && !question.choices.contains(question.answer)) {
              answerNotInChoices++;
            }
            questions.add(question);
          }
        }
        byTier[tier] = questions;
      }
      final BankCategory category = BankCategory(name: name, byTier: byTier);
      if (category.isEmpty) {
        warnings.add('تصنيف من غير أسئلة اتشال: $name');
        continue;
      }
      if (categories.any((BankCategory existing) => existing.name == category.name)) {
        warnings.add('تصنيف بنفس الاسم مرتين: $name');
        continue;
      }
      // The category is kept, so its questions join the bank now, minus any id
      // another kept category already used.
      final Map<Tier, List<Question>> kept = <Tier, List<Question>>{};
      for (final MapEntry<Tier, List<Question>> entry in byTier.entries) {
        final List<Question> rows = <Question>[];
        for (final Question question in entry.value) {
          if (!seenIds.add(question.id)) {
            warnings.add('سؤال مكرر بنفس الـ id اتشال: ${question.id}');
            continue;
          }
          rows.add(question);
        }
        kept[entry.key] = rows;
      }
      final BankCategory accepted = BankCategory(name: name, byTier: kept);
      if (accepted.isEmpty) {
        warnings.add('تصنيف من غير أسئلة اتشال: $name');
        continue;
      }
      categories.add(accepted);
      all.addAll(kept.values.expand((List<Question> rows) => rows));
    }

    if (categories.isEmpty) {
      throw BankFormatException('مفيش تصنيف فيه أسئلة', origin: origin);
    }
    if (skippedRows > 0) {
      warnings.insert(0, '$skippedRows صف مش مفهوم اتشال من البنك');
    }
    if (answerNotInChoices > 0) {
      warnings.insert(0, '$answerNotInChoices سؤال الإجابة الصحيحة مش من ضمن الاختيارات');
    }

    return QuestionBank(
      version: version,
      categories: categories,
      allQuestions: all,
      warnings: warnings,
      origin: origin,
    );
  }

  static String _readVersion(Object? raw, List<String> warnings) {
    final String version = _asString(raw)?.trim() ?? '';
    if (version.isEmpty) {
      warnings.add('البنك من غير رقم إصدار');
    }
    return version;
  }

  static Question? _readQuestion(
    Map<String, Object?> row, {
    required String category,
    required Tier tier,
    required List<String> warnings,
    required VoidCallback skipped,
  }) {
    final String? id = _asString(row['id'])?.trim();
    final String? answer = _asString(row['a'])?.trim();
    if (id == null || id.isEmpty || answer == null || answer.isEmpty) {
      skipped();
      return null;
    }

    final List<String> choices = _stringList(row['ch']);
    final List<String> clues = _stringList(row['clues']);
    final List<String> images = _stringList(row['imgs']);
    final List<String> alts = _stringList(row['ialt']);
    final List<String> operators = _stringList(row['ops']);
    final String? prompt = _nullIfEmpty(_asString(row['q']));
    final String? hint = _nullIfEmpty(_asString(row['hint']));
    final String? explanation =
        _nullIfEmpty(_asString(row['why'])) ??
        _nullIfEmpty(_asString(row['fix'])) ??
        _nullIfEmpty(_asString(row['ex']));

    return Question(
      id: id,
      category: category,
      tier: tier,
      prompt: prompt,
      clues: clues,
      choices: choices,
      answer: answer,
      hint: hint,
      explanation: explanation,
      images: <BankImage>[
        for (int i = 0; i < images.length; i++)
          BankImage(path: images[i], alt: i < alts.length ? alts[i] : null),
      ],
      operators: operators,
      raw: Map<String, Object?>.unmodifiable(row),
    );
  }

  static String? _asString(Object? value) {
    if (value is String) {
      return value;
    }
    if (value is num) {
      return value.toString();
    }
    return null;
  }

  static String? _nullIfEmpty(String? value) {
    if (value == null) {
      return null;
    }
    final String trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static List<String> _stringList(Object? value) {
    if (value is List) {
      return <String>[
        for (final Object? item in value)
          if (item is String && item.trim().isNotEmpty) item.trim(),
      ];
    }
    if (value is String && value.trim().isNotEmpty) {
      return <String>[value.trim()];
    }
    return const <String>[];
  }
}
