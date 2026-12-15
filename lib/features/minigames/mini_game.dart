import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:flutter/foundation.dart';

/// How a mini-game seats people.
enum MiniGameGroup {
  /// Two players facing one screen, taking turns or racing.
  duel,

  /// Two teams on one tablet, passed around, scored by an honour system.
  team,
}

/// One entry in the mini-games menu.
///
/// The catalogue is the menu, in order: the screen reads this list and nothing
/// else, so adding a game is one entry plus its folder. A game that is not
/// built yet stays in the list with [ready] false, because the family should see
/// what is coming rather than wonder where it went.
@immutable
class MiniGame {
  const MiniGame({
    required this.id,
    required this.title,
    required this.description,
    required this.group,
    required this.players,
    required this.minutes,
    this.ready = false,
  });

  /// Stable id, used for routing and tests. Never rename it once shipped.
  final String id;

  final String title;
  final String description;
  final MiniGameGroup group;

  /// How many people it seats, as the menu says it.
  final String players;

  /// About how long one round takes, in minutes. A family choosing what to play
  /// next needs to know whether it is a five-minute filler or a quarter of an
  /// hour, and the menu says so on the card.
  final int minutes;

  /// False shows the card dimmed with «قريبًا» and blocks it.
  final bool ready;
}

/// The eight games the web build has, in the order the port follows.
const List<MiniGame> kMiniGames = <MiniGame>[
  MiniGame(
    id: 'road',
    title: MinigamesStrings.roadName,
    description: MinigamesStrings.roadDesc,
    group: MiniGameGroup.duel,
    minutes: 10,
    players: MinigamesStrings.playersTwo,
    ready: true,
  ),
  MiniGame(
    id: 'tf',
    title: MinigamesStrings.tfName,
    description: MinigamesStrings.tfDesc,
    group: MiniGameGroup.duel,
    minutes: 5,
    players: MinigamesStrings.playersTwo,
    ready: true,
  ),
  MiniGame(
    id: 'buzz',
    title: MinigamesStrings.buzzName,
    description: MinigamesStrings.buzzDesc,
    group: MiniGameGroup.duel,
    minutes: 7,
    players: MinigamesStrings.playersTwo,
    ready: true,
  ),
  MiniGame(
    id: 'bid',
    title: MinigamesStrings.bidName,
    description: MinigamesStrings.bidDesc,
    group: MiniGameGroup.duel,
    minutes: 8,
    players: MinigamesStrings.playersTwo,
    ready: true,
  ),
  MiniGame(
    id: 'mara',
    title: MinigamesStrings.maraName,
    description: MinigamesStrings.maraDesc,
    group: MiniGameGroup.duel,
    minutes: 6,
    players: MinigamesStrings.playersTwo,
    ready: true,
  ),
  MiniGame(
    id: 'chain',
    title: MinigamesStrings.chainName,
    description: MinigamesStrings.chainDesc,
    group: MiniGameGroup.duel,
    minutes: 6,
    players: MinigamesStrings.playersTwo,
    ready: true,
  ),
  MiniGame(
    id: 'who',
    title: MinigamesStrings.whoName,
    description: MinigamesStrings.whoDesc,
    group: MiniGameGroup.team,
    minutes: 10,
    players: MinigamesStrings.playersTwoTeams,
    ready: true,
  ),
  MiniGame(
    id: 'bus',
    title: MinigamesStrings.busName,
    description: MinigamesStrings.busDesc,
    group: MiniGameGroup.team,
    minutes: 12,
    players: MinigamesStrings.playersTwoTeams,
    ready: true,
  ),
];
