import 'dart:math';

import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/bid/bid_game.dart';
import 'package:flutter_test/flutter_test.dart';

/// museMinigames ٢٨: «سجل المزايدة مش مطابق للرقم».
///
/// Two things the plate can get wrong, both settled by the engine alone:
/// the log has to add up to the number on the table when a raise is clipped at
/// the ceiling, and a raise at the ceiling must not move the turn.
void main() {
  BidGame newGame() {
    return BidGame(
      random: Random(4),
      // A topic the judge has no list for, so the ceiling is the declared 30 and
      // the clipping is the only thing that can bend the number.
      topics: const <String>['موضوع بلا قائمة'],
      players: <BidPlayer>[
        BidPlayer(name: 'أ', character: CharacterId.girl),
        BidPlayer(name: 'ب', character: CharacterId.youngMan),
      ],
    );
  }

  int loggedTotal(BidGame game) {
    int total = 0;
    for (final BidRaise raise in game.raises) {
      total += raise.amount;
    }
    return total;
  }

  test('the log adds up to the number when a raise is clipped at the ceiling', () {
    final BidGame game = newGame();
    expect(game.maxBid, 30, reason: 'the ceiling is the declared thirty');

    game.raise(0, 20);
    expect(game.bid, 20);

    // Twenty more would be forty: the number stops at the ceiling, and the log
    // has to say what actually moved, not what was asked for.
    game.raise(1, 20);
    expect(game.bid, 30, reason: 'the bid stops at the ceiling');
    expect(
      loggedTotal(game),
      game.bid,
      reason: 'the raises in the log have to add up to the number on the table',
    );
  });

  test('a raise at the ceiling is not a move', () {
    final BidGame game = newGame();
    game.raise(0, 20);
    game.raise(1, 20);
    expect(game.atCeiling, isTrue);
    expect(game.bid, 30);

    final int turnBefore = game.turn;
    final int raisesBefore = game.raises.length;
    game.raise(turnBefore, 5);

    expect(game.bid, 30, reason: 'nothing can be bid past the ceiling');
    expect(
      game.turn,
      turnBefore,
      reason: 'a raise that changes nothing must not hand the turn over',
    );
    expect(
      game.raises.length,
      raisesBefore,
      reason: 'a raise that changes nothing is not a line in the log',
    );
  });
}
