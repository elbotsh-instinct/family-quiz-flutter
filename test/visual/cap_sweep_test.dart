import 'dart:math';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_loader.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/bid/bid_game.dart';
import 'package:family_quiz/features/minigames/bid/bid_screen.dart';
import 'package:family_quiz/features/minigames/bus/bus_game.dart';
import 'package:family_quiz/features/minigames/bus/bus_screen.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_game.dart';
import 'package:family_quiz/features/minigames/buzz/buzz_screen.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/road/road_game.dart';
import 'package:family_quiz/features/minigames/road/road_screen.dart';
import 'package:family_quiz/features/minigames/tf/tf_game.dart';
import 'package:family_quiz/features/minigames/tf/tf_screen.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_game.dart';
import 'package:family_quiz/features/minigames/turn/turn_duel_screen.dart';
import 'package:family_quiz/features/minigames/who/who_game.dart';
import 'package:family_quiz/features/minigames/who/who_screen.dart';
import 'package:flutter/foundation.dart'
    show FlutterError, FlutterErrorDetails, FlutterExceptionHandler;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/minigames/road_pinned_bank.dart';
import '../features/quiz/quiz_frame.dart';
import '../support/test_harness.dart';

/// Every game screen, at both phones, at every text scale, asked the one
/// question that matters: does anything overflow.
///
/// This is the instrument that found five of the eight over at the cap on a
/// 320x568 phone - and four of them at 1.3, which is a normal text bump rather
/// than the extreme corner. Nothing in the tree visited the cap on the small
/// phone before it: every screen was clean at 1.0, which is the only scale the
/// suite was asking about.
///
/// The numbers below are the current state, pinned so they cannot grow quietly
/// and so the five stay visible. They are not accepted: each one is work, and
/// the rule for what a screen does when its content does not fit is the fix.
/// When a screen is closed, its row goes to zero and the pin comes out.
/// The pinned state, per screen, per phone, per scale. Empty means clean.
/// A screen's row shrinks as it is closed; the pin comes out when the row is
/// empty at every scale on both phones.
final Map<String, Map<double, Map<double, Set<String>>>> kCapState =
    <String, Map<double, Map<double, Set<String>>>>{
  // road is closed: the caption gives way, the lanes keep their floor at the
  // reader's scale, and the card takes what is left. Clean at 1.3 and 2.0 on
  // the 320 phone, and its 1.0 goldens did not move.
  'tf': <double, Map<double, Set<String>>>{
    320: <double, Set<String>>{
      // 1.3 is closed: the counter and the verdict were being measured without
      // the reader's scaler, so the plate reserved 4.7 less than it painted.
      1.3: <String>{},
      2.0: <String>{
        'overflowed by 23 pixels',
        'overflowed by 2.0 pixels',
        'overflowed by 10 pixels',
      },
    },
  },
  'buzz': <double, Map<double, Set<String>>>{
    320: <double, Set<String>>{
      // Closed by the rule: the explanation card is a caption and the 28 at the
      // top is decoration, and the buzzers are the object the column is for.
      1.3: <String>{},
      2.0: <String>{},
    },
    // The big phone is clean now: the card's three lines are fractions of the
    // box and were being multiplied by the reader's scale on top of that. 11 dp
    // at 1.3 and 124 dp at 2.0, on the phone the family actually holds.
  },
  'bid': <double, Map<double, Set<String>>>{
    // Closed on both phones at every scale: the number plate fits itself into
    // the room the list and the player rows leave, paying with its captions and
    // then with its own cap down to the floor where it stops being the biggest
    // thing on the screen.
  },
  'bus': <double, Map<double, Set<String>>>{
    320: <double, Set<String>>{
      2.0: <String>{'overflowed by 152 pixels'},
    },
  },
};

/// The states the first sweep could not see.
///
/// Every screen above is pumped in the state it arrives in: tf has already
/// dealt its question, but buzz sits on its rules card with no question on it,
/// bid's raise list is empty, and bus has not drawn its letter. On those three
/// the arrival screen is clean and the round the family actually plays is not -
/// buzz by 199 pixels at 1.3 on the 320 phone and 439 at the cap, bus by 17 and
/// 171, bid by 23 at 1.0 as soon as anyone raises. A harness that cannot see
/// the population the defect lives in is the same failure as a guard that
/// cannot fail, so the played states are pumped here too.
///
/// tf is absent because the first sweep already pumps its played state: its
/// numbers there are the real ones.
///
/// The 1.0 promise is not held here: bid's played screen is over at 1.0 on the
/// 320 phone with six raises, which is the finding this sweep was built for.
/// Every number is the state as measured, pinned so it cannot grow quietly and
/// so the work stays visible. When a state is closed, its row goes to zero and
/// the pin comes out.
final Map<String, Map<double, Map<double, Set<String>>>> kPlayedState =
    <String, Map<double, Map<double, Set<String>>>>{
  // buzz/armed is closed: the question is fitted to the text that actually
  // paints, the hint under it is measured instead of assumed, and the plate
  // takes its room from the buzzers down to their measured floor rather than
  // from a fixed share. 199, 439 and 98 all read 0 on every case.
  'bus/play': <double, Map<double, Set<String>>>{
    320: <double, Set<String>>{
      1.3: <String>{'overflowed by 17 pixels'},
      2.0: <String>{'overflowed by 171 pixels'},
    },
  },
  'bid/raised6': <double, Map<double, Set<String>>>{
    320: <double, Set<String>>{
      // The one case left on bid: at the cap on a short phone the number is at
      // its floor - a raise row is 61 and the number may not go under it - and
      // 17 pixels are still owed.
      2.0: <String>{'overflowed by 17 pixels'},
    },
    412: <double, Set<String>>{
      // 35, not 209: the list's chrome is measured, the number plate folds its
      // captions, and the number's cap comes down to its floor.
      2.0: <String>{'overflowed by 35 pixels'},
    },
  },
  'bid/naming': <double, Map<double, Set<String>>>{
    320: <double, Set<String>>{
      // 1.3 is closed: the naming plate is the block that gives way now, its
      // play line, header and hint are measured, and the answer key's box holds
      // whole measured rows instead of 34-pixel steps.
      // Two of the four are closed: a long name now wraps inside its chip
      // instead of painting a band across the row. What is left is the naming
      // plate's own column and one plate under it.
      2.0: <String>{'overflowed by 59 pixels', 'overflowed by 29 pixels'},
    },
    412: <double, Set<String>>{
      2.0: <String>{'overflowed by 23 pixels'},
    },
  },
};

void main() {
  late AppState state;
  late QuestionBank bank;
  setUpAll(() async {
    state = await prepareTestApp();
    await CharacterAtlasCache.instance.preload(<CharacterId>[
      CharacterId.girl,
      CharacterId.youngMan,
    ]);
    bank = await BankLoader.load(StringBankSource(roadPinnedBankJson(), label: 'road-pinned'));
  });

  Widget screen(String id, [String phase = '']) {
    switch (id) {
      case 'road':
        return quizFrame(
          RoadScreen(
            game: RoadGame(
              bank: bank,
              trackLength: 12,
              random: Random(7),
              racers: <RoadRacer>[
                RoadRacer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
                RoadRacer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
              ],
            ),
            onExit: () {},
          ),
          state: state,
        );
      case 'tf':
        return quizFrame(
          TfScreen(
            game: TfGame(
              perRound: 10,
              random: Random(5),
              players: <TfPlayer>[
                TfPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
                TfPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
              ],
            )..start(),
            onExit: () {},
          ),
          state: state,
        );
      case 'buzz':
        final BuzzGame buzz = BuzzGame(
          random: Random(9),
          players: <BuzzPlayer>[
            BuzzPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
            BuzzPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
          ],
        );
        // The played round: the question is up and both buzzers are live. The
        // arrival screen the first sweep pumped has no question on it at all.
        if (phase == 'armed') {
          buzz.start();
          buzz.arm();
        }
        // A player who buzzed during the countdown is locked out, and their
        // buzzer keeps one more line: the floor that decides how much room the
        // plate may take is measured with that line in it.
        if (phase == 'armed-locked') {
          buzz.start();
          buzz.buzz(0);
          buzz.arm();
        }
        return quizFrame(BuzzScreen(game: buzz, onExit: () {}), state: state);
      case 'bid':
        final BidGame bid = BidGame(
          random: Random(2),
          players: <BidPlayer>[
            BidPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
            BidPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
          ],
        );
        // Six raises is the most the plate ever shows; the row count is capped
        // at six and the rest arrive as a count.
        if (phase == 'raised6' || phase == 'naming') {
          for (int i = 0; i < 6; i++) {
            bid.raise(i.isEven ? 0 : 1, 1);
          }
        }
        // Naming: the other player must say the number out loud. That screen
        // carries the prompt as well as the rows, and it is the heaviest one.
        if (phase == 'naming') {
          bid.stop(bid.turn);
        }
        return quizFrame(BidScreen(game: bid, onExit: () {}), state: state);
      case 'bus':
        final BusGame bus = BusGame(
          random: Random(5),
          teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo],
        );
        // The played round: the letter is drawn and the seven categories are on
        // screen. The arrival screen the first sweep pumped only had the rules.
        if (phase == 'play') {
          bus.reveal();
        }
        return quizFrame(BusScreen(game: bus, onExit: () {}), state: state);
      case 'chain':
      case 'mara':
        final TurnDuelGame g = TurnDuelGame(
          kind: id == 'chain' ? TurnDuelKind.chain : TurnDuelKind.mara,
          players: <TurnDuelPlayer>[
            TurnDuelPlayer(name: MinigamesStrings.playerOne, character: CharacterId.girl),
            TurnDuelPlayer(name: MinigamesStrings.playerTwo, character: CharacterId.youngMan),
          ],
          prompts: <String>[id == 'chain' ? 'س' : 'حاجات في المطبخ'],
        );
        g.start();
        return quizFrame(
          TurnDuelScreen(kind: g.kind, game: g, onExit: () {}),
          state: state,
        );
      default:
        final WhoGame w = WhoGame(
          random: Random(3),
          teams: <String>[MinigamesStrings.teamOne, MinigamesStrings.teamTwo],
        )
          ..startTurn()
          ..beginTurn();
        return quizFrame(WhoScreen(game: w, onExit: () {}), state: state);
    }
  }

  for (final String id in <String>['road', 'tf', 'buzz', 'bid', 'bus', 'chain', 'mara', 'who']) {
    for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
      for (final double scale in <double>[1.0, 1.3, 2.0]) {
        testWidgets('$id ${size.width.toStringAsFixed(0)}x'
            '${size.height.toStringAsFixed(0)} $scale', (WidgetTester tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await useViewport(tester, size);
          final List<String> reports = <String>[];
          final FlutterExceptionHandler? previous = FlutterError.onError;
          FlutterError.onError = (FlutterErrorDetails details) {
            final String text = details.toString();
            if (text.contains('overflowed by')) {
              reports.add(RegExp(r'overflowed by [0-9.]+ pixels').firstMatch(text)?.group(0) ?? '?');
            }
            previous?.call(details);
          };
          addTearDown(() => FlutterError.onError = previous);
          await tester.pumpWidget(screen(id));
          await tester.pumpAndSettle();
          tester.takeException();
          // ignore: avoid_print
          print('CAP $id ${size.width.toStringAsFixed(0)}x'
              '${size.height.toStringAsFixed(0)} scale=$scale reports=${reports.toSet()}');

          // Every screen is clean at 1.0 on both phones: that is the promise.
          if (scale == 1.0) {
            expect(reports, isEmpty, reason: '$id overflows at 1.0: $reports');
            return;
          }
          // The small phone's cap is pinned per screen; the big phone is held to
          // zero and any movement there is a new finding.
          final Set<String> expected =
              kCapState[id]?[size.width]?[scale] ?? const <String>{};
          expect(reports.toSet(), expected,
              reason: '$id at ${size.width.toStringAsFixed(0)} scale $scale: $reports');
        });
      }
    }
  }

  // The same six questions, asked of the state the round is actually played in.
  const List<(String, String)> played = <(String, String)>[
    ('buzz', 'armed'),
    ('buzz', 'armed-locked'),
    ('bus', 'play'),
    ('bid', 'raised6'),
    ('bid', 'naming'),
  ];
  for (final (String id, String phase) in played) {
    for (final Size size in <Size>[const Size(320, 568), const Size(412, 915)]) {
      for (final double scale in <double>[1.0, 1.3, 2.0]) {
        testWidgets('$id/$phase ${size.width.toStringAsFixed(0)}x'
            '${size.height.toStringAsFixed(0)} $scale', (WidgetTester tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await useViewport(tester, size);
          final List<String> reports = <String>[];
          final FlutterExceptionHandler? previous = FlutterError.onError;
          FlutterError.onError = (FlutterErrorDetails details) {
            final String text = details.toString();
            if (text.contains('overflowed by')) {
              reports.add(RegExp(r'overflowed by [0-9.]+ pixels').firstMatch(text)?.group(0) ?? '?');
            }
            previous?.call(details);
          };
          addTearDown(() => FlutterError.onError = previous);
          await tester.pumpWidget(screen(id, phase));
          await tester.pumpAndSettle();
          tester.takeException();
          // ignore: avoid_print
          print('CAP $id/$phase ${size.width.toStringAsFixed(0)}x'
              '${size.height.toStringAsFixed(0)} scale=$scale reports=${reports.toSet()}');
          final Set<String> expected =
              kPlayedState['$id/$phase']?[size.width]?[scale] ?? const <String>{};
          expect(reports.toSet(), expected,
              reason: '$id in $phase at ${size.width.toStringAsFixed(0)} scale $scale: $reports');
        });
      }
    }
  }
}
