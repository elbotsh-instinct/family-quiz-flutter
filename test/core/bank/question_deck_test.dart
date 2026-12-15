import 'dart:convert';

import 'package:family_quiz/core/bank/bank_loader.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/question_deck.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_harness.dart';

void main() {
  late QuestionBank bank;

  setUpAll(() {
    bank = loadRealBank();
  });

  test('a 6x6 board draws 36 different questions', () {
    final QuestionDeck deck = QuestionDeck(bank: bank, seed: 7);
    final Set<String> ids = <String>{};
    for (int i = 0; i < 36; i++) {
      final Question? question = deck.draw(category: 'دين');
      expect(question, isNotNull);
      ids.add(question!.id);
    }
    expect(ids.length, 36);
    expect(deck.drawnCount, 36);
  });

  test('draws respect the requested scope', () {
    final QuestionDeck deck = QuestionDeck(bank: bank, seed: 3);
    for (int i = 0; i < 10; i++) {
      final Question question = deck.draw(category: 'جغرافيا', tier: Tier.medium)!;
      expect(question.category, 'جغرافيا');
      expect(question.tier, Tier.medium);
    }
  });

  test('same seed, same order', () {
    final QuestionDeck a = QuestionDeck(bank: bank, seed: 42);
    final QuestionDeck b = QuestionDeck(bank: bank, seed: 42);
    for (int i = 0; i < 12; i++) {
      expect(a.draw(category: 'تاريخ')!.id, b.draw(category: 'تاريخ')!.id);
    }
  });

  test('different seeds diverge', () {
    final QuestionDeck a = QuestionDeck(bank: bank, seed: 1);
    final QuestionDeck b = QuestionDeck(bank: bank, seed: 2);
    final List<String> first = List<String>.generate(8, (_) => a.draw(category: 'ألغاز')!.id);
    final List<String> second = List<String>.generate(8, (_) => b.draw(category: 'ألغاز')!.id);
    expect(first, isNot(equals(second)));
  });

  test('remaining shrinks as questions are drawn', () {
    final QuestionDeck deck = QuestionDeck(bank: bank, seed: 5);
    final int start = deck.remaining(category: 'دين', tier: Tier.easy);
    deck.draw(category: 'دين', tier: Tier.easy);
    expect(deck.remaining(category: 'دين', tier: Tier.easy), start - 1);
  });

  test('an exhausted scope repeats instead of dead-ending', () {
    const String tiny = '''
    {"version":"v1","cats":[{"name":"صغير","easy":[
      {"id":"t1","q":"١","ch":["أ","ب"],"a":"أ"},
      {"id":"t2","q":"٢","ch":["أ","ب"],"a":"أ"}
    ]}]}''';
    final QuestionDeck deck = QuestionDeck(bank: BankLoader.parse(tiny), seed: 1);
    final List<String> drawn = <String>[deck.draw()!.id, deck.draw()!.id, deck.draw()!.id];
    expect(drawn.toSet().length, 2);
  });

  test('empty scope returns null', () {
    final QuestionDeck deck = QuestionDeck(bank: bank, seed: 1);
    expect(deck.draw(category: 'مش موجود'), isNull);
  });

  test('reset forgets what was drawn', () {
    final QuestionDeck deck = QuestionDeck(bank: bank, seed: 9);
    deck.draw();
    expect(deck.drawnCount, 1);
    deck.reset();
    expect(deck.drawnCount, 0);
  });

  test('exhausting one scope does not bring back another scope questions', () {
    QuestionBank tiny() => BankLoader.parse(
      jsonEncode(<String, Object?>{
        'version': 'v1',
        'cats': <Object?>[
          <String, Object?>{
            'name': 'أ',
            'easy': <Object?>[
              <String, Object?>{'q': 'أ١', 'ch': <String>['١', '٢'], 'a': '١', 'id': 'a1'},
              <String, Object?>{'q': 'أ٢', 'ch': <String>['١', '٢'], 'a': '١', 'id': 'a2'},
            ],
            'medium': <Object?>[],
            'hard': <Object?>[],
          },
          <String, Object?>{
            'name': 'ب',
            'easy': <Object?>[
              <String, Object?>{'q': 'ب١', 'ch': <String>['١', '٢'], 'a': '١', 'id': 'b1'},
              <String, Object?>{'q': 'ب٢', 'ch': <String>['١', '٢'], 'a': '١', 'id': 'b2'},
            ],
            'medium': <Object?>[],
            'hard': <Object?>[],
          },
        ],
      }),
    );

    for (int seed = 0; seed < 20; seed += 1) {
      final QuestionDeck deck = QuestionDeck(bank: tiny(), seed: seed);
      final String first = deck.draw(category: 'ب', tier: Tier.easy)!.id;
      for (int i = 0; i < 4; i += 1) {
        deck.draw(category: 'أ', tier: Tier.easy);
      }
      final String second = deck.draw(category: 'ب', tier: Tier.easy)!.id;
      expect(
        second,
        isNot(first),
        reason: 'ب had a question left, so draining أ must not hand back a ب already drawn',
      );
    }
  });
}
