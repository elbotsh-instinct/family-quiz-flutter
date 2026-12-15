import 'package:family_quiz/core/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// What a mini-game looks like while it moves.
///
/// The app has one palette (warm brown, brass, cream) and one type scale, and
/// that is on purpose: it is one family game, not eight apps. The cost was that
/// every mini-game read as the same screen with different rules. There is no
/// narrator to carry the difference, so the difference has to come from motion:
/// the accent the screen reaches for, the curve its objects travel on, how fast
/// it breathes, and the shape its movement repeats.
@immutable
class MiniIdentity {
  const MiniIdentity({
    required this.id,
    required this.accent,
    required this.curve,
    required this.pulse,
    required this.motif,
  });

  /// Which game this is. The identity carries it so a screen that already holds
  /// an identity can find its theme without being told twice.
  final String id;

  /// The one colour this game owns. Muted on purpose, so eight of them still
  /// sit inside the warm room instead of turning it into a paint box.
  final Color accent;

  /// How this game's objects move: a road travels, a buzzer snaps, an auction
  /// swings.
  final Curve curve;

  /// One beat of this game's motion. A fast game moves in short beats; a calm
  /// one takes its time.
  final Duration pulse;

  /// The shape the game's movement repeats, so two games can be told apart
  /// with the sound off.
  final MiniMotif motif;

  /// The accent as a wash, for the back of the stage.
  Color get wash => accent.withValues(alpha: 0.14);

  /// The accent dimmed, for the second object in a pair.
  Color get dim => Color.lerp(accent, AppColors.surface, 0.55)!;
}

/// The movement each game repeats. Used by the intro, and by the screen where
/// it can afford it.
enum MiniMotif {
  /// A token walking a lane: the road.
  lane,

  /// Two halves snapping against each other: true or false.
  snap,

  /// A burst from the middle: the buzzer.
  burst,

  /// A number swinging up and stopping: the auction.
  gavel,

  /// One side handing over to the other: the turn.
  turn,

  /// A rung climbing: the chain.
  rung,

  /// A phone changing hands: who am I.
  handoff,

  /// A grid filling in: the bus.
  grid,
}

/// One identity per game id, so a screen asks for its own and nothing else.
const Map<String, MiniIdentity> kMiniIdentities = <String, MiniIdentity>{
  'road': MiniIdentity(
    id: 'road',
    accent: Color(0xFF8AAE74),
    curve: Curves.easeInOutCubic,
    pulse: Duration(milliseconds: 1400),
    motif: MiniMotif.lane,
  ),
  'tf': MiniIdentity(
    id: 'tf',
    accent: Color(0xFF5FA8AE),
    curve: Curves.easeOutBack,
    pulse: Duration(milliseconds: 900),
    motif: MiniMotif.snap,
  ),
  'buzz': MiniIdentity(
    id: 'buzz',
    accent: Color(0xFFD9614F),
    curve: Curves.easeOutExpo,
    pulse: Duration(milliseconds: 760),
    motif: MiniMotif.burst,
  ),
  'bid': MiniIdentity(
    id: 'bid',
    accent: AppColors.brass,
    curve: Curves.easeInOutQuint,
    pulse: Duration(milliseconds: 1150),
    motif: MiniMotif.gavel,
  ),
  'mara': MiniIdentity(
    id: 'mara',
    accent: Color(0xFFB07FC0),
    curve: Curves.easeOutSine,
    pulse: Duration(milliseconds: 1600),
    motif: MiniMotif.turn,
  ),
  'chain': MiniIdentity(
    id: 'chain',
    accent: Color(0xFFC98B3E),
    curve: Curves.easeOutQuad,
    pulse: Duration(milliseconds: 1000),
    motif: MiniMotif.rung,
  ),
  'who': MiniIdentity(
    id: 'who',
    accent: Color(0xFF9DBA63),
    curve: Curves.easeInOutSine,
    pulse: Duration(milliseconds: 1200),
    motif: MiniMotif.handoff,
  ),
  'bus': MiniIdentity(
    id: 'bus',
    accent: Color(0xFF6A8FC0),
    curve: Curves.easeOutCirc,
    pulse: Duration(milliseconds: 1300),
    motif: MiniMotif.grid,
  ),
};
