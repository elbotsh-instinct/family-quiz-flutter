import 'dart:math';

import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/bid/bid_game.dart';
import 'package:flutter_test/flutter_test.dart';

/// The rules of «المزايدة», tested without a widget.
void main() {
  BidGame newGame() {
    return BidGame(
      random: Random(4),
      topics: const <String>['فواكه', 'خضار', 'مدن'],
      players: <BidPlayer>[
        BidPlayer(name: 'أ', character: CharacterId.girl),
        BidPlayer(name: 'ب', character: CharacterId.youngMan),
      ],
    );
  }

  test('a round opens on a topic with nothing bid and the first player on turn', () {
    final BidGame game = newGame();
    expect(game.phase, BidPhase.bidding);
    expect(game.bid, 0);
    expect(game.turn, 0);
    expect(game.topic, isNotEmpty);
  });

  test('raising adds and hands the turn over', () {
    final BidGame game = newGame();
    game.raise(0, 5);
    expect(game.bid, 5);
    expect(game.turn, 1);
    game.raise(1, 2);
    expect(game.bid, 7);
    expect(game.turn, 0);
  });

  test('a player cannot raise out of turn, or raise nothing', () {
    final BidGame game = newGame();
    game.raise(1, 5);
    expect(game.bid, 0);
    game.raise(0, 0);
    expect(game.bid, 0);
    expect(game.turn, 0);
  });

  test('stopping at zero is refused: there is nothing to name yet', () {
    final BidGame game = newGame();
    game.stop(0);
    expect(game.phase, BidPhase.bidding);
  });

  test('stopping puts the other player on the spot with the number on the table', () {
    final BidGame game = newGame();
    game.raise(0, 5);
    game.raise(1, 1);
    game.stop(0);
    expect(game.phase, BidPhase.naming);
    expect(game.bidder, 1, reason: 'the player who stopped hands it over');
    expect(game.bid, 6);
  });

  test('naming the number wins the round for the bidder', () {
    final BidGame game = newGame();
    game.raise(0, 5);
    game.stop(1);
    game.judge(true);
    expect(game.phase, BidPhase.finished);
    expect(game.named, isTrue);
    expect(game.winner, 0);
  });

  test('failing to name it hands the round to the other player', () {
    final BidGame game = newGame();
    game.raise(0, 5);
    game.stop(1);
    game.judge(false);
    expect(game.phase, BidPhase.finished);
    expect(game.named, isFalse);
    expect(game.winner, 1);
  });

  test('the topic can change only while nothing has been bid', () {
    final BidGame game = newGame();
    final String first = game.topic;
    game.newTopic();
    expect(game.topic, isNot(first));
    game.raise(0, 1);
    final String afterBid = game.topic;
    game.newTopic();
    expect(game.topic, afterBid);
  });
}
