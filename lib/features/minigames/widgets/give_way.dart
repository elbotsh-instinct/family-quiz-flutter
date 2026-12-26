import 'package:family_quiz/core/theme/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// The order in which a round gives way when the phone cannot show all of it.
///
/// One rule, in one place, for every screen: the content the player must read
/// keeps its size, and everything else gives way in this order before anything
/// scrolls. A screen says which tier each of its blocks belongs to and does no
/// height arithmetic of its own; `MiniGiveWay` decides.
///
/// 1. [gap] - decorative padding and gaps.
/// 2. [reserved] - space held for something that is not there yet.
/// 3. [caption] - captions and labels that are not needed to play the round.
/// 4. [furniture] - secondary furniture that is always present, down to its own
///    floor and never below it.
/// 5. Only then does the content area scroll, with a visible affordance.
///
/// The decision is made inside a single layout pass, before anything is painted,
/// and the level only ever goes up: a caption that has gone away does not come
/// back and push the round down while somebody is reading it.
///
/// The block that gives way hugs. That is what giving way means, and it has a
/// consequence worth writing down because every screen pays it once: a Column
/// puts the space its children do not use at the end, so the moment a block stops
/// filling, the screen grows a dead band under its last row. The band is not a
/// bug in the block; it is the free space, and it has to be spent on purpose -
/// a list takes what it actually holds and no empty rows, and the rest is
/// distributed where it separates things, never dumped at the bottom and never
/// handed back to a plate that would only fill it with its own empty surface.
/// How far the gap between two blocks may grow when a column has spare.
///
/// The ceiling is the gap the tightest case already has - the 320 phone at 2.0,
/// where the column has no spare at all - and it is 8 pixels. Past it, gaps stop
/// growing and the leftover is split above and below the whole group, so the
/// blocks sit centred in the room they have instead of being scattered down the
/// screen or pinned to the bottom edge. A band at the end looks unfinished; gaps
/// without a ceiling look broken.
const double kGiveWayGapCeiling = AppSpacing.sm;

enum MiniGiveTier {
  gap,
  reserved,
  caption,
  furniture,
  /// A block that carries a control the round cannot run without: the control
  /// that starts it, the ones that play it, the way into the rules.
  ///
  /// An essential block is never given way and never reaches zero. It keeps its
  /// painted height, and the engine takes from the decorative blocks and the
  /// fills first. If the essentials plus the measured floor of everything else
  /// do not fit, the screen scrolls - visibly - rather than quietly dropping the
  /// only door out of the room.
  ///
  /// This tier exists because of one screen: at 320 and 2.0 «سؤال السرعة»'s
  /// ready card was a caption, and the give-way was doing exactly what it was
  /// told when it took the card - with the title, the rules link and «ابدأ» on
  /// it - and left a player who needs the largest text with a screen they could
  /// not start.
  essential,
  content,
  /// Content that keeps its own measured height and takes a share of whatever
  /// is left over. Its floor is its own content, never a number.
  grow,
  absorb,
}

/// One block on a give-way screen.
class MiniBlock {
  /// A decorative gap of [height]. The first thing to go.
  const MiniBlock.gap(double height)
      : tier = MiniGiveTier.gap,
        child = null,
        height = height,
        floor = 0,
        minHeight = 0,
        maxHeight = double.infinity;

  /// Space held for something that is not there yet.
  const MiniBlock.reserved({required this.child})
      : tier = MiniGiveTier.reserved,
        height = 0,
        floor = 0,
        minHeight = 0,
        maxHeight = double.infinity;

  /// A block that carries a control the round cannot run without. Never given
  /// way, never zero: see [MiniGiveTier.essential].
  const MiniBlock.essential({required this.child})
      : tier = MiniGiveTier.essential,
        height = 0,
        floor = 0,
        minHeight = 0,
        maxHeight = double.infinity;

  /// A caption or label that is not needed to play the round.
  const MiniBlock.caption({required this.child})
      : tier = MiniGiveTier.caption,
        height = 0,
        floor = 0,
        minHeight = 0,
        maxHeight = double.infinity;

  /// Furniture that is always present. Shrinks no lower than [floor].
  const MiniBlock.furniture({required this.child, required this.floor})
      : tier = MiniGiveTier.furniture,
        height = 0,
        minHeight = 0,
        maxHeight = double.infinity;

  /// What the player must read. Never given way.
  const MiniBlock.content({required this.child})
      : tier = MiniGiveTier.content,
        height = 0,
        floor = 0,
        minHeight = 0,
        maxHeight = double.infinity;

  /// Content that keeps its measured height and grows into any slack, rather
  /// than being handed a fixed share of the screen.
  const MiniBlock.grow({required this.child})
      : tier = MiniGiveTier.grow,
        height = 0,
        floor = 0,
        minHeight = 0,
        maxHeight = double.infinity;

  /// Takes whatever height is left over, never less than [minHeight] and never
  /// more than [maxHeight]: the board, the track, the thing the round is played
  /// on. Anything left over above that cap goes to the furniture that is
  /// already on the screen rather than to bare space.
  const MiniBlock.absorb({
    required this.child,
    this.minHeight = 0,
    this.maxHeight = double.infinity,
  })  : tier = MiniGiveTier.absorb,
        height = 0,
        floor = 0;

  final MiniGiveTier tier;
  final Widget? child;
  final double height;
  final double floor;
  final double minHeight;
  final double maxHeight;
}

/// A column that gives way in the order [MiniGiveTier] names.
///
/// The screen hands over its blocks; the widget owns every pixel decision. It
/// never reports an overflow, at any level: when even the last tier does not
/// fit, the content scrolls and a fade at the bottom says so.
class MiniGiveWay extends StatefulWidget {
  const MiniGiveWay({
    super.key,
    required this.blocks,
    this.level,
    this.spreadSpare = false,
  });

  final List<MiniBlock> blocks;

  /// Spread whatever is left over evenly around the blocks instead of giving it
  /// to the absorber: a column that centres its parts rather than stretching one
  /// of them. At level 0 this is the same spacing the column had before the rule
  /// arrived, which is what keeps a phone that was already right untouched.
  final bool spreadSpare;

  /// Where the level the widget settled on is written, for tests and for the
  /// rare screen that wants to say something about it. Updated after the frame
  /// that decided it, never during layout.
  final ValueNotifier<int>? level;

  @override
  State<MiniGiveWay> createState() => _MiniGiveWayState();
}

class _MiniGiveWayState extends State<MiniGiveWay> {
  final ScrollController _scroll = ScrollController();
  bool _scrolls = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_readMetrics);
  }

  @override
  void dispose() {
    _scroll.removeListener(_readMetrics);
    _scroll.dispose();
    super.dispose();
  }

  void _readMetrics() {
    final bool scrolls = _scroll.hasClients && _scroll.position.maxScrollExtent > 0.5;
    if (scrolls != _scrolls && mounted) setState(() => _scrolls = scrolls);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return NotificationListener<ScrollMetricsNotification>(
          onNotification: (ScrollMetricsNotification notification) {
            _readMetrics();
            return false;
          },
          child: Stack(
            children: <Widget>[
              SingleChildScrollView(
                controller: _scroll,
                // Nothing scrolls while the content fits: the extent is zero, so
                // a scrollable physics is inert. When it does not fit, the same
                // scroll view is already the one the finger uses.
                child: _GiveWayBox(
                  viewport: constraints.maxHeight,
                  blocks: widget.blocks,
                  level: widget.level,
                  spreadSpare: widget.spreadSpare,
                ),
              ),
              if (_scrolls)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    child: Container(
                      height: 32,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[Color(0x00000000), Color(0x99000000)],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _GiveWayParentData extends ContainerBoxParentData<RenderBox> {
  MiniBlock spec = const MiniBlock.gap(0);
  bool hidden = false;
  double paintedHeight = 0;
}

/// Whether [box] is inside a block that this give-way has dropped.
///
/// A block whose effective height is zero is not painted at all, but it still
/// holds a rect - and a rect with nothing painted into it is not a collision.
/// The sweeps that measure overlaps and truncation read widget rects, so they
/// need this to tell a block that is on the glass from one that gave way: on the
/// road at the cap the dropped tier paragraph still held a rect over both lanes
/// and was counted as ten overlaps nobody could see. A guard that reds on
/// something invisible is worse than one that misses, because it spends the fix
/// on nothing.
///
/// True when nothing above [box] is a dropped give-way block.
bool isPaintedInGiveWay(RenderObject box) {
  RenderObject? node = box;
  while (node != null) {
    final Object? data = node.parentData;
    if (data is _GiveWayParentData && data.hidden) {
      return false;
    }
    node = node.parent;
  }
  return true;
}

class _GiveWayBox extends MultiChildRenderObjectWidget {
  _GiveWayBox({
    required this.viewport,
    required List<MiniBlock> blocks,
    this.level,
    this.spreadSpare = false,
  })  : blockSpecs = blocks,
        super(
          children: <Widget>[
            for (final MiniBlock block in blocks)
              // A gap carries its height in the block, not in a widget, but it
              // still needs a child so the layout pass can give it a place in
              // the order.
              block.child ?? const SizedBox.shrink(),
          ],
        );

  final double viewport;
  final bool spreadSpare;
  final List<MiniBlock> blockSpecs;
  final ValueNotifier<int>? level;

  @override
  _GiveWayRender createRenderObject(BuildContext context) {
    return _GiveWayRender(
      viewport: viewport,
      specs: blockSpecs,
      levelListenable: level,
      spreadSpare: spreadSpare,
    );
  }

  @override
  void updateRenderObject(BuildContext context, _GiveWayRender renderObject) {
    renderObject
      ..viewport = viewport
      ..specs = blockSpecs
      ..levelListenable = level
      ..spreadSpare = spreadSpare;
  }
}

/// The layout itself.
///
/// It measures every block on its own with a loose height, works out the
/// smallest level that fits the viewport, then lays the blocks out at their
/// effective heights. A block that gives way is laid out all the same and
/// simply not painted, so nothing is ever laid out under a height it cannot
/// hold and no level can throw.
class _GiveWayRender extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _GiveWayParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _GiveWayParentData> {
  _GiveWayRender({
    required double viewport,
    required List<MiniBlock> specs,
    this.levelListenable,
    this.spreadSpare = false,
  })  : _viewport = viewport,
        _specs = specs;

  bool spreadSpare;

  double _viewport;

  double get viewport => _viewport;
  set viewport(double value) {
    if (value == _viewport) return;
    _viewport = value;
    markNeedsLayout();
  }

  List<MiniBlock> _specs;

  List<MiniBlock> get specs => _specs;
  set specs(List<MiniBlock> value) {
    _specs = value;
    markNeedsLayout();
  }

  ValueNotifier<int>? levelListenable;

  int _level = 0;

  /// The level this layout settled on. Only ever goes up.
  int get level => _level;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _GiveWayParentData) {
      child.parentData = _GiveWayParentData();
    }
  }

  /// The height [spec] takes at [level], given the height it wants.
  static double _effectiveHeight(MiniBlock spec, double natural, int level) {
    switch (spec.tier) {
      case MiniGiveTier.gap:
        return level >= 1 ? 0 : spec.height;
      case MiniGiveTier.reserved:
        return level >= 2 ? 0 : natural;
      case MiniGiveTier.caption:
        return level >= 3 ? 0 : natural;
      case MiniGiveTier.furniture:
        // Furniture sits at its floor and grows back toward its own size only
        // when the absorber has taken all it is allowed. Never above either.
        return spec.floor < natural ? spec.floor : natural;
      case MiniGiveTier.essential:
      case MiniGiveTier.content:
      case MiniGiveTier.grow:
        return natural;
      case MiniGiveTier.absorb:
        return spec.minHeight;
    }
  }

  @override
  void performLayout() {
    final double width = constraints.maxWidth;
    final double viewport = _viewport.isFinite ? _viewport : constraints.maxHeight;
    final List<RenderBox> children = <RenderBox>[];
    RenderBox? child = firstChild;
    while (child != null) {
      children.add(child);
      child = (child.parentData! as _GiveWayParentData).nextSibling;
    }
    final int count = children.length;
    final List<double> natural = List<double>.filled(count, 0);
    double absorbMin = 0;

    for (int i = 0; i < count; i++) {
      final MiniBlock spec = _specs[i];
      final _GiveWayParentData data = children[i].parentData! as _GiveWayParentData;
      data.spec = spec;
      if (spec.tier == MiniGiveTier.absorb) {
        absorbMin += spec.minHeight;
        continue;
      }
      if (spec.tier == MiniGiveTier.gap) {
        children[i].layout(BoxConstraints.tightFor(width: width, height: 0), parentUsesSize: true);
        natural[i] = spec.height;
        continue;
      }
      children[i].layout(BoxConstraints(maxWidth: width), parentUsesSize: true);
      natural[i] = children[i].size.height;
    }

    double others(int lvl) {
      double sum = 0;
      for (int i = 0; i < count; i++) {
        if (_specs[i].tier == MiniGiveTier.absorb) continue;
        sum += _effectiveHeight(_specs[i], natural[i], lvl);
      }
      return sum;
    }

    // The smallest level that fits. Level 5 is the scroll, and is what is left
    // when nothing else does.
    int needed = 5;
    for (int lvl = 0; lvl <= 4; lvl++) {
      if (others(lvl) + absorbMin <= viewport + 0.5) {
        needed = lvl;
        break;
      }
    }
    // Never step down: a screen that has given way stays given way for the rest
    // of the round, so nothing moves under a reader's eyes.
    if (needed > _level) {
      _level = needed;
      _publishLevel(needed);
    }
    final int level = _level;

    final bool scrolls = level >= 5;
    // Whatever is left over after every block has what it asked for goes to the
    // absorber, up to the cap it declares; anything above that cap goes back to
    // the furniture, so a screen with room to spare fills it rather than leaving
    // a band of background at the bottom.
    // The absorbers share what is left, in the order they appear and each up to
    // its own cap. One absorber takes all of it; two let a screen hold a spare
    // where it belongs instead of stretching the one block that happens to be
    // flexible - a column with a list that keeps its height and rows that stay
    // at the bottom of the phone.
    final Map<int, double> absorbHeights = <int, double>{};
    for (int i = 0; i < count; i++) {
      if (_specs[i].tier == MiniGiveTier.absorb) absorbHeights[i] = _specs[i].minHeight;
    }
    if (!scrolls && !spreadSpare) {
      double leftover = viewport - others(level) - absorbMin;
      if (leftover < 0) leftover = 0;
      for (int i = 0; i < count && leftover > 0; i++) {
        final MiniBlock spec = _specs[i];
        if (spec.tier != MiniGiveTier.absorb) continue;
        final double room = spec.maxHeight.isFinite
            ? (spec.maxHeight - spec.minHeight > 0 ? spec.maxHeight - spec.minHeight : 0)
            : double.infinity;
        final double given = leftover < room ? leftover : room;
        absorbHeights[i] = spec.minHeight + given;
        leftover -= given;
      }
    }
    double spare = 0;
    if (!scrolls && !spreadSpare) {
      double used = others(level);
      for (final double h in absorbHeights.values) {
        used += h;
      }
      spare = viewport - used;
      if (spare < 0) spare = 0;
    }
    int furnitureCount = 0;
    for (int i = 0; i < count; i++) {
      if (_specs[i].tier == MiniGiveTier.furniture) furnitureCount++;
    }
    final double perFurniture = furnitureCount > 0 ? spare / furnitureCount : 0;

    // A column that centres its parts: the spare goes around and between the
    // blocks rather than into one of them.
    double spread = 0;
    if (spreadSpare && !scrolls) {
      double total = others(level);
      for (final double h in absorbHeights.values) {
        total += h;
      }
      final double spare = viewport - total;
      if (spare > 0 && count > 0) spread = spare / (count + 1);
    }
    double y = spread;
    for (int i = 0; i < count; i++) {
      final MiniBlock spec = _specs[i];
      final _GiveWayParentData data = children[i].parentData! as _GiveWayParentData;
      double height = spec.tier == MiniGiveTier.absorb
          ? (absorbHeights[i] ?? spec.minHeight)
          : _effectiveHeight(spec, natural[i], level);
      if (spec.tier == MiniGiveTier.furniture && perFurniture > 0) {
        height = height + perFurniture;
      }
      data.hidden = height <= 0 &&
          spec.tier != MiniGiveTier.absorb &&
          spec.tier != MiniGiveTier.essential;
      if (spec.tier == MiniGiveTier.absorb) {
        children[i].layout(BoxConstraints.tightFor(width: width, height: height), parentUsesSize: true);
      } else if (!data.hidden && (height - natural[i]).abs() > 0.01) {
        // Furniture at its floor: laid out no taller than the floor it declares.
        children[i].layout(BoxConstraints(maxWidth: width, maxHeight: height), parentUsesSize: true);
      }
      data.paintedHeight = height;
      data.offset = Offset(0, y);
      y += height + spread;
    }

    final double contentHeight = scrolls ? y : (y > viewport ? y : viewport);
    size = constraints.constrain(Size(width, contentHeight));
  }

  void _publishLevel(int value) {
    final ValueNotifier<int>? listenable = levelListenable;
    if (listenable == null) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (listenable.value != value) listenable.value = value;
    });
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    RenderBox? child = firstChild;
    while (child != null) {
      final _GiveWayParentData data = child.parentData! as _GiveWayParentData;
      // A block that has given way must also stop painting. A caption squeezed
      // into less than its own text still painted its text, which then lay
      // across the blocks below it - two children sharing pixels, which every
      // overflow guard in the tree passes because both fit their own boxes. The
      // clip is what makes "this block was given this much room" true on the
      // glass as well as in the layout.
      if (!data.hidden) context.paintChild(child, offset + data.offset);
      child = data.nextSibling;
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    RenderBox? child = lastChild;
    while (child != null) {
      final _GiveWayParentData data = child.parentData! as _GiveWayParentData;
      if (!data.hidden) {
        final bool hit = result.addWithPaintOffset(
          offset: data.offset,
          position: position,
          hitTest: (BoxHitTestResult result, Offset transformed) =>
              child!.hitTest(result, position: transformed),
        );
        if (hit) return true;
      }
      child = data.previousSibling;
    }
    return false;
  }
}

/// Reports the height a block needs for the width it is given, without letting
/// it overflow the box it is in.
///
/// The child is laid out with an unbounded height and the box keeps the size its
/// parent gave it, so a block that is too tall paints clipped for the frame it
/// takes the screen to give way - it never throws, and the number that comes
/// back is the height the block really wants at that width.
///
/// This exists because a block's natural height is not a fact about the block:
/// a plate that fits a statement into its room has no natural height at all, so
/// measuring it outside the room measures a different screen. Measure it here,
/// inside the room, and use the number as its floor.
///
/// The sentence to carry: **a block's need can only be measured in a room, so
/// the room decides the need.** Two consequences follow, and both have cost a
/// day. A height predicted for a block is a prediction of a different screen
/// (painter-versus-paint is the same lesson from the other side: the number and
/// the thing disagree, and the thing is what the player sees). And a level
/// decision that depends on a block's need has to measure it in the room the
/// level would give it, not in the room it has now - otherwise the answer
/// depends on the question.
class MiniMeasure extends SingleChildRenderObjectWidget {
  const MiniMeasure({super.key, required this.onHeight, required super.child});

  /// Called after layout with the child's height. Never during layout.
  final ValueChanged<double> onHeight;

  @override
  _RenderMiniMeasure createRenderObject(BuildContext context) =>
      _RenderMiniMeasure(onHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderMiniMeasure renderObject) {
    renderObject.onHeight = onHeight;
  }
}

class _RenderMiniMeasure extends RenderProxyBox {
  _RenderMiniMeasure(this.onHeight);

  ValueChanged<double> onHeight;
  double _reported = 0;

  @override
  void performLayout() {
    final RenderBox? child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(BoxConstraints(maxWidth: constraints.maxWidth), parentUsesSize: true);
    final double wanted = child.size.height;
    size = constraints.constrain(Size(constraints.maxWidth, wanted));
    if ((wanted - _reported).abs() > 0.01) {
      _reported = wanted;
      final ValueChanged<double> report = onHeight;
      SchedulerBinding.instance.addPostFrameCallback((_) => report(wanted));
    }
  }
}
