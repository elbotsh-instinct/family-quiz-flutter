@Tags(<String>['audit'])
library;

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:family_quiz/app/app.dart';
import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/routes.dart';
import 'package:family_quiz/core/bank/bank_loader.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/character_screen.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_end_screen.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_start_screen.dart';
import 'package:family_quiz/features/minigames/bid/bid_game.dart';
import 'package:family_quiz/features/minigames/bid/bid_screen.dart';
import 'package:family_quiz/features/minigames/bus/bus_game.dart';
import 'package:family_quiz/features/minigames/bus/bus_screen.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_game.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_screen.dart';
import 'package:family_quiz/features/minigames/intro/mini_explain_page.dart';
import 'package:family_quiz/features/minigames/minigames_root.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/road/road_game.dart';
import 'package:family_quiz/features/minigames/road/road_screen.dart';
import 'package:family_quiz/features/minigames/tf/tf_game.dart';
import 'package:family_quiz/features/minigames/tf/tf_screen.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_screen.dart';
import 'package:family_quiz/features/minigames/who/who_game.dart';
import 'package:family_quiz/features/minigames/who/who_screen.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/screens/quiz_board_screen.dart';
import 'package:family_quiz/features/quiz/screens/quiz_question_screen.dart';
import 'package:family_quiz/features/quiz/screens/quiz_result_screen.dart';
import 'package:family_quiz/features/quiz/screens/quiz_setup_screen.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_exit_guard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/minigames/road_pinned_bank.dart';
import '../support/audit_capture.dart';
import '../support/test_harness.dart';

/// The BEFORE set for the Phase 2 audit: every surface at every size, measured.
///
/// Run it deliberately:
///
///     flutter test --run-skipped -t audit test/visual/audit_capture_test.dart
///
/// It writes PNGs and `index.json` under `build/audit/before/`, which is
/// git-ignored. Nothing here asserts: the document reads the index.
class _Surface {
  const _Surface(this.id, this.title, this.build, {this.note, this.prepare});

  final String id;
  final String title;
  final Future<Widget> Function() build;
  final String? note;

  /// The tap that opens a sheet or a dialog, run against the real tree.
  final Future<void> Function(WidgetTester tester)? prepare;
}

void main() {
  late AppState state;
  late QuestionBank bank;
  late MillionaireBank millionaireBank;
  late QuestionBank roadBank;

  setUpAll(() async {
    state = await prepareTestApp();
    bank = state.bank!;
    millionaireBank = MillionaireBank.parse(File(kMillionaireBankAsset).readAsStringSync());
    roadBank = await BankLoader.load(StringBankSource(roadPinnedBankJson(), label: 'road-pinned'));
    // A decode is real async work a widget test's fake clock never finishes.
    await CharacterAtlasCache.instance.preload(CharacterId.everyone);
  });

  QuizGame boardGame() => QuizGame(bank: bank, seed: 7)..startGame();

  QuizGame questionGame({bool reveal = false, bool challenge = false}) {
    final QuizGame game = boardGame();
    final int category = game.categories.indexWhere(game.isCategoryPlayable);
    game.openQuestion(category, 1);
    if (reveal) {
      game.revealAnswer();
    }
    if (challenge) {
      game.startChallenge();
    }
    return game;
  }

  QuizGame playedGame() {
    final QuizGame game = boardGame();
    for (int i = 0; i < 6 && game.phase == QuizPhase.board; i++) {
      final int category = game.categories.indexWhere(game.isCategoryPlayable);
      if (category < 0 || !game.openQuestion(category, i % 3)) {
        break;
      }
      game.award();
    }
    return game;
  }

  MillionaireGame millionaireGame() {
    return MillionaireGame(
      bank: millionaireBank,
      round: millionaireBank.deal(random: Random(11)),
      random: Random(11),
    )..setName('يوسف');
  }

  final List<_Surface> surfaces = <_Surface>[
    _Surface(
      'home',
      'Home',
      () async {
        final SeatStore store = MemorySeatStore();
        await store.write(
          AppRoutes.familySeat,
          const SeatCharacter(id: CharacterId.girl, name: 'يوسف'),
        );
        return FamilyQuizApp(state: state, seatStore: store);
      },
      note: 'The app itself, not a frame around it: this is the tree a player boots.',
    ),
    _Surface('character-pick', 'Character pick', () async {
      return auditFrame(const CharacterScreen(devTools: false), state: state);
    }),
    _Surface('quiz-setup', 'Quiz setup', () async {
      final QuizGame game = QuizGame(bank: bank, seed: 7);
      for (final String name in game.categories.take(6)) {
        game.toggleCategory(name);
      }
      return auditFrame(QuizSetupScreen(game: game), state: state);
    }),
    _Surface('quiz-board', 'Quiz board', () async {
      return auditFrame(QuizBoardScreen(game: boardGame(), onToast: (String _) {}), state: state);
    }),
    _Surface('quiz-question', 'Quiz question', () async {
      return auditFrame(
        QuizQuestionScreen(
          game: questionGame(),
          onToast: (String _) {},
          onExplainLifeline: (int _) {},
        ),
        state: state,
      );
    }),
    _Surface('quiz-reveal', 'Quiz question, answer shown', () async {
      return auditFrame(
        QuizQuestionScreen(
          game: questionGame(reveal: true),
          onToast: (String _) {},
          onExplainLifeline: (int _) {},
        ),
        state: state,
      );
    }),
    _Surface('quiz-challenge', 'Quiz challenge / steal', () async {
      return auditFrame(
        QuizQuestionScreen(
          game: questionGame(challenge: true),
          onToast: (String _) {},
          onExplainLifeline: (int _) {},
        ),
        state: state,
      );
    }),
    _Surface('quiz-result', 'Quiz result', () async {
      return auditFrame(QuizResultScreen(game: playedGame()), state: state);
    }),
    _Surface('millionaire-start', 'Millionaire start', () async {
      return auditFrame(MillionaireStartScreen(onStart: (_) {}, compact: true), state: state);
    }),
    _Surface('millionaire-question', 'Millionaire question', () async {
      return auditFrame(MillionaireQuestionScreen(game: millionaireGame()), state: state);
    }),
    _Surface('millionaire-end', 'Millionaire end', () async {
      return auditFrame(
        MillionaireEndScreen(game: millionaireGame(), onPlayAgain: () {}, onExit: () {}),
        state: state,
      );
    }),
    _Surface('minigames-root', 'Mini-games menu', () async {
      return auditFrame(const MiniGamesRoot(), state: state);
    }),
    _Surface(
      'home-sheet',
      'Settings sheet',
      () async {
        final SeatStore store = MemorySeatStore();
        await store.write(
          AppRoutes.familySeat,
          const SeatCharacter(id: CharacterId.girl, name: 'يوسف'),
        );
        return FamilyQuizApp(state: state, seatStore: store);
      },
      note: 'The sheet a person opens to read the bank version and the update state.',
      prepare: (WidgetTester tester) async {
        await tester.tap(find.byIcon(Icons.settings_rounded).first, warnIfMissed: false);
        for (int i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 120));
        }
      },
    ),
    _Surface(
      'quiz-exit-dialog',
      'Leave the round dialog',
      () async {
        final QuizGame game = questionGame();
        return auditFrame(
          QuizExitGuard(
            guard: true,
            game: game,
            child: QuizQuestionScreen(
              game: game,
              onToast: (String _) {},
              onExplainLifeline: (int _) {},
            ),
          ),
          state: state,
        );
      },
      note: 'The guard asks before a round is lost, and the clock stops while it asks.',
      prepare: (WidgetTester tester) async {
        final BuildContext context = tester.element(find.byType(QuizExitGuard));
        unawaited(Navigator.of(context).maybePop());
        for (int i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 120));
        }
      },
    ),
    _Surface(
      'round-review',
      'Round review sheet',
      () async {
        return auditFrame(QuizResultScreen(game: playedGame()), state: state);
      },
      note: 'Only completed plays enter it: what was asked, what was answered, what it scored.',
      prepare: (WidgetTester tester) async {
        await tester.tap(find.text('مراجعة الجولة').first, warnIfMissed: false);
        for (int i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 120));
        }
      },
    ),
    _Surface('mini-explain', 'Mini-game explain page', () async {
      return auditFrame(const MiniExplainPage(gameId: 'road'), state: state);
    }),
    _Surface('character-lab', 'Character lab', () async {
      return auditFrame(const CharacterScreen(devTools: true), state: state);
    }),
    _Surface('minigame-road', 'Mini-game: the road', () async {
      final RoadGame game = RoadGame(
        bank: roadBank,
        trackLength: 12,
        random: Random(7),
        racers: <RoadRacer>[
          RoadRacer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
          RoadRacer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
        ],
      );
      return auditFrame(RoadScreen(game: game, onExit: () {}), state: state);
    }),
    _Surface('minigame-tf', 'Mini-game: true or false', () async {
      final TfGame game = TfGame(
        perRound: 10,
        random: Random(5),
        players: <TfPlayer>[
          TfPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
          TfPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
        ],
      );
      return auditFrame(TfScreen(game: game, onExit: () {}), state: state);
    }),
    _Surface('minigame-buzz', 'Mini-game: the buzz', () async {
      final BuzzGame game = BuzzGame(
        random: Random(9),
        players: <BuzzPlayer>[
          BuzzPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
          BuzzPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
        ],
      );
      return auditFrame(BuzzScreen(game: game, onExit: () {}), state: state);
    }),
    _Surface('minigame-bid', 'Mini-game: the bid', () async {
      final BidGame game = BidGame(
        random: Random(2),
        players: <BidPlayer>[
          BidPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
          BidPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
        ],
      );
      return auditFrame(BidScreen(game: game, onExit: () {}), state: state);
    }),
    _Surface('minigame-bid-turn-two', 'Mini-game: the bid, second player', () async {
      // The state a family actually reaches: the first player raised, so the
      // controls on screen belong to the second.
      final BidGame game = BidGame(
        random: Random(2),
        players: <BidPlayer>[
          BidPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
          BidPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
        ],
      )..raise(0, 1);
      return auditFrame(BidScreen(game: game, onExit: () {}), state: state);
    }),
    _Surface('minigame-mara', 'Mini-game: name in turn', () async {
      final TurnDuelGame game = TurnDuelGame(
        kind: TurnDuelKind.mara,
        random: Random(1),
        players: <TurnDuelPlayer>[
          TurnDuelPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
          TurnDuelPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
        ],
      );
      return auditFrame(
        TurnDuelScreen(kind: TurnDuelKind.mara, game: game, onExit: () {}),
        state: state,
      );
    }),
    _Surface('minigame-chain', 'Mini-game: the longest chain', () async {
      final TurnDuelGame game = TurnDuelGame(
        kind: TurnDuelKind.chain,
        random: Random(1),
        players: <TurnDuelPlayer>[
          TurnDuelPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
          TurnDuelPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
        ],
      );
      return auditFrame(
        TurnDuelScreen(kind: TurnDuelKind.chain, game: game, onExit: () {}),
        state: state,
      );
    }),
    _Surface('minigame-who', 'Mini-game: who am I', () async {
      final WhoGame game = WhoGame(
        random: Random(3),
        teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo],
      );
      return auditFrame(WhoScreen(game: game, onExit: () {}), state: state);
    }),
    _Surface('minigame-bus', 'Mini-game: the bus', () async {
      final BusGame game = BusGame(
        random: Random(5),
        teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo],
      );
      return auditFrame(BusScreen(game: game, onExit: () {}), state: state);
    }),
  ];

  for (final _Surface surface in surfaces) {
    testWidgets('capture ${surface.id} at every size', (WidgetTester tester) async {
      for (final AuditSize size in kAuditSizes) {
        await captureSurface(
          tester,
          id: surface.id,
          title: surface.title,
          size: size,
          build: surface.build,
          note: surface.note,
          prepare: surface.prepare,
        );
        // State reuse: the same widget type pumped twice keeps its State, and a
        // Scrollable carries one size's offset into the next capture.
        await tester.pumpWidget(const SizedBox.shrink());
      }
      resetAuditView(tester);
      expectNoFlatFrames();
    }, tags: 'audit');
  }

  // The five text scales his brief names, on the three surfaces where type is
  // doing the most work.
  for (final _Surface surface in surfaces.where(
    (_Surface s) => s.id == 'quiz-setup' || s.id == 'quiz-board' || s.id == 'character-pick',
  )) {
    testWidgets('capture ${surface.id} at five text scales', (WidgetTester tester) async {
      for (final double scale in <double>[1.0, 1.15, 1.3, 1.5, 2.0]) {
        await captureSurface(
          tester,
          id: surface.id,
          title: surface.title,
          size: const AuditSize('412x915', 412, 915),
          build: surface.build,
          textScale: scale,
        );
        await tester.pumpWidget(const SizedBox.shrink());
      }
      resetAuditView(tester);
      expectNoFlatFrames();
    }, tags: 'audit');
  }
}
