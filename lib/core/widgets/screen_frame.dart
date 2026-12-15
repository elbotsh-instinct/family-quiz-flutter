import 'package:family_quiz/core/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The three gaps of a screen, in one place so two lanes cannot invent two
/// different ones.
///
/// They are tokens rather than numbers inside [ScreenFrame] because a screen
/// that puts something above the frame needs the same rhythm: the space between
/// a header and the content is one value, not "about 16".
abstract final class AppFrame {
  /// Between the header and the content.
  static const double header = AppSpacing.lg;

  /// Between the content and the footer slot.
  static const double footer = AppSpacing.lg;

  /// Between the footer slot and the bottom safe area.
  static const double bottom = AppSpacing.md;

  /// The side gutters every screen uses.
  static const double gutter = AppSpacing.gutter;

  /// The least height the content area may claim before it scrolls instead.
  ///
  /// A short phone (320x568, the smallest we support) must scroll rather than
  /// overflow, and the content must never be squeezed to nothing to make room
  /// for a button.
  static const double minContent = 160;

  /// The share of the band a screen's content must occupy before it counts as
  /// filled rather than empty. Used by the frame assertions in tests.
  static const double filledShare = 0.6;
}

/// How a screen's content sits in the band the frame gives it.
enum FrameAlign {
  /// The default: the content gets the band's exact height and grows into it.
  /// A card becomes the band, and there is no void to explain.
  fill,

  /// A child that refuses to grow sits at the top of the band, where the eye
  /// expects content to begin. The gap is then at the bottom, in one piece,
  /// rather than split into two around a floating card.
  top,

  /// One small element, deliberately centred. It has to be asked for by name, so
  /// it shows up in review as a decision instead of looking like an accident.
  center,
}

/// One screen of the app: a header, a content band that fills what is left, and
/// an optional footer slot.
///
/// The defect this exists to prevent, three times over: a lane builds its screen
/// as a column of fixed-height children, the phone is 915 tall, and the bottom
/// third is empty. Each lane then "fixes" it with a spacer, which is air in the
/// wrong place.
///
/// The rule that makes it work is [FrameAlign.fill]: the band hands its child
/// tight height constraints, so a card in the band is the band. Centring a
/// fixed-size card in a tall space is not filling - it moves the emptiness and
/// doubles it - so centre is an opt-in, not the default.
///
/// **A region can go full bleed.** `padding: false` drops the gutters for the
/// whole screen, which is how a lane puts a numeral - the buzz countdown, the
/// bidding number, the sixty-second clock - on the bare background: pass
/// `padding: false` and pad the parts that want a card with [AppFrame.gutter].
///
/// **The footer is a slot, not a reservation.** Its minimum height is zero: a
/// screen that wants its start button sliding in and out of the bottom edge can
/// say so, and one that wants the content to own the bottom can say that. Which
/// is why there are two constructors and no default - an empty bottom has to be
/// a decision written in the code, not a thing that happened because nobody said
/// what the rest was for.
class ScreenFrame extends StatelessWidget {
  /// A screen with a footer: the primary button, the lifelines, the row that
  /// must not scroll away.
  const ScreenFrame.withFooter({
    super.key,
    this.header,
    required this.content,
    required this.footer,
    this.align = FrameAlign.fill,
    this.padding = true,
    this.scrollable,
    this.minContentHeight = AppFrame.minContent,
  });

  /// A screen whose content deliberately owns the bottom: nothing is reserved
  /// for a footer, and the content band runs to the safe area.
  const ScreenFrame.contentOnly({
    super.key,
    this.header,
    required this.content,
    this.align = FrameAlign.fill,
    this.padding = true,
    this.scrollable,
    this.minContentHeight = AppFrame.minContent,
  }) : footer = null;

  /// The band, for the assertions that check a screen is not empty.
  static const Key bandKey = Key('screen_frame.band');

  /// The content inside the band, for the same reason.
  static const Key contentKey = Key('screen_frame.content');

  /// The mode's top bar. Null for a screen with no chrome.
  final Widget? header;

  /// The middle of the screen: everything the player is looking at.
  final Widget content;

  /// The footer slot, or null when this screen decided it has none.
  final Widget? footer;

  /// How the content sits in the band. [FrameAlign.fill] unless a screen says
  /// otherwise, and then it says it here.
  final FrameAlign align;

  /// False for a screen that draws its own full-bleed background and gutters.
  final bool padding;

  /// Whether the band scrolls. Null means "decide from [align]": a filled band
  /// does not scroll, because its whole point is that the content fits the space
  /// it was given, and an overflow there is a layout bug worth seeing. A
  /// top-aligned band scrolls, so a long screen on a short phone scrolls instead
  /// of overflowing.
  final bool? scrollable;

  bool get scrolls => scrollable ?? align != FrameAlign.fill;

  /// The least height the content may claim before it scrolls.
  final double minContentHeight;

  Widget _band(BuildContext context) {
    return LayoutBuilder(
      key: bandKey,
      builder: (BuildContext context, BoxConstraints constraints) {
        final double height = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : minContentHeight;
        final Widget body = KeyedSubtree(key: contentKey, child: content);
        if (align == FrameAlign.fill) {
          // Tight: the child is the band. A card grows to it instead of
          // floating in the middle of it.
          //
          // A filled band that scrolls keeps that promise with a minimum
          // height rather than a tight one, because a scroll view has to let its
          // child be as tall as it wants. That makes the constraint a floor
          // instead of a fact, so `expectFrameFilled` stands down for these and
          // says so: the pixel scan is the guard that still means something on a
          // scrolling band.
          final Widget inner = scrolls
              ? SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: height),
                    child: body,
                  ),
                )
              : body;
          return SizedBox(height: height, width: double.infinity, child: inner);
        }
        // Loose from here on: the child keeps the height it asks for, so the gap
        // it leaves is real and the fill assertion can measure it. Forcing a
        // minimum height would stretch a short child to the band and hide the
        // very defect the assertion exists to catch.
        final Widget laidOut = scrolls
            ? SingleChildScrollView(
                child: SizedBox(width: double.infinity, child: body),
              )
            : body;
        return switch (align) {
          // The gap, if there is one, is at the bottom in one piece.
          FrameAlign.top => Align(alignment: AlignmentDirectional.topCenter, child: laidOut),
          FrameAlign.center => Center(child: laidOut),
          FrameAlign.fill => throw StateError('fill is returned above'),
        };
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      bottom: true,
      child: Padding(
        padding: padding
            ? const EdgeInsets.symmetric(horizontal: AppFrame.gutter)
            : EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (header != null) ...<Widget>[header!, const SizedBox(height: AppFrame.header)],
            Expanded(child: _band(context)),
            if (footer != null) ...<Widget>[
              const SizedBox(height: AppFrame.footer),
              footer!,
              const SizedBox(height: AppFrame.bottom),
            ],
          ],
        ),
      ),
    );
  }
}
