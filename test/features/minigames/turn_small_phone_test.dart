import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/content/minigame_content.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_screen.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// The chain on the smallest phone the family uses.
///
/// The play area at 320x568 is 516 dp tall and holds five blocks: the clock row,
/// the letter card, the ladder, the count row and two player halves. It did not
/// fit: the letter's floor and the halves' 1.3x cap together were taller than
/// the phone, the ladder was squeezed out of the layout, and the whole column
/// overflowed by 48 dp with the yellow-and-black stripes over the far player's
/// half. Nothing caught it, because the other tests check the card and the
/// fourth option rather than the ladder at this size.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
  });

  Future<void> pumpChain(WidgetTester tester, Size size) async {
    final TurnDuelGame game = TurnDuelGame(
      kind: TurnDuelKind.chain,
      players: <TurnDuelPlayer>[
        TurnDuelPlayer(name: 'سارة', character: CharacterId.girl),
        TurnDuelPlayer(name: 'يوسف', character: CharacterId.girl),
      ],
      prompts: const <String>['ص'],
      random: Random(3),
    );
    game.start();
    await useViewport(tester, size);
    await tester.pumpWidget(quizFrame(
      TurnDuelScreen(kind: TurnDuelKind.chain, game: game, onExit: () {}),
      state: state,
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('اللعبة كاملة على ٣٢٠x٥٦٨: مفيش قص، والسلّم موجود ومقيس', (WidgetTester tester) async {
    await pumpChain(tester, const Size(320, 568));

    // The defect itself: the play column was taller than the phone.
    expect(tester.takeException(), isNull,
        reason: 'العمود طلع بره الشاشة على ٣٢٠');

    // The ladder is the block that got squeezed out, so it is the one to measure.
    final Finder rung = find.byKey(const Key('turn.ladder.ص'));
    expect(rung, findsOneWidget, reason: 'السلّم مش موجود على ٣٢٠');
    final Rect ladder = tester.getRect(rung);
    expect(ladder.height, greaterThan(0), reason: 'السلّم ارتفاعه صفر');
    // The rung used to be pinned at 34 while the plate around it kept the whole
    // band, and that is what left the ladder plate 32% full on this phone. It
    // now takes the band, so what is asserted is the fill the plate ends up
    // with, not a compression that produced the void.
    final Rect ladderPlate = tester.getRect(
      find.ancestor(of: rung, matching: find.byType(MiniPlate)).first,
    );
    expect(ladder.height / ladderPlate.height, greaterThanOrEqualTo(0.5),
        reason: 'السلّم بيسيب فراغ جوه اللوحة');

    // Laid out inside the phone, not clipped off the bottom of it.
    expect(ladder.top, greaterThanOrEqualTo(0));
    expect(ladder.bottom, lessThanOrEqualTo(568));

    // And the letter it belongs to is still on the screen and readable.
    final Rect glyph = tester.getRect(find.byKey(const Key('turn.prompt')).first);
    expect(glyph.height, greaterThanOrEqualTo(48),
        reason: 'الحرف صغر لدرجة إنه مش مقروء');
    expect(glyph.bottom, lessThanOrEqualTo(568));

    // Every rung is there, in reading order, and none of them is cut off.
    final int at = kArabicAlphabet.indexOf('ص');
    double previous = 10000;
    for (int i = 0; i < 5; i++) {
      final String letter = kArabicAlphabet[(at + i) % kArabicAlphabet.length];
      final Rect r = tester.getRect(find.byKey(Key('turn.ladder.$letter')));
      expect(r.width, greaterThan(0), reason: '$letter عرضه صفر');
      expect(r.right, lessThan(previous), reason: '$letter مش بعد اللي قبله');
      previous = r.right;
    }
  });

  testWidgets('وأكبر من كده ما بيتغيرش: ٤١٢ لسه ١٨٤', (WidgetTester tester) async {
    await pumpChain(tester, const Size(412, 915));
    expect(tester.takeException(), isNull);
    final Rect glyph = tester.getRect(find.byKey(const Key('turn.prompt')).first);
    expect(glyph.height, closeTo(184, 4),
        reason: 'الحرف على ٤١٢ اتغيّر مع إصلاح ٣٢٠');
    final Rect ladder = tester.getRect(find.byKey(const Key('turn.ladder.ص')));
    expect(ladder.height, greaterThan(40));
  });
}
