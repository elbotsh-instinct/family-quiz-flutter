import 'dart:math';

import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/bid/bid_game.dart';
import 'package:family_quiz/features/minigames/bus/bus_game.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_game.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_question.dart';
import 'package:family_quiz/features/minigames/content/minigame_content.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/who/who_game.dart';
import 'package:flutter_test/flutter_test.dart';

const CharacterId who = CharacterId.girl;

BuzzGame buzz() => BuzzGame(
  players: <BuzzPlayer>[
    BuzzPlayer(name: 'أ', character: who),
    BuzzPlayer(name: 'ب', character: who),
  ],
  questions: const <BuzzQuestion>[
    BuzzQuestion('س1', 'ج1'),
    BuzzQuestion('س2', 'ج2'),
    BuzzQuestion('س3', 'ج3'),
  ],
  random: Random(7),
);

TurnDuelGame turn(TurnDuelKind kind) => TurnDuelGame(
  kind: kind,
  players: <TurnDuelPlayer>[
    TurnDuelPlayer(name: 'أ', character: who),
    TurnDuelPlayer(name: 'ب', character: who),
  ],
  random: Random(5),
);

void main() {
  group('سؤال السرعة: التحبيس', () {
    test('اللي داس بدري ما يقدرش يدوس تاني بعد ما السؤال يظهر', () {
      final BuzzGame game = buzz();
      game.start();
      expect(game.phase, BuzzPhase.countdown);
      expect(game.buzz(0), isFalse, reason: 'الدوسة الأولى بتحبس اللاعب');
      expect(game.locked[0], isTrue);
      game.arm();
      expect(
        game.buzz(0),
        isNull,
        reason: 'المحبوس مالوش دوسة بعد ما السؤال يظهر',
      );
      expect(game.phase, BuzzPhase.armed);
    });

    test('الغلط بيدي الاستيل للتاني', () {
      final BuzzGame game = buzz();
      game.start();
      game.arm();
      expect(game.buzz(0), isTrue);
      game.judge(false);
      expect(game.steal, isTrue);
      expect(game.buzzer, 1);
      expect(game.phase, BuzzPhase.answering);
    });

    test('الاستيل ما يروحش لمتحبس: السؤال بيتشال وواحد جديد ينزل', () {
      final BuzzGame game = buzz();
      game.start();
      final String first = game.question.question;
      expect(game.buzz(0), isFalse, reason: '0 داس بدري واتحبس');
      game.arm();
      expect(game.buzz(1), isTrue);
      game.judge(false);
      expect(game.steal, isFalse, reason: 'مفيش استيل لو التاني متحبس');
      expect(game.buzzer, isNull);
      expect(
        game.phase,
        BuzzPhase.countdown,
        reason: 'سؤال جديد بنفس قواعد البداية',
      );
      expect(
        game.question.question,
        isNot(first),
        reason: 'السؤال القديم اتشال',
      );
    });
  });

  group('مين أنا: شاشة الخصوصية', () {
    test('الكلمة ما بتتلعبش قبل التسليم', () {
      final WhoGame game = WhoGame(
        teams: <String>['أ', 'ب'],
        random: Random(3),
      );
      expect(game.phase, WhoPhase.ready);
      game.startTurn();
      expect(game.phase, WhoPhase.handoff);
      game.gotIt();
      expect(game.got[0], 0, reason: 'مفيش عدّ قبل ما حد يمسك التابلت');
      game.beginTurn();
      expect(game.phase, WhoPhase.play);
      game.gotIt();
      expect(game.got[0], 1);
    });

    test('الفريق التاني بياخد تسليم لوحده', () {
      final WhoGame game = WhoGame(
        teams: <String>['أ', 'ب'],
        random: Random(3),
      );
      game.startTurn();
      game.beginTurn();
      game.timeUp();
      game.nextTurn();
      expect(game.turn, 1);
      expect(
        game.phase,
        WhoPhase.handoff,
        reason: 'تسليم تاني قبل دور الفريق التاني',
      );
      game.beginTurn();
      game.timeUp();
      game.nextTurn();
      expect(game.phase, WhoPhase.finished);
    });
  });

  group('الذكر بالدور: تراجع', () {
    test('رجّع آخر كلمة بيرجّع الدور', () {
      final TurnDuelGame game = turn(TurnDuelKind.mara);
      game.start();
      game.say();
      expect(game.count, 1);
      expect(game.turn, 1);
      game.undo();
      expect(game.count, 0);
      expect(game.turn, 0);
    });

    test('ما فيش تراجع قبل أي كلمة', () {
      final TurnDuelGame game = turn(TurnDuelKind.chain);
      game.start();
      game.undo();
      expect(game.count, 0);
      expect(game.turn, 0);
    });
  });

  group('أتوبيس', () {
    test('حرف تاني بيدّي حرف مختلف في نص اللعب', () {
      final BusGame game = BusGame(
        teams: <String>['أ', 'ب'],
        random: Random(11),
      );
      game.reveal();
      final String first = game.letter;
      game.newLetter();
      expect(game.letter, isNot(first));
      expect(game.phase, BusPhase.play);
    });

    test('الخانة تتصفّر بالضغط المطوّل', () {
      final BusGame game = BusGame(
        teams: <String>['أ', 'ب'],
        random: Random(11),
      );
      game.reveal();
      game.stop();
      game.cycle(0, 0);
      expect(game.scores[0][0], 10);
      game.clear(0, 0);
      expect(game.scores[0][0], 0);
    });

    test('وقّف بعد ما الجدول يفتح ما بيعملش حاجة', () {
      final BusGame game = BusGame(
        teams: <String>['أ', 'ب'],
        random: Random(11),
      );
      game.reveal();
      game.stop();
      game.cycle(0, 0);
      game.stop();
      expect(game.phase, BusPhase.score);
      expect(game.scores[0][0], 10, reason: 'النقط ما تتضيّعش من دوسة زيادة');
    });
  });

  test('سلسلة: الحرف بيطلع واحد في كل دور', () {
    final TurnDuelGame game = TurnDuelGame(
      kind: TurnDuelKind.chain,
      players: <TurnDuelPlayer>[
        TurnDuelPlayer(name: 'أ', character: who),
        TurnDuelPlayer(name: 'ب', character: who),
      ],
      prompts: const <String>['ب'],
      random: Random(1),
    );
    game.start();
    expect(game.prompt, 'ب');
    game.say();
    expect(game.prompt, 'ت');
    game.say();
    expect(game.prompt, 'ث');
  });

  test('ذكر بالدور: الموضوع ما بيتغيرش في نص الجولة', () {
    final TurnDuelGame game = TurnDuelGame(
      kind: TurnDuelKind.mara,
      players: <TurnDuelPlayer>[
        TurnDuelPlayer(name: 'أ', character: who),
        TurnDuelPlayer(name: 'ب', character: who),
      ],
      prompts: const <String>['حاجات حمرا'],
      random: Random(1),
    );
    game.start();
    game.say();
    game.say();
    expect(game.prompt, 'حاجات حمرا');
  });

  test('سلسلة: الحرف بيرجع لأول الأبجدية بعد آخر حرف', () {
    final TurnDuelGame game = TurnDuelGame(
      kind: TurnDuelKind.chain,
      players: <TurnDuelPlayer>[
        TurnDuelPlayer(name: 'أ', character: who),
        TurnDuelPlayer(name: 'ب', character: who),
      ],
      prompts: const <String>['ي'],
      random: Random(1),
    );
    game.start();
    game.say();
    expect(game.prompt, 'ا');
  });

  test('كل لاعب ليه عدّاد كلماته هو', () {
    final TurnDuelGame game = TurnDuelGame(
      kind: TurnDuelKind.mara,
      players: <TurnDuelPlayer>[
        TurnDuelPlayer(name: 'أ', character: who),
        TurnDuelPlayer(name: 'ب', character: who),
      ],
      prompts: const <String>['حاجات حمرا'],
      random: Random(1),
    );
    game.start();
    game.say();
    game.say();
    game.say();
    expect(game.saidBy(0), 2);
    expect(game.saidBy(1), 1);
    game.undo();
    expect(game.saidBy(0), 1);
  });

  test('أتوبيس: الحروف الصعبة مش في السحب', () {
    // «ق» وث وذ وز وظ وض وغ: كل حرف فيهم كان بيسيب خانة فاضية أو جدل على كلمة.
    for (final String hard in <String>['ق', 'ث', 'ذ', 'ز', 'ظ', 'ض', 'غ']) {
      expect(
        kBusLetters,
        isNot(contains(hard)),
        reason: 'الحرف $hard لسه بيتسحب',
      );
    }
    expect(kBusLetters.toSet().length, kBusLetters.length, reason: 'حرف مكرر');
    expect(kBusLetters.length, 21);
  });

  test('مزايدة: السقف بيوقف المزاد ومش بيتعداه', () {
    final BidGame game = BidGame(
      players: <BidPlayer>[
        BidPlayer(name: 'أ', character: who),
        BidPlayer(name: 'ب', character: who),
      ],
      topics: const <String>['دول عربية'],
      ceiling: 8,
      random: Random(1),
    );
    game.raise(0, 5);
    game.raise(1, 5);
    expect(game.bid, 8);
    expect(game.atCeiling, isTrue);
  });

  test('مزايدة: السقف بينزل لطول الليست', () {
    // «ألوان» فيها ١٦ لون: رقم ٣٠ مش ممكن حد ينفّذه، فالسقف الفعلي ١٦.
    final BidGame game = BidGame(
      players: <BidPlayer>[
        BidPlayer(name: 'أ', character: who),
        BidPlayer(name: 'ب', character: who),
      ],
      topics: const <String>['ألوان'],
      random: Random(2),
    );
    expect(game.topic, 'ألوان');
    expect(game.maxBid, 16);
    game.raise(0, 5);
    expect(game.bid, 5);
  });

  test('مزايدة: شيك ليست الدول العربية ٢٢ دولة', () {
    // جامعة الدول العربية: ٢٢ عضوًا. الليست ١٦ كانت ناقصة، واللي بيسرد بلد
    // عربي حقيقي لازم يلاقيه في الليست.
    expect(kBidChecklists['دول عربية']!.length, 22);
  });

  test('مزايدة: كل موضوع في السقف عنده ليست حكم', () {
    for (final String topic in kBidTopics) {
      expect(
        kBidChecklists[topic],
        isNotNull,
        reason: 'الموضوع «$topic» بيتلعب من غير ليست',
      );
      expect(kBidChecklists[topic]!.length, greaterThanOrEqualTo(12));
      expect(
        kBidChecklists[topic]!.toSet().length,
        kBidChecklists[topic]!.length,
      );
    }
  });
}
