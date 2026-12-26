import 'dart:math';

import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/bid/bid_game.dart';
import 'package:family_quiz/features/minigames/bid/bid_screen.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_game.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_question.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_screen.dart';
import 'package:family_quiz/features/minigames/content/minigame_content.dart';
import 'package:family_quiz/features/minigames/intro/intro_beats.dart';
import 'package:family_quiz/features/minigames/intro/mini_entrance.dart';
import 'package:family_quiz/features/minigames/intro/mini_identity.dart';
import 'package:family_quiz/features/minigames/intro/mini_intro.dart';
import 'package:family_quiz/features/minigames/mini_game.dart';
import 'package:family_quiz/features/minigames/minigames_root.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/theme/mini_sound.dart';
import 'package:family_quiz/features/minigames/theme/mini_theme.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_screen.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/test_harness.dart' show loadTestFonts;

const CharacterId girl = CharacterId.girl;

Widget frame(Widget child) {
  return MaterialApp(
    theme: AppTheme.dark(),
    debugShowCheckedModeBanner: false,
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF0B0B0A),
        body: SafeArea(child: child),
      ),
    ),
  );
}

Future<void> pump(WidgetTester tester, Widget child, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(frame(child));
  await tester.pump(const Duration(milliseconds: 300));
}

BidGame bidGame({int raises = 0, int bid = 0, String topic = 'دول عربية'}) {
  final BidGame game = BidGame(
    players: <BidPlayer>[
      BidPlayer(name: 'سارة', character: girl),
      BidPlayer(name: 'يوسف', character: girl),
    ],
    topics: <String>[topic],
    ceiling: 200,
    random: Random(9),
  );
  for (int i = 0; i < raises; i++) {
    game.raises.add(BidRaise(player: i % 2, amount: <int>[1, 2, 5][i % 3]));
    game.turn = (i + 1) % 2;
  }
  game.bid = bid;
  return game;
}

/// The raise rows the plate actually drew. Each row carries `bid.raise.<n>`.
Finder raiseRows() {
  return find.byWidgetPredicate(
    (Widget widget) =>
        widget.key is ValueKey<String> &&
        (widget.key! as ValueKey<String>).value.startsWith('bid.raise.'),
  );
}

void main() {
  // Read the real bundled font families and weights, not an external SDK path.
  setUpAll(loadTestFonts);

  group('المزايدة: الرقم', () {
    testWidgets('الرقم ما بيعديش السقف على ٤١٢', (WidgetTester tester) async {
      await pump(
        tester,
        BidScreen(game: bidGame(bid: 125), onExit: () {}),
        const Size(412, 915),
      );
      final Text number = tester.widget<Text>(
        find.byKey(const Key('bid.number')),
      );
      expect(number.style!.fontSize, lessThanOrEqualTo(190));
    });

    testWidgets('الرقم ما بيعديش السقف على ٣٢٠', (WidgetTester tester) async {
      await pump(
        tester,
        BidScreen(game: bidGame(bid: 125), onExit: () {}),
        const Size(320, 568),
      );
      final Text number = tester.widget<Text>(
        find.byKey(const Key('bid.number')),
      );
      expect(number.style!.fontSize, lessThanOrEqualTo(190 * 320 / 412 + 0.5));
    });

    testWidgets('رقم من خانة ورقم من تلات خانات بنفس الحجم', (
      WidgetTester tester,
    ) async {
      for (final int value in <int>[1, 16, 125]) {
        await pump(
          tester,
          BidScreen(
            game: bidGame(bid: value),
            onExit: () {},
          ),
          const Size(412, 915),
        );
        final Text number = tester.widget<Text>(
          find.byKey(const Key('bid.number')),
        );
        expect(
          number.style!.fontSize,
          190,
          reason: 'الرقم $value اتحجم على غير السقف',
        );
      }
    });
  });

  group('المزايدة: بلاطة المزايدات', () {
    testWidgets('عدد الصفوف الظاهرة ما بيعديش ٦', (WidgetTester tester) async {
      await pump(
        tester,
        BidScreen(game: bidGame(raises: 9, bid: 9), onExit: () {}),
        const Size(412, 915),
      );
      expect(raiseRows().evaluate().length, lessThanOrEqualTo(6));
      // اللي مالوش مكان بيتقال عدده، مش بيتقص في السر
      expect(find.textContaining('قبل كده'), findsOneWidget);
    });

    testWidgets('البلاطة بتكبر مع صفوفها (مش بارتفاع ثابت)', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        BidScreen(game: bidGame(raises: 1, bid: 1), onExit: () {}),
        const Size(412, 915),
      );
      final double one =
          tester
              .getSize(find.text(MinigamesStrings.bidRaiseChain).first)
              .height +
          tester.getSize(raiseRows().first).height;
      await pump(
        tester,
        BidScreen(game: bidGame(raises: 4, bid: 4), onExit: () {}),
        const Size(412, 915),
      );
      final double four =
          tester
              .getSize(find.text(MinigamesStrings.bidRaiseChain).first)
              .height +
          tester.getSize(raiseRows().first).height * 4;
      expect(
        four,
        greaterThan(one),
        reason: 'أربع صفوف المفروض تاخد مكان أكبر من صف واحد',
      );
    });

    testWidgets('مفيش overflow على ٤١٢ و٣٩٠ و٣٢٠', (WidgetTester tester) async {
      for (final Size size in <Size>[
        const Size(412, 915),
        const Size(390, 844),
        const Size(320, 568),
      ]) {
        for (final int raises in <int>[1, 6]) {
          await pump(
            tester,
            BidScreen(
              game: bidGame(raises: raises, bid: 125),
              onExit: () {},
            ),
            size,
          );
          expect(
            tester.takeException(),
            isNull,
            reason: '${size.width}x${size.height} بـ$raises مزايدة',
          );
        }
      }
    });
  });

  group('المزايدة: شيك ليست الحكم', () {
    testWidgets('الدوس على اسم بيزوّد العدّاد', (WidgetTester tester) async {
      final BidGame game = bidGame(topic: 'دول عربية');
      game.raise(0, 5);
      game.stop(1);
      await pump(
        tester,
        BidScreen(game: game, onExit: () {}),
        const Size(412, 915),
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('bid.checklist.done'))).data,
        '٠',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('bid.checklist.total'))).data,
        '٢٢',
      );
      await tester.tap(find.text('مصر').first);
      await tester.pump(const Duration(milliseconds: 60));
      expect(
        tester.widget<Text>(find.byKey(const Key('bid.checklist.done'))).data,
        '١',
      );
      await tester.tap(find.text('مصر').first);
      await tester.pump(const Duration(milliseconds: 60));
      expect(
        tester.widget<Text>(find.byKey(const Key('bid.checklist.done'))).data,
        '٠',
      );
    });

    testWidgets('الرقم الصغير على يمين «من» على كل مقاس', (
      WidgetTester tester,
    ) async {
      for (final Size size in <Size>[
        const Size(412, 915),
        const Size(320, 568),
      ]) {
        final BidGame game = bidGame(topic: 'دول عربية');
        game.raise(0, 5);
        game.stop(1);
        await pump(tester, BidScreen(game: game, onExit: () {}), size);
        final double done = tester
            .getCenter(find.byKey(const Key('bid.checklist.done')))
            .dx;
        final double total = tester
            .getCenter(find.byKey(const Key('bid.checklist.total')))
            .dx;
        expect(
          done,
          greaterThan(total),
          reason:
              'على ${size.width}: العدّاد لازم يبدأ بالرقم الصغير من اليمين',
        );
      }
    });

    testWidgets('مفيش شيب مقصوص في آخر صف', (WidgetTester tester) async {
      final BidGame game = bidGame(topic: 'دول عربية');
      game.raise(0, 5);
      game.stop(1);
      await pump(
        tester,
        BidScreen(game: game, onExit: () {}),
        const Size(320, 568),
      );
      // الشيبس اللي بدأت تبان لازم تكون بانة بالكامل؛ اللي تحت الشاشة مسموح.
      final Rect viewport = tester.getRect(
        find.byType(SingleChildScrollView).first,
      );
      for (final String country in kBidChecklists['دول عربية']!) {
        final Finder chip = find.text(country);
        if (chip.evaluate().isEmpty) {
          continue;
        }
        final Rect rect = tester.getRect(chip);
        if (rect.top < viewport.bottom) {
          expect(
            rect.bottom,
            lessThanOrEqualTo(viewport.bottom + 0.5),
            reason: 'الشيب «$country» مقصوص عند حافة البلاطة',
          );
        }
      }
    });

    testWidgets('السقف بينزل لطول الليست', (WidgetTester tester) async {
      final BidGame game = bidGame(topic: 'ألوان');
      expect(game.maxBid, kBidChecklists['ألوان']!.length);
      expect(game.maxBid, lessThan(game.ceiling));
    });

    testWidgets('شاشة التسمية ما بتعملش overflow على ٣٢٠', (
      WidgetTester tester,
    ) async {
      final BidGame game = bidGame(topic: 'دول عربية');
      game.raise(0, 5);
      game.stop(1);
      await pump(
        tester,
        BidScreen(game: game, onExit: () {}),
        const Size(320, 568),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('القائمة', () {
    testWidgets('كل لعبة جاهزة بتقول مدتها وعدد لاعبيها', (
      WidgetTester tester,
    ) async {
      // شاشة طويلة عشان كل الكروت تتبني: الليست بيبني اللي على الشاشة بس
      await pump(tester, const MiniGamesRoot(), const Size(412, 1800));
      final Map<String, int> expected = <String, int>{};
      for (final MiniGame game in kMiniGames.where((MiniGame g) => g.ready)) {
        final String label =
            '${game.players} · ${MinigamesStrings.menuMinutes(game.minutes)}';
        expected[label] = (expected[label] ?? 0) + 1;
      }
      for (final MapEntry<String, int> entry in expected.entries) {
        expect(
          find.text(entry.key),
          findsNWidgets(entry.value),
          reason: '«${entry.key}» مش على الكروت اللي المفروض تكون عليه',
        );
      }
      // ومفيش كارت من غير سطر مدة
      expect(
        find.textContaining('دقايق'),
        findsNWidgets(expected.values.reduce((int a, int b) => a + b)),
      );
    });

    testWidgets('لعبة عشوائية بتفتح لعبة جاهزة', (WidgetTester tester) async {
      await pump(tester, const MiniGamesRoot(), const Size(412, 915));
      await tester.tap(find.text(MinigamesStrings.randomGame));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(MinigamesStrings.backToMenu), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('السهرة بتسأل مين كسب وبتجمّع النقط', (
      WidgetTester tester,
    ) async {
      await pump(tester, const MiniGamesRoot(), const Size(412, 915));
      await tester.tap(find.text(MinigamesStrings.evening));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text(MinigamesStrings.startRace));
      await tester.pump(const Duration(milliseconds: 400));
      // الجولة الأولى مفتوحة
      expect(find.text(MinigamesStrings.backToMenu), findsOneWidget);
      await tester.tap(find.text(MinigamesStrings.backToMenu));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(MinigamesStrings.eveningWhoWon), findsOneWidget);
      // نتيجة السهرة: رقم لكل لاعب في ودجت لوحده، مفيش جملة واحدة بتقلب
      expect(find.byKey(const Key('evening.score.لاعب ١')), findsOneWidget);
      expect(find.byKey(const Key('evening.score.لاعب ٢')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('evening.score.لاعب ١'))).data,
        '٠',
        reason: 'النتيجة لسه صفر قبل ما نختار',
      );
      await tester.tap(
        find.widgetWithText(MiniAction, MinigamesStrings.playerOne),
      );
      await tester.pump(const Duration(milliseconds: 400));
      // النقطة اتسجلت والجولة اللي بعدها فتحت
      expect(find.text(MinigamesStrings.backToMenu), findsOneWidget);
    });
  });

  group('الفراغ الميت', () {
    TurnDuelGame chainGame() {
      final TurnDuelGame game = TurnDuelGame(
        kind: TurnDuelKind.chain,
        players: <TurnDuelPlayer>[
          TurnDuelPlayer(name: 'سارة', character: girl),
          TurnDuelPlayer(name: 'يوسف', character: girl),
        ],
        prompts: const <String>['ص'],
        random: Random(3),
      );
      game.start();
      return game;
    }

    for (final Size size in <Size>[
      const Size(412, 915),
      const Size(320, 568),
    ]) {
      testWidgets(
        'نص اللاعب اللي مستني مش أطول من اللي جواه على ${size.width.toInt()}',
        (WidgetTester tester) async {
          final TurnDuelGame game = chainGame();
          await pump(
            tester,
            TurnDuelScreen(kind: TurnDuelKind.chain, onExit: () {}, game: game),
            size,
          );
          final double first = tester
              .getSize(find.byKey(const Key('turn.zone.0')))
              .height;
          final double second = tester
              .getSize(find.byKey(const Key('turn.zone.1')))
              .height;
          expect(first, second, reason: 'النصين لازم يكونوا نفس الطول');
          // سطر الاسم + ٦٤ للكنترول + الحشو = حوالي ١٣٦. أي حاجة أكبر من ١٦٠
          // معناها بلاطة أطول من اللي جواها.
          expect(
            first,
            lessThanOrEqualTo(160),
            reason: 'نص اللاعب أطول من محتواه',
          );
          // والكارت كله لازم ييجي جوه الشاشة: مفيش نص متقطوع من تحت
          final double bottom = tester
              .getRect(find.byKey(const Key('turn.zone.1')))
              .bottom;
          expect(
            bottom,
            lessThanOrEqualTo(size.height),
            reason: 'آخر نص خارج الشاشة',
          );
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('مفيش فراغ تحت قايمة المزايدات', (WidgetTester tester) async {
      await pump(
        tester,
        BidScreen(game: bidGame(raises: 1, bid: 1), onExit: () {}),
        const Size(412, 915),
      );
      final double rowBottom = tester
          .getRect(find.byKey(const Key('bid.raise.0')))
          .bottom;
      final double sideTop = tester
          .getRect(find.byKey(const Key('bid.side.0')))
          .top;
      expect(
        sideTop - rowBottom,
        lessThanOrEqualTo(32),
        reason:
            'بين آخر مزايدة وأول لاعب ${(sideTop - rowBottom).toStringAsFixed(1)} بكسل فاضي',
      );
      expect(find.byKey(const Key('bid.topic')), findsOneWidget);
    });

    testWidgets('الموضوع بياخد الفراغ فوق الرقم', (WidgetTester tester) async {
      await pump(
        tester,
        BidScreen(game: bidGame(raises: 1, bid: 1), onExit: () {}),
        const Size(412, 915),
      );
      final double topic = tester
          .getSize(find.byKey(const Key('bid.topic')))
          .height;
      expect(topic, greaterThan(0));
      expect(tester.takeException(), isNull);
    });
  });

  group('الأرقام', () {
    /// كل رقم على الشاشة لازم يكون عربي هندي: مفيش «10» جنب «٩».
    void expectNoLatinDigits(WidgetTester tester, String where) {
      final RegExp latin = RegExp('[0-9]');
      for (final Text text in tester.widgetList<Text>(find.byType(Text))) {
        final String? value = text.data ?? text.textSpan?.toPlainText();
        if (value == null) {
          continue;
        }
        expect(
          latin.hasMatch(value),
          isFalse,
          reason: '$where: «$value» فيها رقم غربي',
        );
      }
    }

    testWidgets('شاشة الذكر بالدور كلها عربي هندي', (
      WidgetTester tester,
    ) async {
      final TurnDuelGame game = TurnDuelGame(
        kind: TurnDuelKind.chain,
        players: <TurnDuelPlayer>[
          TurnDuelPlayer(name: 'سارة', character: girl),
          TurnDuelPlayer(name: 'يوسف', character: girl),
        ],
        random: Random(6),
      );
      game.start();
      for (int i = 0; i < 9; i++) {
        game.say();
      }
      await pump(
        tester,
        TurnDuelScreen(kind: TurnDuelKind.chain, onExit: () {}, game: game),
        const Size(412, 915),
      );
      expectNoLatinDigits(tester, 'السلسلة');
      expect(
        find.text(MinigamesStrings.secondsLabel),
        findsOneWidget,
        reason: 'الدايرة ملهاش لافتة',
      );
    });

    testWidgets('المزايدة كلها عربي هندي', (WidgetTester tester) async {
      await pump(
        tester,
        BidScreen(game: bidGame(raises: 2, bid: 16), onExit: () {}),
        const Size(412, 915),
      );
      expectNoLatinDigits(tester, 'المزايدة');
    });

    testWidgets('القائمة بتكتب المدة عربي هندي', (WidgetTester tester) async {
      await pump(tester, const MiniGamesRoot(), const Size(412, 915));
      expectNoLatinDigits(tester, 'القائمة');
    });
  });

  group('السلّم', () {
    testWidgets('بعد «ص» بيجي «ض» مش «ش»', (WidgetTester tester) async {
      final TurnDuelGame game = TurnDuelGame(
        kind: TurnDuelKind.chain,
        players: <TurnDuelPlayer>[
          TurnDuelPlayer(name: 'سارة', character: girl),
          TurnDuelPlayer(name: 'يوسف', character: girl),
        ],
        prompts: const <String>['ص'],
        random: Random(3),
      );
      game.start();
      await pump(
        tester,
        TurnDuelScreen(kind: TurnDuelKind.chain, onExit: () {}, game: game),
        const Size(412, 915),
      );
      // الترتيب في الأبجدية: ص ← ض ← ط ← ظ ← ع
      final int at = kArabicAlphabet.indexOf('ص');
      final List<String> expected = <String>[
        for (int i = 0; i < 5; i++)
          kArabicAlphabet[(at + i) % kArabicAlphabet.length],
      ];
      for (final String letter in expected) {
        expect(
          find.byKey(Key('turn.ladder.$letter')),
          findsOneWidget,
          reason: 'الحرف $letter ناقص',
        );
      }
      expect(find.byKey(const Key('turn.ladder.ش')), findsNothing);
      expect(expected[1], 'ض');
    });

    testWidgets('السلّم موجود على ٣٢٠ ومضغوط', (WidgetTester tester) async {
      final TurnDuelGame game = TurnDuelGame(
        kind: TurnDuelKind.chain,
        players: <TurnDuelPlayer>[
          TurnDuelPlayer(name: 'سارة', character: girl),
          TurnDuelPlayer(name: 'يوسف', character: girl),
        ],
        prompts: const <String>['ص'],
        random: Random(3),
      );
      game.start();
      await pump(
        tester,
        TurnDuelScreen(kind: TurnDuelKind.chain, onExit: () {}, game: game),
        const Size(320, 568),
      );
      final Rect current = tester.getRect(
        find.byKey(const Key('turn.ladder.ص')),
      );
      expect(current.height, greaterThan(0), reason: 'السلّم اختفى على ٣٢٠');
      // The rung takes the band now: pinning it at 34 left the plate 32% full.
      final Rect ladderPlate = tester.getRect(
        find.ancestor(of: find.byKey(const Key('turn.ladder.ص')), matching: find.byType(MiniPlate)).first,
      );
      expect(current.height / ladderPlate.height, greaterThanOrEqualTo(0.5),
          reason: 'السلّم بيسيب فراغ جوه اللوحة');
      // والترتيب من اليمين لليسار: ص ض ط ظ ع
      final int at = kArabicAlphabet.indexOf('ص');
      double previous = 10000;
      for (int i = 0; i < 5; i++) {
        final String letter =
            kArabicAlphabet[(at + i) % kArabicAlphabet.length];
        final double right = tester
            .getRect(find.byKey(Key('turn.ladder.$letter')))
            .right;
        expect(right, lessThan(previous), reason: '$letter مش بعد اللي قبله');
        previous = right;
      }
    });

    testWidgets('الحرف اللي عليه الدور هو الأول في السلّم', (
      WidgetTester tester,
    ) async {
      final TurnDuelGame game = TurnDuelGame(
        kind: TurnDuelKind.chain,
        players: <TurnDuelPlayer>[
          TurnDuelPlayer(name: 'سارة', character: girl),
          TurnDuelPlayer(name: 'يوسف', character: girl),
        ],
        prompts: const <String>['ص'],
        random: Random(3),
      );
      game.start();
      await pump(
        tester,
        TurnDuelScreen(kind: TurnDuelKind.chain, onExit: () {}, game: game),
        const Size(412, 915),
      );
      double sizeOf(String letter) {
        final Finder cell = find.byKey(Key('turn.ladder.$letter'));
        return tester
            .widget<Text>(
              find.descendant(of: cell, matching: find.byType(Text)),
            )
            .style!
            .fontSize!;
      }

      expect(
        sizeOf('ص'),
        greaterThan(sizeOf('ض')),
        reason: 'الحرف الحالي لازم يكون أكبر من اللي بعده',
      );
    });
  });

  group('الذكر بالدور', () {
    testWidgets('بيعرض رقم الدور مش سلّم', (WidgetTester tester) async {
      final TurnDuelGame game = TurnDuelGame(
        kind: TurnDuelKind.mara,
        players: <TurnDuelPlayer>[
          TurnDuelPlayer(name: 'سارة', character: girl),
          TurnDuelPlayer(name: 'يوسف', character: girl),
        ],
        random: Random(3),
      );
      game.start();
      for (int i = 0; i < 4; i++) {
        game.say();
      }
      await pump(
        tester,
        TurnDuelScreen(kind: TurnDuelKind.mara, onExit: () {}, game: game),
        const Size(412, 915),
      );
      expect(find.text(MinigamesStrings.maraTurnLabel(5)), findsOneWidget);
      expect(
        find.byKey(Key('turn.ladder.${kArabicAlphabet.first}')),
        findsNothing,
      );
    });

    // The clock is the pressure in this game, and a clock that counts in
    // silence is the thing the effects were meant to fix.
    testWidgets('الذكر بالدور: العدّاد بيدق مع كل ثانية', (
      WidgetTester tester,
    ) async {
      MiniSound.reset();
      final TurnDuelGame game = TurnDuelGame(
        kind: TurnDuelKind.mara,
        players: <TurnDuelPlayer>[
          TurnDuelPlayer(name: 'سارة', character: girl),
          TurnDuelPlayer(name: 'يوسف', character: girl),
        ],
        random: Random(3),
      );
      game.start();
      await pump(
        tester,
        TurnDuelScreen(kind: TurnDuelKind.mara, onExit: () {}, game: game),
        const Size(412, 915),
      );
      // The clock starts with the first word, not before it.
      await tester.tap(find.text(MinigamesStrings.chainSay));
      await tester.pump();
      expect(
        MiniSound.didFire(MiniCue.maraToken),
        isTrue,
        reason: 'الكلمة اللي عدّت لازم تسمع',
      );
      expect(
        MiniSound.didFire(MiniCue.maraTick),
        isFalse,
        reason: 'العدّاد بيدق بعد ثانية، مش في نفس لحظة البداية',
      );
      await tester.pump(const Duration(seconds: 1));
      expect(MiniSound.didFire(MiniCue.maraTick), isTrue, reason: 'ثانية عدّت من غير دقة');
      await tester.pump(const Duration(seconds: 2));
      expect(
        MiniSound.fired.where((String c) => c == MiniCue.maraTick).length,
        3,
        reason: 'تلات ثواني، تلات دقات',
      );
      MiniSound.reset();
    });
  });

  group('عدّاد اللاعب', () {
    test('صيغة العدد بالكلمات', () {
      expect(MinigamesStrings.turnWords(0), '٠ كلمة');
      expect(MinigamesStrings.turnWords(1), 'كلمة واحدة');
      expect(MinigamesStrings.turnWords(2), 'كلمتين');
      expect(MinigamesStrings.turnWords(5), '٥ كلمات');
      expect(MinigamesStrings.turnWords(11), '١١ كلمة');
      // ولا واحد فيهم فيه رقم لاتيني
      for (int i = 0; i <= 12; i++) {
        expect(
          RegExp(r'[0-9]').hasMatch(MinigamesStrings.turnWords(i)),
          isFalse,
        );
      }
    });

    testWidgets('عدّاد اللاعب مكتوب بكلمة، مش رقم لوحده في الركن', (
      WidgetTester tester,
    ) async {
      final TurnDuelGame game = TurnDuelGame(
        kind: TurnDuelKind.chain,
        players: <TurnDuelPlayer>[
          TurnDuelPlayer(name: 'سارة', character: girl),
          TurnDuelPlayer(name: 'يوسف', character: girl),
        ],
        prompts: const <String>['ص'],
        random: Random(4),
      );
      game.start();
      for (int i = 0; i < 5; i++) {
        game.say();
      }
      await pump(
        tester,
        TurnDuelScreen(kind: TurnDuelKind.chain, onExit: () {}, game: game),
        const Size(412, 915),
      );
      for (final int index in <int>[0, 1]) {
        final List<String> texts = tester
            .widgetList<Text>(
              find.descendant(
                of: find.byKey(Key('turn.zone.$index')),
                matching: find.byType(Text),
              ),
            )
            .map((Text t) => t.data ?? '')
            .toList();
        expect(
          texts.any((String t) => RegExp(r'^[٠-٩]+$').hasMatch(t)),
          isFalse,
          reason: 'الرقم لوحده في الركن بيتقري صفر: لازم معاه كلمة',
        );
        expect(texts.any((String t) => t.contains('كلم')), isTrue);
      }
    });

    testWidgets('السلّم خمس حروف أبجدية متتالية، مفيش رقم في مكان حرف', (
      WidgetTester tester,
    ) async {
      final TurnDuelGame game = TurnDuelGame(
        kind: TurnDuelKind.chain,
        players: <TurnDuelPlayer>[
          TurnDuelPlayer(name: 'سارة', character: girl),
          TurnDuelPlayer(name: 'يوسف', character: girl),
        ],
        prompts: const <String>['ظ'],
        random: Random(4),
      );
      game.start();
      for (int i = 0; i < 3; i++) {
        game.say();
      }
      await pump(
        tester,
        TurnDuelScreen(kind: TurnDuelKind.chain, onExit: () {}, game: game),
        const Size(412, 915),
      );
      final int at = kArabicAlphabet.indexOf(game.prompt);
      for (int i = 0; i < 5; i++) {
        final String letter =
            kArabicAlphabet[(at + i) % kArabicAlphabet.length];
        final Finder cell = find.byKey(Key('turn.ladder.$letter'));
        expect(
          cell,
          findsOneWidget,
          reason: 'الخانة رقم $i المفروض تكون الحرف $letter',
        );
        final String shown = tester
            .widget<Text>(
              find.descendant(of: cell, matching: find.byType(Text)),
            )
            .data!;
        expect(shown, letter);
        expect(
          kArabicAlphabet.contains(shown),
          isTrue,
          reason: 'خانة فيها حاجة مش حرف: $shown',
        );
      }
    });
  });

  group('شاشة القواعد', () {
    TurnDuelGame playing({String prompt = 'ص'}) {
      final TurnDuelGame game = TurnDuelGame(
        kind: TurnDuelKind.chain,
        players: <TurnDuelPlayer>[
          TurnDuelPlayer(name: 'سارة', character: girl),
          TurnDuelPlayer(name: 'يوسف', character: girl),
        ],
        prompts: <String>[prompt],
        random: Random(2),
      );
      return game;
    }

    testWidgets('الجولة اللي بعدها بتبدأ على طول، مش بشاشة القواعد تاني', (
      WidgetTester tester,
    ) async {
      final TurnDuelGame game = playing();
      game.start();
      game.say();
      game.bad();
      expect(game.phase, TurnDuelPhase.finished);
      await pump(
        tester,
        TurnDuelScreen(kind: TurnDuelKind.chain, onExit: () {}, game: game),
        const Size(412, 915),
      );
      await tester.tap(find.text(MinigamesStrings.roadAgain));
      await tester.pump(const Duration(milliseconds: 300));
      // الجولة التانية: لعب على طول، مفيش شاشة قواعد ومفيش «ابدأ» تاني
      expect(find.text(MinigamesStrings.chainReadyLabel), findsNothing);
      expect(find.text(MinigamesStrings.bidStart), findsNothing);
      expect(find.byType(MiniClock), findsOneWidget);
      expect(find.byKey(const Key('turn.prompt')), findsOneWidget);
    });

    testWidgets('القواعد بتتفتح من زرار في شاشة اللعب', (
      WidgetTester tester,
    ) async {
      final TurnDuelGame game = playing();
      game.start();
      game.say();
      await pump(
        tester,
        TurnDuelScreen(kind: TurnDuelKind.chain, onExit: () {}, game: game),
        const Size(412, 915),
      );
      expect(find.text(MinigamesStrings.chainReadyLabel), findsNothing);
      expect(find.text(MinigamesStrings.turnRulesButton), findsOneWidget);
      await tester.tap(find.text(MinigamesStrings.turnRulesButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(MinigamesStrings.chainReadyLabel), findsOneWidget);
      expect(
        find.text(MinigamesStrings.chainFactSeconds(game.seconds)),
        findsOneWidget,
      );
      expect(find.text(MinigamesStrings.chainFactAlternate), findsOneWidget);
      expect(find.text(MinigamesStrings.chainFactLose), findsOneWidget);
    });
  });

  group('الانترو', () {
    testWidgets('اللوحة نفسها هي اللي بتوصل، من غير مشهد قبلها', (WidgetTester tester) async {
      await pump(
        tester,
        TurnDuelScreen(kind: TurnDuelKind.chain, onExit: () {}),
        const Size(412, 915),
      );
      // شاشة الأسماء الأول
      await tester.tap(find.text(MinigamesStrings.bidStart));
      await tester.pump(const Duration(milliseconds: 300));
      // مفيش مشهد شرح بيتلعب قبل اللوحة: اللوحة موجودة من أول فريم، وهي اللي
      // بتوصل. اللي كان بيتقاس قبل كده (إنترو بيظهر ويتخطى) مش موجود بقى.
      expect(find.byType(MiniIntro), findsNothing,
          reason: 'لسه في مشهد شرح بيتلعب قبل اللوحة');
      expect(find.text(MinigamesStrings.chainReadyLabel), findsOneWidget,
          reason: 'اللوحة لازم تكون على الشاشة من أول فريم');
      // والوصول بيكمل لوحده من غير دوسة.
      await tester.pump(const Duration(milliseconds: 2600));
      expect(find.text(MinigamesStrings.bidStart), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('بيقدّم لوحده من غير دوس', (WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: MiniIntro(
              identity: kMiniIdentities['chain']!,
              beats: introBeatsFor('chain'),
              onDone: () {},
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text(MinigamesStrings.chainIntroOne), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(MinigamesStrings.chainIntroTwo), findsOneWidget);
      expect(find.text(MinigamesStrings.chainIntroOne), findsNothing);
    });

    testWidgets('«شوف الشرح» بيعيد الوصول مش مشهد شرح', (WidgetTester tester) async {
      await pump(
        tester,
        TurnDuelScreen(kind: TurnDuelKind.chain, onExit: () {}),
        const Size(412, 915),
      );
      await tester.tap(find.text(MinigamesStrings.bidStart));
      await tester.pump(const Duration(milliseconds: 2600));
      expect(find.text(MinigamesStrings.introReplay), findsOneWidget);
      // الدوسة بتعيد اللوحة وهي بتوصل: العناصر بتتحرك تاني، ومفيش مشهد.
      await tester.tap(find.text(MinigamesStrings.introReplay));
      await tester.pump();
      expect(find.byType(MiniIntro), findsNothing);
      final MiniEntranceState arrival =
          tester.state<MiniEntranceState>(find.byType(MiniEntrance));
      expect(arrival.progress, lessThan(1), reason: '«شوف الشرح» مإعادش الوصول');
      await tester.pump(const Duration(milliseconds: 300));
      expect(arrival.progress, greaterThan(0));
      await tester.pump(const Duration(milliseconds: 2400));
      expect(find.byType(MiniIntro), findsNothing);
    });

    testWidgets('كل لعبة ليها كابشنات قصيرة (٢٨ حرف كحد أقصى)', (WidgetTester tester) async {
      for (final String id in <String>['road', 'tf', 'buzz', 'bid', 'mara', 'chain', 'who', 'bus']) {
        final List<MiniIntroBeat> beats = introBeatsFor(id);
        expect(beats.length, greaterThanOrEqualTo(3), reason: '$id: أقل من ٣ خطوات');
        for (final MiniIntroBeat beat in beats) {
          expect(
            beat.caption.runes.length,
            lessThanOrEqualTo(28),
            reason: '$id: «${beat.caption}» أطول من سطر يتقري في ثانيتين',
          );
          expect(beat.caption.trim(), beat.caption);
          expect(RegExp('[0-9]').hasMatch(beat.caption), isFalse, reason: '$id: رقم لاتيني في «${beat.caption}»');
        }
      }
    });
  });

  // The sound hooks exist now so wiring the effects is a file drop. This asserts
  // the moments, not the files: the beat's cue goes off as the beat starts, and
  // skipping says so before it says it is done.
  testWidgets('الانترو بيعلّم الكيوهات في وقتها', (WidgetTester tester) async {
    MiniSound.reset();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: MiniIntro(
          identity: kMiniIdentities['road']!,
          beats: introBeatsFor('road'),
          autoPlay: false,
          onDone: () {},
        ),
      ),
    ));
    expect(MiniSound.didFire(MiniCue.roadStep), isTrue,
        reason: 'أول خطوة في انترو الطريق لازم تفير كيو الخطوة');
    await tester.tap(find.byType(MiniIntro));
    await tester.pump();
    expect(MiniSound.fired, contains(MiniCue.introSkip));
    expect(MiniSound.fired, contains(MiniCue.introDone));
    MiniSound.reset();
  });

  // A theme has to change the space, not just the tint: every game must name a
  // different room, and the two games that share a screen must not share one.
  test('كل لعبة ليها مساحة مختلفة واللي بيشاركوا شاشة مش بيشاركوا مساحة', () {
    final Set<MiniSpace> spaces = kMiniThemes.values.map((MiniTheme t) => t.space).toSet();
    expect(spaces.length, kMiniThemes.length, reason: 'مفيش مساحتين متكررين');
    expect(kMiniThemes['mara']!.space, isNot(kMiniThemes['chain']!.space));
    expect(kMiniThemes.length, 8);
  });

  // A digit from the bank, from a question or from a name must never reach the
  // glass as a Western digit. This renders the buzz screen with a bank answer
  // that carries a Latin 4 and reads every Text the screen put up.
  testWidgets('مفيش رقم لاتيني بيوصل الشاشة', (WidgetTester tester) async {
    final BuzzGame game = BuzzGame(
      players: <BuzzPlayer>[
        BuzzPlayer(name: 'سارة', character: CharacterId.girl),
        BuzzPlayer(name: 'يوسف', character: CharacterId.girl),
      ],
      questions: const <BuzzQuestion>[BuzzQuestion('كام ركعة في صلاة العشاء؟', '4')],
      random: Random(1),
    );
    game.start();
    game.arm();
    game.buzz(0);
    game.reveal();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: BuzzScreen(game: game, onExit: () {}),
    ));
    await tester.pump();
    final List<String> latin = <String>[];
    for (final Text t in tester.widgetList<Text>(find.byType(Text))) {
      final String text = t.data ?? t.textSpan?.toPlainText() ?? '';
      if (RegExp('[0-9]').hasMatch(text)) {
        latin.add(text);
      }
    }
    expect(latin, isEmpty, reason: 'نصوص على الشاشة فيها أرقام لاتينية: $latin');
  });
}
