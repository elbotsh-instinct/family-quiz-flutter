import 'package:family_quiz/core/bank/bank_loader.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_harness.dart';

void main() {
  group('real bank file', () {
    late QuestionBank bank;

    setUpAll(() {
      bank = loadRealBank();
    });

    test('parses with a version and a full catalogue', () {
      expect(bank.version, startsWith('v'));
      // Loose floors, not snapshots: the bank grows every cycle and a test that
      // pins 5,053 would break on every publish. The floors catch a truncated
      // or half-written file.
      expect(bank.categoryCount, greaterThanOrEqualTo(15));
      expect(bank.totalQuestions, greaterThanOrEqualTo(4000));
      expect(bank.warnings.where((String w) => w.contains('مش من ضمن الاختيارات')), isEmpty);
    });

    test('every id is unique', () {
      final List<String> ids = bank.allQuestions.map((Question q) => q.id).toList();
      expect(ids.toSet().length, ids.length);
    });

    test('the seven original categories are present', () {
      for (final String name in <String>[
        'دين',
        'جغرافيا',
        'تاريخ',
        'كورة قدم',
        'ألغاز',
        'معلومات عامة',
        'من أنا',
      ]) {
        expect(bank.category(name), isNotNull, reason: 'missing category $name');
      }
    });

    test('the four newer categories parse with questions in every tier', () {
      for (final String name in <String>['فلك', 'لغة عربية', 'لغة إنجليزية', 'طب']) {
        final BankCategory? category = bank.category(name);
        expect(category, isNotNull, reason: 'missing category $name');
        for (final Tier tier in Tier.values) {
          expect(
            category!.countIn(tier),
            greaterThan(0),
            reason: '$name has no ${tier.wireKey} questions',
          );
        }
      }
    });

    test('filters by category and tier', () {
      final List<Question> easyDeen = bank.questions(category: 'دين', tier: Tier.easy);
      expect(easyDeen, isNotEmpty);
      for (final Question question in easyDeen) {
        expect(question.category, 'دين');
        expect(question.tier, Tier.easy);
      }
      expect(bank.questions(category: 'دين').length, greaterThan(easyDeen.length));
      expect(bank.questions(tier: Tier.hard), isNotEmpty);
      expect(bank.questions().length, bank.totalQuestions);
      expect(bank.questions(category: 'مش موجود'), isEmpty);
    });

    test('tier points follow the game rules', () {
      expect(Tier.easy.points, 10);
      expect(Tier.medium.points, 20);
      expect(Tier.hard.points, 30);
    });

    test('"من أنا" questions carry three clues and no choices', () {
      final List<Question> whoAmI = bank.questions(category: 'من أنا');
      expect(whoAmI, isNotEmpty);
      final Question sample = whoAmI.first;
      expect(sample.prompt, isNull);
      expect(sample.clues.length, 3);
      expect(sample.hasChoices, isFalse);
      expect(sample.format, QuestionFormat.whoAmI);
      expect(sample.answer, isNotEmpty);
    });

    test('flag questions carry an image and choices', () {
      final Question flag = bank.questions(category: 'أعلام', tier: Tier.easy).first;
      expect(flag.images, isNotEmpty);
      expect(flag.images.first.path, isNotEmpty);
      expect(flag.choices.length, greaterThanOrEqualTo(2));
      expect(flag.format, QuestionFormat.picture);
    });

    test('picture-word questions chain images with operators', () {
      final Question chain = bank.questions(category: 'صور وكلمة').first;
      expect(chain.images.length, greaterThanOrEqualTo(2));
      expect(chain.operators, isNotEmpty);
      expect(chain.format, QuestionFormat.pictureChain);
    });

    test('optional fields are read when present, null when absent', () {
      final Question withWhy = bank
          .questions(category: 'الدخيل')
          .firstWhere((Question q) => q.explanation != null);
      expect(withWhy.explanation, isNotEmpty);

      final Iterable<Question> noHint = bank.allQuestions.where((Question q) => !q.hasHint);
      expect(noHint, isNotEmpty);
      expect(noHint.first.hint, isNull);
    });

    test('answers match one of the choices wherever there are choices', () {
      for (final Question question in bank.allQuestions) {
        if (question.hasChoices) {
          expect(
            question.choices,
            contains(question.answer),
            reason: '${question.id} answer not in choices',
          );
        }
      }
    });

    test('lookup by id works', () {
      final Question first = bank.allQuestions.first;
      expect(bank.byId(first.id), same(first));
      expect(bank.byId('nope-0000'), isNull);
    });
  });

  group('envelope handling', () {
    test('rejects broken JSON', () {
      expect(() => BankLoader.parse('{not json'), throwsA(isA<BankFormatException>()));
    });

    test('rejects a payload with no cats', () {
      expect(() => BankLoader.parse('{"version":"v1"}'), throwsA(isA<BankFormatException>()));
    });

    test('rejects a bank whose categories are all empty', () {
      expect(
        () => BankLoader.parse('{"version":"v1","cats":[{"name":"فاضي","easy":[]}]}'),
        throwsA(isA<BankFormatException>()),
      );
    });

    test('skips broken rows instead of losing the bank', () {
      const String json = '''
      {"version":"v9","cats":[{"name":"دين","easy":[
        {"id":"a1","q":"س؟","ch":["1","2"],"a":"1","hint":""},
        {"q":"من غير id","ch":["1"],"a":"1"},
        {"id":"a2","ch":["1","2"],"a":"2","hint":"","extra_field":"محفوظ"}
      ]}]}''';
      final QuestionBank bank = BankLoader.parse(json);
      expect(bank.totalQuestions, 2);
      expect(bank.byId('a1'), isNotNull);
      expect(bank.byId('a2')?.raw['extra_field'], 'محفوظ');
      expect(bank.warnings.join(' '), contains('اتشال'));
    });

    test('duplicate ids are dropped and reported', () {
      const String json = '''
      {"version":"v9","cats":[{"name":"دين","easy":[
        {"id":"a1","q":"س؟","ch":["1"],"a":"1"},
        {"id":"a1","q":"س تاني؟","ch":["1"],"a":"1"}
      ]}]}''';
      final QuestionBank bank = BankLoader.parse(json);
      expect(bank.totalQuestions, 1);
      expect(bank.warnings.join(' '), contains('مكرر'));
    });

    test('a skipped category takes its questions with it', () {
      const String json = '''
      {"version":"v9","cats":[
        {"name":"دين","easy":[{"id":"a1","q":"س١؟","ch":["1"],"a":"1"}]},
        {"name":"دين","easy":[{"id":"a9","q":"س مكرر التصنيف؟","ch":["1"],"a":"1"}]},
        {"name":"فاضي","easy":[{"q":"صف بلا id","ch":["1"],"a":"1"}],"medium":[],"hard":[]}
      ]}''';
      final QuestionBank bank = BankLoader.parse(json);
      final Set<String> ids = bank.allQuestions.map((Question q) => q.id).toSet();
      expect(ids, <String>{'a1'}, reason: 'only the category that was kept counts');
      expect(bank.byId('a9'), isNull);
      expect(bank.totalQuestions, 1);
      expect(bank.categoryCount, 1);
    });

    test('a question dropped for a repeated id is not counted anywhere', () {
      const String json = '''
      {"version":"v9","cats":[
        {"name":"دين","easy":[{"id":"a1","q":"س١؟","ch":["1"],"a":"1"}]},
        {"name":"أدب","easy":[{"id":"a1","q":"س بنفس الـ id؟","ch":["1"],"a":"1"}]}
      ]}''';
      final QuestionBank bank = BankLoader.parse(json);
      expect(bank.allQuestions.where((Question q) => q.id == 'a1').length, 1);
      expect(bank.totalQuestions, 1);
    });
  });
}
