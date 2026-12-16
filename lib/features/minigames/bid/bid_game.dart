import 'dart:math';

import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/minigames/content/minigame_content.dart';
import 'package:flutter/foundation.dart';

/// Where a «المزايدة» round is.
enum BidPhase {
  /// The two players are raising the number between them.
  bidding,

  /// Someone stopped, and the other player has sixty seconds to name the number.
  naming,

  /// The round is over.
  finished,
}

/// One raise, kept so the plate can show what the table has bid so far.
class BidRaise {
  const BidRaise({required this.player, required this.amount});

  final int player;
  final int amount;
}

/// One player's side.
class BidPlayer {
  BidPlayer({required this.name, required this.character});

  final String name;
  final CharacterId character;
}

/// «المزايدة»: «اذكر كام …؟», raised between two players until one stops.
class BidGame extends ChangeNotifier {
  BidGame({
    required List<BidPlayer> players,
    List<String> topics = kBidTopics,
    this.seconds = 60,
    this.ceiling = 30,
    Random? random,
  }) : assert(players.length >= 2, 'a bid needs two players'),
       assert(seconds > 0),
       assert(ceiling > 0, 'a ceiling of zero is not a game'),
       players = List<BidPlayer>.unmodifiable(players),
       _random = random ?? Random() {
    _pool = List<String>.of(topics)..shuffle(_random);
    topic = _pool.first;
  }

  final List<BidPlayer> players;
  final int seconds;

  /// The most anyone can bid. Declared before the round so the table knows where
  /// the bidding ends instead of finding out at the top of it.
  final int ceiling;

  /// The most this round can be bid: the declared ceiling, or the length of the
  /// judge's list when the topic has one. A number nobody could ever name is not
  /// a bid, it is a trap, so a topic with sixteen colours stops at sixteen.
  int get maxBid {
    final List<String>? list = kBidChecklists[topic];
    if (list == null || list.length >= ceiling) {
      return ceiling;
    }
    return list.length;
  }

  /// True when the bid has reached the ceiling: from here the only move is to
  /// stop and name what was bid.
  bool get atCeiling => bid >= maxBid;
  final Random _random;

  late final List<String> _pool;
  int _topicIndex = 0;

  late String topic;

  BidPhase phase = BidPhase.bidding;

  /// The number on the table.
  int bid = 0;

  /// Whose turn it is to raise or stop.
  int turn = 0;

  /// Who has to name the number, once someone stopped.
  int? bidder;

  /// Every raise in this round, oldest first.
  final List<BidRaise> raises = <BidRaise>[];

  /// The winner once [phase] is finished.
  int? winner;

  /// The verdict the finish line explains.
  bool? named;

  void raise(int player, int amount) {
    if (phase != BidPhase.bidding || player != turn) {
      return;
    }
    if (amount <= 0) {
      return;
    }
    // At the ceiling there is nothing left to raise: the only move is to stop
    // and name the number. Letting the raise through would hand the turn over
    // and write a line in the log for a number that did not move.
    if (atCeiling) {
      return;
    }
    final int next = bid + amount;
    final int landed = (next > maxBid ? maxBid : next) - bid;
    bid += landed;
    // The log says what the raise actually moved, so it adds up to the number on
    // the table even when the ceiling clipped it.
    raises.add(BidRaise(player: player, amount: landed));
    turn = 1 - turn;
    notifyListeners();
  }

  /// The player on turn stops. The other player must now name [bid].
  void stop(int player) {
    if (phase != BidPhase.bidding || player != turn || bid < 1) {
      return;
    }
    bidder = 1 - player;
    phase = BidPhase.naming;
    notifyListeners();
  }

  /// The judge's verdict on the bidder's sixty seconds.
  void judge(bool success) {
    if (phase != BidPhase.naming || bidder == null) {
      return;
    }
    named = success;
    winner = success ? bidder : 1 - bidder!;
    phase = BidPhase.finished;
    notifyListeners();
  }

  /// Swaps the topic while nobody has bid yet.
  void newTopic() {
    if (phase != BidPhase.bidding || bid > 0) {
      return;
    }
    _topicIndex = (_topicIndex + 1) % _pool.length;
    topic = _pool[_topicIndex];
    notifyListeners();
  }
}
