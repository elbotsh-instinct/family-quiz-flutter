import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_harness.dart';
import '../quiz/quiz_frame.dart';

/// Who handed the overflowing box its constraint.
///
/// Flutter's own error names the widget that overflowed. It does not name the
/// parent that gave it the box it could not fit in, and that parent is the whole
/// question for the 2.0 fix: a valve belongs above the box that is squeezed, not
/// above the one that squeezed it.
///
/// So this finds every vertical RenderFlex whose children do not fit the height
/// it was given - the overflow, measured rather than read off an error - and
/// prints, for each, the path from the root down to it with every ancestor's
/// constraints and size. The line above the offender is the answer.
void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
  });

  TurnDuelGame newGame(TurnDuelKind kind, {List<String>? prompts}) => TurnDuelGame(
        kind: kind,
        prompts: prompts,
        random: Random(1),
        players: <TurnDuelPlayer>[
          TurnDuelPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
          TurnDuelPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
        ],
      );

  String box(RenderObject r) {
    final String size = r is RenderBox && r.hasSize
        ? '${r.size.width.toStringAsFixed(1)}x${r.size.height.toStringAsFixed(1)}'
        : 'no size';
    final String c = r is RenderBox && r.hasSize ? r.constraints.toString() : '';
    return '${r.runtimeType} [$size] $c';
  }

  /// A vertical flex whose children add up to more than the height it has.
  bool overflows(RenderObject r) {
    if (r is! RenderFlex || r.direction != Axis.vertical) {
      return false;
    }
    if (!r.hasSize) {
      return false;
    }
    double sum = 0;
    RenderBox? child = r.firstChild;
    while (child != null) {
      if (child.hasSize) {
        sum += child.size.height;
      }
      child = r.childAfter(child);
    }
    return sum > r.size.height + 0.5;
  }

  Future<void> diagnose(WidgetTester tester, Size size, TurnDuelKind kind, String prompts,
      {bool play = true}) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await useViewport(tester, size);
    final TurnDuelGame game = newGame(kind, prompts: <String>[prompts]);
    if (play) {
      game.start();
      game.say();
      game.say();
    }
    await tester.pumpWidget(quizFrame(
      TurnDuelScreen(kind: kind, game: game, onExit: () {}),
      state: state,
    ));
    await tester.pumpAndSettle();
    tester.takeException();

    final String where = '${kind.name} ${play ? 'in play' : 'ready'} at 2.0 on '
        '${size.width.toStringAsFixed(0)}x${size.height.toStringAsFixed(0)}';
    final List<RenderObject> found = <RenderObject>[
      for (final RenderObject r in tester.allRenderObjects)
        if (overflows(r)) r,
    ];
    // ignore: avoid_print
    print('DIAG $where: ${found.length} overflowing flex(es)');
    for (final RenderObject offender in found) {
      final List<RenderObject> path = <RenderObject>[];
      RenderObject? node = offender;
      while (node != null) {
        path.add(node);
        node = node.parent;
      }
      // ignore: avoid_print
      print('DIAG $where: path root -> offender (${path.length} deep)');
      final List<RenderObject> near = path.reversed.toList();
      final int from = near.length > 9 ? near.length - 9 : 0;
      for (final RenderObject r in near.sublist(from)) {
        // ignore: avoid_print
        print('DIAG   ${box(r)}');
      }
      if (offender is RenderFlex) {
        RenderBox? child = offender.firstChild;
        int i = 0;
        while (child != null) {
          // ignore: avoid_print
          print('DIAG     child $i: ${box(child)}');
          i++;
          child = offender.childAfter(child);
        }
      }
    }
  }

  testWidgets('chain 412x915 in play', (WidgetTester tester) async {
    await diagnose(tester, const Size(412, 915), TurnDuelKind.chain, 'ب');
  });

  testWidgets('mara 412x915 in play', (WidgetTester tester) async {
    await diagnose(tester, const Size(412, 915), TurnDuelKind.mara, 'حاجات في المطبخ');
  });

  testWidgets('mara 320x568 ready', (WidgetTester tester) async {
    await diagnose(tester, const Size(320, 568), TurnDuelKind.mara, 'حاجات في المطبخ', play: false);
  });

  testWidgets('chain 320x568 in play', (WidgetTester tester) async {
    await diagnose(tester, const Size(320, 568), TurnDuelKind.chain, 'ب');
  });
}
