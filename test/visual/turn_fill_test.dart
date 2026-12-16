@Tags(<String>['golden'])
library;

import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_screen.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/quiz/quiz_frame.dart';
import '../support/frame_assertions.dart';
import '../support/test_harness.dart';

/// The fill measurement on the two turn games at 412x915, in play.
///
/// These are the screens the longest-band scan passed while a third of them was
/// empty: chain's longest single band is 119 px of 915 (13.0%), under the 15%
/// limit, and the screen carries five bands of nothing. The mask here comes from
/// the tree: the band the play screen was given, with the plate frames left out
/// of the ink, so a stack of empty plates cannot read as a full screen and a
/// border cannot read as a filled row.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  TurnDuelGame newGame(TurnDuelKind kind, {List<String>? prompts}) {
    return TurnDuelGame(
      kind: kind,
      prompts: prompts,
      random: Random(1),
      players: <TurnDuelPlayer>[
        TurnDuelPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
        TurnDuelPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
      ],
    );
  }

  Future<void> measure(WidgetTester tester, TurnDuelKind kind, TurnDuelGame game) async {
    final Widget frame = quizFrame(
      TurnDuelScreen(kind: kind, game: game, onExit: () {}),
      state: state,
    );
    await pumpForScan(tester, frame);
    final Finder scan = find.byKey(frameScanKey);
    final Offset origin = tester.getTopLeft(scan);
    final Rect band = tester.getRect(find.byKey(const Key('turn.play.band'))).shift(-origin);
    final List<Rect> plates = <Rect>[
      for (final Element e in find.byType(MiniPlate).evaluate())
        tester.getRect(find.byWidget(e.widget)).shift(-origin),
    ];
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/turn_fill_${kind.name}.png'),
    );
    await expectFrameFill(
      tester,
      region: band,
      exclude: plateBorders(plates),
      what: '${kind.name} in play 412x915',
    );
  }

  testWidgets('chain in play fills the frame', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final TurnDuelGame game = newGame(TurnDuelKind.chain, prompts: const <String>['ب'])..start();
    game.say();
    game.say();
    await measure(tester, TurnDuelKind.chain, game);
  });

  testWidgets('mara in play fills the frame', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    final TurnDuelGame game = newGame(
      TurnDuelKind.mara,
      prompts: const <String>['حاجات في المطبخ'],
    )..start();
    game.say();
    game.say();
    await measure(tester, TurnDuelKind.mara, game);
  });
}
