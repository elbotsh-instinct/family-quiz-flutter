import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/features/minigames/intro/mini_identity.dart';
import 'package:material_ui/material_ui.dart';

/// The space a mini-game happens in.
///
/// A theme is not a palette: the eight games share one typeface, one gold and
/// one caption behaviour, and everything around that changes. What changes is
/// where the game is (this enum), what it is made of, how its shapes are built
/// and how its objects move. Two games that share a screen still get two
/// spaces, because the space is the thing a player reads first.
enum MiniSpace {
  /// Asphalt, a kerb, a city far off: the walk down the road.
  road,

  /// A leather mat and a printed card under a warm overhead lamp: true or
  /// false, refereed.
  desk,

  /// Two pools of light and a wall clock: the buzzer.
  studio,

  /// A lectern in front, a board behind, brass frames: the bid.
  auction,

  /// Cloth, two place mats, a pile of tokens in the middle: the turns.
  cloth,

  /// A metal rail with letter tiles clipped onto it: the chain.
  rail,

  /// A dark room with one lamp, and a card held up in front of it: who am I.
  room,

  /// Cold brushed steel with rivets and a hard frame: the card is held in a
  /// metal plate. This is what keeps «مين أنا» from reading as the cloth table.
  metal,

  /// Loose paper on a table, ink, a hand-drawn grid: the bus.
  paper,
}

/// How every element in this theme is built: corners, edges, weight.
@immutable
class MiniShapeLanguage {
  const MiniShapeLanguage({
    required this.radius,
    required this.border,
    required this.hard,
    this.shadow = 0,
  });

  /// The corner radius plates, chips and cells are built with.
  final double radius;

  /// Outline weight. A paper theme draws thin ink, a metal theme draws a
  /// thick edge.
  final double border;

  /// Straight edges and square corners, or soft ones. One decision per theme,
  /// applied to every element on the screen.
  final bool hard;

  /// How far an object sits off its surface.
  final double shadow;
}

/// How this theme's objects move.
@immutable
class MiniMotion {
  const MiniMotion({
    required this.arrive,
    required this.leave,
    required this.step,
    this.overshoot = false,
  });

  final Curve arrive;
  final Curve leave;

  /// One beat of this theme's motion: a snap in the studio, a slow settle on
  /// the cloth.
  final Duration step;

  /// True when an object is allowed to pass its target and come back.
  final bool overshoot;
}

/// This theme's size relationships. Not a new family: the same family with a
/// different hierarchy, so a statement can be the largest thing in the app in
/// one game and a stamped letter in another.
@immutable
class MiniTypeScale {
  const MiniTypeScale({
    required this.hero,
    required this.title,
    required this.body,
    required this.label,
    required this.heroWeight,
  });

  final double hero;
  final double title;
  final double body;
  final double label;
  final FontWeight heroWeight;
}

/// Everything that makes one game look like itself.
@immutable
class MiniTheme {
  const MiniTheme({
    required this.id,
    required this.space,
    required this.accent,
    required this.ground,
    required this.material,
    required this.ink,
    this.captionInk,
    this.captionMuted,
    required this.shapes,
    required this.motion,
    required this.type,
  });

  final String id;
  final MiniSpace space;

  /// The game's own colour, shared with its intro identity.
  final Color accent;

  /// The floor of the space: asphalt, dark wood, studio black.
  final Color ground;

  /// What the game's objects are made of: leather, paper, cloth, metal.
  final Color material;

  /// What is printed, stamped or inked onto the material.
  final Color ink;

  /// The caption's colour. The caption never moves and never changes size, but
  /// on paper it has to be ink and on asphalt it has to be cream, or it either
  /// vanishes or shouts.
  final Color? captionInk;
  final Color? captionMuted;

  final MiniShapeLanguage shapes;
  final MiniMotion motion;
  final MiniTypeScale type;

  /// True when the space is a light material, so shared pieces know to draw
  /// ink instead of cream. Paper is the only one, and it is not a tint: cream
  /// on cream is invisible, which is how this got found.
  bool get light => space == MiniSpace.paper;
}

Color _accent(String id) => kMiniIdentities[id]!.accent;

/// One theme per game. The typeface, the gold and the caption are the same in
/// all eight on purpose; the space, the material, the shapes and the motion are
/// what a player tells them apart by.
final Map<String, MiniTheme> kMiniThemes = <String, MiniTheme>{
  // A road at night: flat asphalt, painted lines, a kerb close to the camera.
  'road': MiniTheme(
    id: 'road',
    space: MiniSpace.road,
    accent: _accent('road'),
    ground: const Color(0xFF0A202C),
    material: const Color(0xFF21414B),
    ink: const Color(0xFFE9E2D4),
    shapes: const MiniShapeLanguage(radius: AppRadius.sm, border: 2, hard: false),
    motion: const MiniMotion(
      arrive: Curves.easeOutCubic,
      leave: Curves.easeInCubic,
      step: Duration(milliseconds: 220),
    ),
    type: const MiniTypeScale(
      hero: 96,
      title: 40,
      body: 18,
      label: 12,
      heroWeight: FontWeight.w800,
    ),
  ),

  // A referee's desk: leather under the card, printed card stock, a paddle.
  'tf': MiniTheme(
    id: 'tf',
    space: MiniSpace.desk,
    accent: _accent('tf'),
    ground: const Color(0xFF231426),
    material: const Color(0xFF4F2741),
    ink: const Color(0xFFF4E9D8),
    shapes: const MiniShapeLanguage(radius: 8, border: 2, hard: true, shadow: 10),
    motion: const MiniMotion(
      arrive: Curves.easeOutQuart,
      leave: Curves.easeInQuart,
      step: Duration(milliseconds: 180),
    ),
    type: const MiniTypeScale(
      hero: 44,
      title: 34,
      body: 20,
      label: 12,
      heroWeight: FontWeight.w700,
    ),
  ),

  // A studio: black air, two pools of light, a clock on the wall.
  'buzz': MiniTheme(
    id: 'buzz',
    space: MiniSpace.studio,
    accent: _accent('buzz'),
    ground: const Color(0xFF150E28),
    material: const Color(0xFF3D1644),
    ink: const Color(0xFFF4E9D8),
    shapes: const MiniShapeLanguage(radius: AppRadius.pill, border: 2, hard: false, shadow: 16),
    motion: const MiniMotion(
      arrive: Curves.easeOutExpo,
      leave: Curves.easeInExpo,
      step: Duration(milliseconds: 120),
    ),
    type: const MiniTypeScale(
      hero: 120,
      title: 30,
      body: 18,
      label: 12,
      heroWeight: FontWeight.w800,
    ),
  ),

  // An auction house: a lectern at the front, a board behind it, brass.
  'bid': MiniTheme(
    id: 'bid',
    space: MiniSpace.auction,
    accent: _accent('bid'),
    ground: const Color(0xFF24131B),
    material: const Color(0xFF522531),
    ink: const Color(0xFFF0D8A6),
    shapes: const MiniShapeLanguage(radius: AppRadius.md, border: 2, hard: true, shadow: 14),
    motion: const MiniMotion(
      arrive: Curves.easeOutBack,
      leave: Curves.easeInQuad,
      step: Duration(milliseconds: 160),
    ),
    type: const MiniTypeScale(
      hero: 104,
      title: 26,
      body: 18,
      label: 12,
      heroWeight: FontWeight.w800,
    ),
  ),

  // A cloth table between two people, with a pile growing in the middle.
  'mara': MiniTheme(
    id: 'mara',
    space: MiniSpace.cloth,
    accent: _accent('mara'),
    ground: const Color(0xFF072723),
    material: const Color(0xFF125044),
    ink: const Color(0xFFE4D6C2),
    shapes: const MiniShapeLanguage(radius: AppRadius.xl, border: 1, hard: false),
    motion: const MiniMotion(
      arrive: Curves.easeOutSine,
      leave: Curves.easeInOutSine,
      step: Duration(milliseconds: 320),
    ),
    type: const MiniTypeScale(
      hero: 56,
      title: 32,
      body: 18,
      label: 12,
      heroWeight: FontWeight.w700,
    ),
  ),

  // A metal rail: letter tiles clipped on, straight edges, hard stops.
  'chain': MiniTheme(
    id: 'chain',
    space: MiniSpace.rail,
    accent: _accent('chain'),
    ground: const Color(0xFF131A30),
    material: const Color(0xFF234163),
    ink: const Color(0xFFEDE6DA),
    shapes: const MiniShapeLanguage(radius: 4, border: 2, hard: true, shadow: 6),
    motion: const MiniMotion(
      arrive: Curves.easeOutCubic,
      leave: Curves.easeInCubic,
      step: Duration(milliseconds: 140),
    ),
    type: const MiniTypeScale(
      hero: 88,
      title: 30,
      body: 18,
      label: 11,
      heroWeight: FontWeight.w900,
    ),
  ),

  // A dark room with one lamp and a card held up in front of it.
  'who': MiniTheme(
    id: 'who',
    space: MiniSpace.metal,
    accent: _accent('who'),
    ground: const Color(0xFF0B1F2D),
    material: const Color(0xFF215372),
    ink: const Color(0xFFE6EDF3),
    shapes: const MiniShapeLanguage(radius: AppRadius.lg, border: 1.5, hard: false, shadow: 18),
    motion: const MiniMotion(
      arrive: Curves.easeOutSine,
      leave: Curves.easeInOutSine,
      step: Duration(milliseconds: 280),
    ),
    type: const MiniTypeScale(
      hero: 72,
      title: 28,
      body: 18,
      label: 12,
      heroWeight: FontWeight.w700,
    ),
  ),

  // Loose paper on a wooden table: ink lines, a hand-drawn grid, a stamp.
  'bus': MiniTheme(
    id: 'bus',
    space: MiniSpace.paper,
    accent: _accent('bus'),
    ground: const Color(0xFF462B21),
    material: const Color(0xFFFFF0CE),
    ink: const Color(0xFF2A2118),
    shapes: const MiniShapeLanguage(radius: 3, border: 1.5, hard: true),
    motion: const MiniMotion(
      arrive: Curves.easeOutQuad,
      leave: Curves.easeInQuad,
      step: Duration(milliseconds: 150),
    ),
    type: const MiniTypeScale(
      hero: 116,
      title: 26,
      body: 16,
      label: 11,
      heroWeight: FontWeight.w900,
    ),
  ),
};

/// Puts a game's theme above its widgets, so the shared pieces (plates, chips,
/// buttons) take this game's shape language without every call site passing it.
///
/// One decision per game, applied to every element on the screen: that is what
/// makes a theme a theme instead of a background.
class MiniThemeScope extends InheritedWidget {
  const MiniThemeScope({super.key, required this.theme, required super.child});

  final MiniTheme theme;

  static MiniTheme? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MiniThemeScope>()?.theme;

  @override
  bool updateShouldNotify(MiniThemeScope old) => old.theme.id != theme.id;
}
