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
///
/// The rules, from the web build: a topic comes up and the bid starts at zero. On
/// your turn you raise by 1, 2 or 5 and hand over, or you stop — and stopping puts
/// the other player on the spot: they must name that many in sixty seconds. The
/// judge listens and taps نجح or فشل, and the round is theirs or the other's.
///
/// No clocks live here: the screen runs the sixty seconds and calls [judge], which
/// keeps the rules testable.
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
    final int next = bid + amount;
    bid = next > maxBid ? maxBid : next;
    raises.add(BidRaise(player: player, amount: amount));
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
