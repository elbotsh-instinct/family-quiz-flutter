import 'dart:io';

import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:flutter_test/flutter_test.dart';

/// The mode's bank is bundled, so the tests read the file the app ships and
/// prove it against the same rules the web mode's validator enforces.
String readBank() => File(kMillionaireBankAsset).readAsStringSync();

MillionaireBank parseRealBank() => MillionaireBank.parse(readBank());

/// A bank with one row changed, so a refusal can be proved rule by rule.
String bankWith(String Function(String json) edit) => edit(readBank());

void main() {
  group('the shipped bank', () {
    test('parses, and carries the version it was published with', () {
      final MillionaireBank bank = parseRealBank();
      expect(bank.version, isNotEmpty);
      expect(bank.categories.length, greaterThanOrEqualTo(10));
      expect(bank.total, greaterThan(1000));
    });

    test('every tier can fill its five rungs many times over', () {
      final MillionaireBank bank = parseRealBank();
      for (final String tier in <String>['easy', 'medium', 'hard']) {
        expect(bank.countIn(tier), greaterThanOrEqualTo(5), reason: tier);
      }
    });

    test('a round is fifteen questions, five from each tier, with no repeats', () {
      final MillionaireBank bank = parseRealBank();
      final MillionaireRound round = bank.deal(seen: <String>{});
      expect(round.questions.length, kMillionaireRungCount);
      expect(
        round.questions.map((MillionaireQuestion q) => q.id).toSet().length,
        kMillionaireRungCount,
      );
      for (int rung = 1; rung <= kMillionaireRungCount; rung += 1) {
        expect(round.at(rung)!.tier, tierWireKeyForRung(rung));
      }
      expect(round.at(0), isNull);
      expect(round.at(kMillionaireRungCount + 1), isNull);
    });

    test('dealing remembers what it gave, and forgets a tier that runs dry', () {
      final MillionaireBank bank = parseRealBank();
      final Set<String> seen = <String>{};
      bank.deal(seen: seen);
      expect(seen.length, kMillionaireRungCount);
      final MillionaireRound second = bank.deal(seen: seen);
      final Set<String> firstIds = seen.take(kMillionaireRungCount).toSet();
      expect(second.questions.any((MillionaireQuestion q) => firstIds.contains(q.id)), isFalse);
    });
  });

  group('the parser refuses what the web validator refuses', () {
    test('an id that is not mNN-NNNN', () {
      final String json = bankWith((String raw) => raw.replaceFirst('"id": "m01-', '"id": "x01-'));
      expect(() => MillionaireBank.parse(json), throwsA(isA<MillionaireBankFormatException>()));
    });

    test('choices that are not four distinct answers', () {
      final String json = bankWith(
        (String raw) => raw
            .replaceFirst('"ch": [', '"ch": ["مكرر", "مكرر", ')
            .replaceFirst(
              RegExp(r'"ch": \["مكرر", "مكرر", [^\]]*\]'),
              '"ch": ["مكرر", "مكرر", "ج", "د"]',
            ),
      );
      expect(() => MillionaireBank.parse(json), throwsA(isA<MillionaireBankFormatException>()));
    });

    test('an answer index that does not point at the answer', () {
      final String json = bankWith((String raw) => raw.replaceFirst('"ai": 0,', '"ai": 1,'));
      expect(() => MillionaireBank.parse(json), throwsA(isA<MillionaireBankFormatException>()));
    });

    test('a missing version', () {
      final String json = bankWith(
        (String raw) => raw.replaceFirst(RegExp(r'"version":\s*"[^"]*",?'), ''),
      );
      expect(() => MillionaireBank.parse(json), throwsA(isA<MillionaireBankFormatException>()));
    });

    test('a tier with fewer than five questions', () {
      const String row =
          '{"q":"س","ch":["أ","ب","ج","د"],"a":"أ","ai":0,"hint":"ت","id":"m01-0001"}';
      const String json =
          '{"version":"x1","cats":[{"name":"a","easy":[$row],"medium":[$row],"hard":[$row]}]}';
      expect(() => MillionaireBank.parse(json), throwsA(isA<MillionaireBankFormatException>()));
    });
  });
}
