import 'dart:async';

import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/features/minigames/intro/mini_entrance.dart';
import 'package:family_quiz/features/minigames/intro/mini_identity.dart';
import 'package:family_quiz/features/minigames/intro/mini_intro.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/theme/mini_sound.dart';
import 'package:family_quiz/features/minigames/theme/mini_space.dart';
import 'package:family_quiz/features/minigames/theme/mini_theme.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:material_ui/material_ui.dart';

/// The eight explanations, one per game.
///
/// Each beat fills the stage with the game's own furniture, the way the real
/// screen is laid out: what is being talked about at the top, the thing you act
/// on in the middle, and what it is worth at the bottom. The beat animates one
/// of those three; the rest stay put, so the picture has a frame instead of a
/// small diagram floating in the middle of the screen.
List<MiniIntroBeat> introBeatsFor(String id) {
  final MiniIdentity identity = kMiniIdentities[id] ?? kMiniIdentities['road']!;
  final List<MiniIntroBeat> beats = <MiniIntroBeat>[];
  switch (id) {
    case 'road':
      beats.addAll(<MiniIntroBeat>[
        MiniIntroBeat(
          caption: MinigamesStrings.roadIntroOne,
          cue: MiniCue.roadStep,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            DemoLane(t: 0.02, identity: identity, s: s),
            DemoLane(t: 0.10, identity: identity, s: s),
            DemoLane(t: 0.05, identity: identity, s: s),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.roadIntroTwo,
          cue: MiniCue.roadStep,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            DemoLane(t: t, identity: identity, s: s),
            DemoLane(t: 0.06 + t * 0.4, identity: identity, s: s),
            DemoLane(t: 0.04 + t * 0.2, identity: identity, s: s),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.roadIntroThree,
          cue: MiniCue.roadStep,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            DemoLane(t: t, identity: identity, s: s, back: true),
            DemoLane(t: 0.5, identity: identity, s: s),
            DemoLane(t: 0.3, identity: identity, s: s),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.roadIntroFour,
          cue: MiniCue.roadStep,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            DemoLane(t: t, identity: identity, s: s),
            DemoLane(t: 0.2 + t * 0.3, identity: identity, s: s),
            DemoLane(t: 0.1 + t * 0.2, identity: identity, s: s),
            _pop(t, 0.55, MiniChip(label: MinigamesStrings.roadIntroWin, accent: true, scale: s)),
          ]),
        ),
      ]);
    case 'tf':
      beats.addAll(<MiniIntroBeat>[
        MiniIntroBeat(
          caption: MinigamesStrings.tfIntroOne,
          cue: MiniCue.tfFlip,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            DemoPlate(
              t: t,
              identity: identity,
              text: MinigamesStrings.tfIntroStatement,
              size: 16,
              label: MinigamesStrings.tfIntroStatementLabel,
              s: s,
            ),
            DemoPair(
              t: t * 0.5,
              identity: identity,
              labels: <String>[MinigamesStrings.tfIntroTrue, MinigamesStrings.tfIntroFalse],
              s: s,
            ),
            DemoChips(
              t: t * 0.4,
              identity: identity,
              labels: <String>[MinigamesStrings.tfIntroPlus, MinigamesStrings.tfIntroMinus],
              s: s,
            ),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.tfIntroTwo,
          cue: MiniCue.tfFlip,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            _dim(
              DemoPlate(
                t: 1,
                identity: identity,
                text: MinigamesStrings.tfIntroStatement,
                size: 34,
                label: MinigamesStrings.tfIntroStatementLabel,
                s: s,
              ),
            ),
            DemoPair(
              t: t,
              identity: identity,
              labels: <String>[MinigamesStrings.tfIntroTrue, MinigamesStrings.tfIntroFalse],
              s: s,
            ),
            _dim(
              DemoChips(
                t: 1,
                identity: identity,
                labels: <String>[MinigamesStrings.tfIntroPlus, MinigamesStrings.tfIntroMinus],
                s: s,
              ),
            ),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.tfIntroThree,
          cue: MiniCue.tfFlip,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            _dim(
              DemoPlate(
                t: 1,
                identity: identity,
                text: MinigamesStrings.tfIntroStatement,
                size: 34,
                label: MinigamesStrings.tfIntroStatementLabel,
                s: s,
              ),
            ),
            DemoChips(
              t: t,
              identity: identity,
              labels: <String>[MinigamesStrings.tfIntroPlus, MinigamesStrings.tfIntroMinus],
              s: s,
            ),
            _dim(
              DemoPair(
                t: 1,
                identity: identity,
                labels: <String>[MinigamesStrings.tfIntroTrue, MinigamesStrings.tfIntroFalse],
                s: s,
              ),
            ),
          ]),
        ),
      ]);
    case 'buzz':
      beats.addAll(<MiniIntroBeat>[
        MiniIntroBeat(
          caption: MinigamesStrings.buzzIntroOne,
          cue: MiniCue.buzzPress,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            DemoClock(t: t, identity: identity, total: 3, s: s),
            DemoPair(
              t: t * 0.6,
              identity: identity,
              labels: <String>[MinigamesStrings.buzzIntroTap, MinigamesStrings.buzzIntroTap],
              s: s,
            ),
            _dim(
              DemoChips(
                t: 1,
                identity: identity,
                labels: <String>[MinigamesStrings.tfIntroPlus],
                s: s,
              ),
            ),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.buzzIntroTwo,
          cue: MiniCue.buzzPress,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            DemoClock(t: 0.3, identity: identity, total: 3, s: s),
            DemoPair(
              t: t,
              identity: identity,
              labels: <String>[MinigamesStrings.buzzIntroTap, MinigamesStrings.buzzIntroTap],
              s: s,
            ),
            DemoChips(
              t: t,
              identity: identity,
              labels: <String>[MinigamesStrings.tfIntroPlus],
              s: s,
            ),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.buzzIntroThree,
          cue: MiniCue.buzzPress,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            DemoClock(t: t, identity: identity, total: 10, s: s),
            DemoPair(
              t: 1,
              identity: identity,
              labels: <String>[MinigamesStrings.buzzIntroTap, MinigamesStrings.buzzIntroTap],
              s: s,
            ),
            DemoChips(
              t: t,
              identity: identity,
              labels: <String>[MinigamesStrings.buzzIntroTap],
              s: s,
            ),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.buzzIntroFour,
          cue: MiniCue.buzzPress,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            DemoClock(t: 0.6, identity: identity, total: 10, s: s),
            DemoPair(
              t: t,
              identity: identity,
              labels: <String>[MinigamesStrings.tfIntroTrue, MinigamesStrings.tfIntroFalse],
              tapAt: 1,
              s: s,
            ),
            DemoChips(
              t: t,
              identity: identity,
              labels: <String>[MinigamesStrings.tfIntroPlus],
              s: s,
            ),
          ]),
        ),
      ]);
    case 'bid':
      beats.addAll(<MiniIntroBeat>[
        MiniIntroBeat(
          caption: MinigamesStrings.bidIntroOne,
          cue: MiniCue.bidGavel,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            DemoPlate(
              t: t,
              identity: identity,
              text: MinigamesStrings.bidIntroTopic,
              size: 30,
              label: MinigamesStrings.bidIntroTopicLabel,
              s: s,
            ),
            DemoRaise(t: 0, identity: identity, values: const <int>[10], s: s),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.bidIntroTwo,
          cue: MiniCue.bidGavel,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            _dim(
              DemoPlate(
                t: 1,
                identity: identity,
                text: MinigamesStrings.bidIntroTopic,
                size: 30,
                label: MinigamesStrings.bidIntroTopicLabel,
                s: s,
              ),
            ),
            DemoRaise(t: t, identity: identity, values: const <int>[10, 12, 14, 17, 20], s: s),
            DemoChips(
              t: t,
              identity: identity,
              labels: <String>[MinigamesStrings.bidIntroRaiseLabel, MinigamesStrings.introStop],
              s: s,
            ),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.bidIntroThree,
          cue: MiniCue.bidGavel,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            _dim(
              DemoPlate(
                t: 1,
                identity: identity,
                text: MinigamesStrings.bidIntroTopic,
                size: 30,
                label: MinigamesStrings.bidIntroTopicLabel,
                s: s,
              ),
            ),
            DemoRaise(t: 1, identity: identity, values: const <int>[20], s: s),
            DemoChips(
              t: t,
              identity: identity,
              labels: <String>[MinigamesStrings.bidIntroRaiseLabel, MinigamesStrings.introStop],
              s: s,
            ),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.bidIntroFour,
          cue: MiniCue.bidGavel,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            DemoClock(t: t, identity: identity, total: 60, s: s),
            _dim(DemoRaise(t: 1, identity: identity, values: const <int>[20], s: s)),
            _dim(
              DemoChips(
                t: 1,
                identity: identity,
                labels: <String>[MinigamesStrings.bidIntroRaiseLabel, MinigamesStrings.introStop],
                s: s,
              ),
            ),
          ]),
        ),
      ]);
    case 'mara':
      beats.addAll(<MiniIntroBeat>[
        MiniIntroBeat(
          caption: MinigamesStrings.maraIntroOne,
          cue: MiniCue.maraToken,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            DemoPlate(
              t: t,
              identity: identity,
              text: MinigamesStrings.maraIntroTopic,
              size: 34,
              label: MinigamesStrings.tfIntroStatementLabel,
              s: s,
            ),
            _dim(DemoWords(t: 0, identity: identity, words: const <String>['قطة'], s: s)),
            _dim(DemoClock(t: 0.15, identity: identity, total: 10, s: s)),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.maraIntroTwo,
          cue: MiniCue.maraToken,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            _dim(
              DemoPlate(
                t: 1,
                identity: identity,
                text: MinigamesStrings.maraIntroTopic,
                size: 34,
                label: MinigamesStrings.tfIntroStatementLabel,
                s: s,
              ),
            ),
            DemoWords(t: t, identity: identity, words: const <String>['قطة'], s: s),
            _dim(DemoClock(t: 0.15, identity: identity, total: 10, s: s)),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.maraIntroThree,
          cue: MiniCue.maraToken,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            _dim(
              DemoPlate(
                t: 1,
                identity: identity,
                text: MinigamesStrings.maraIntroTopic,
                size: 34,
                label: MinigamesStrings.tfIntroStatementLabel,
                s: s,
              ),
            ),
            DemoWords(
              t: t,
              identity: identity,
              words: const <String>['قطة', 'حصان', 'قطة'],
              strike: true,
              s: s,
            ),
            _dim(DemoClock(t: 0.15, identity: identity, total: 10, s: s)),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.maraIntroFour,
          cue: MiniCue.maraToken,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            _dim(
              DemoPlate(
                t: 1,
                identity: identity,
                text: MinigamesStrings.maraIntroTopic,
                size: 34,
                label: MinigamesStrings.tfIntroStatementLabel,
                s: s,
              ),
            ),
            _dim(DemoWords(t: 1, identity: identity, words: const <String>['قطة'], s: s)),
            DemoClock(t: t, identity: identity, total: 10, s: s),
          ]),
        ),
      ]);
    case 'chain':
      beats.addAll(<MiniIntroBeat>[
        MiniIntroBeat(
          caption: MinigamesStrings.chainIntroOne,
          cue: MiniCue.chainTile,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            DemoPlate(t: t, identity: identity, text: 'ص', size: 72, s: s),
            DemoChips(
              t: t,
              identity: identity,
              labels: <String>[MinigamesStrings.chainIntroTurnOne],
              s: s,
            ),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.chainIntroTwo,
          cue: MiniCue.chainTile,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            _dim(DemoPlate(t: 1, identity: identity, text: 'ص', size: 72, s: s)),
            DemoWords(t: t, identity: identity, words: const <String>['صقر', 'صاروخ'], s: s),
            DemoChips(
              t: t,
              identity: identity,
              labels: <String>[MinigamesStrings.chainIntroTurnTwo],
              s: s,
            ),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.chainIntroThree,
          cue: MiniCue.chainTile,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            DemoPlate(t: t, identity: identity, text: t > 0.5 ? 'ض' : 'ص', size: 72, s: s),
            _dim(DemoWords(t: 1, identity: identity, words: const <String>['صقر', 'صاروخ'], s: s)),
            DemoChips(
              t: t,
              identity: identity,
              labels: <String>[MinigamesStrings.chainIntroTurnOne],
              s: s,
            ),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.chainIntroFour,
          cue: MiniCue.chainTile,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            _dim(DemoPlate(t: 1, identity: identity, text: 'ص', size: 72, s: s)),
            DemoWords(
              t: t,
              identity: identity,
              words: const <String>['صقر', 'صاروخ', 'صقر'],
              strike: true,
              s: s,
            ),
            DemoChips(
              t: t,
              identity: identity,
              labels: <String>[MinigamesStrings.chainIntroLose],
              s: s,
            ),
          ]),
        ),
      ]);
    case 'who':
      beats.addAll(<MiniIntroBeat>[
        MiniIntroBeat(
          caption: MinigamesStrings.whoIntroOne,
          cue: MiniCue.whoPass,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            DemoPlate(
              t: t,
              identity: identity,
              text: MinigamesStrings.whoIntroWord,
              size: 44,
              label: MinigamesStrings.whoHandoffLabel,
              s: s,
            ),
            _dim(DemoClock(t: 0.25, identity: identity, total: 60, s: s)),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.whoIntroTwo,
          cue: MiniCue.whoPass,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            _dim(
              DemoPlate(
                t: 1,
                identity: identity,
                text: MinigamesStrings.whoIntroWord,
                size: 44,
                label: MinigamesStrings.whoHandoffLabel,
                s: s,
              ),
            ),
            DemoChips(t: t, identity: identity, labels: <String>[MinigamesStrings.whoReady], s: s),
            _dim(DemoClock(t: 0.25, identity: identity, total: 60, s: s)),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.whoIntroThree,
          cue: MiniCue.whoPass,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            _dim(
              DemoPlate(
                t: 1,
                identity: identity,
                text: MinigamesStrings.whoIntroWord,
                size: 44,
                label: MinigamesStrings.whoHandoffLabel,
                s: s,
              ),
            ),
            DemoChips(t: t, identity: identity, labels: <String>[MinigamesStrings.whoGotIt], s: s),
            _dim(DemoClock(t: 0.25, identity: identity, total: 60, s: s)),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.whoIntroFour,
          cue: MiniCue.whoPass,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            _dim(
              DemoPlate(
                t: 1,
                identity: identity,
                text: MinigamesStrings.whoIntroWord,
                size: 44,
                label: MinigamesStrings.whoHandoffLabel,
                s: s,
              ),
            ),
            DemoChips(t: t, identity: identity, labels: <String>[MinigamesStrings.whoSkip], s: s),
            _dim(DemoClock(t: 0.25, identity: identity, total: 60, s: s)),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.whoIntroFive,
          cue: MiniCue.whoPass,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            DemoClock(t: t, identity: identity, total: 60, s: s),
            _dim(
              DemoPlate(
                t: 1,
                identity: identity,
                text: MinigamesStrings.whoIntroWord,
                size: 44,
                label: MinigamesStrings.whoHandoffLabel,
                s: s,
              ),
            ),
          ]),
        ),
      ]);
    case 'bus':
      beats.addAll(<MiniIntroBeat>[
        MiniIntroBeat(
          caption: MinigamesStrings.busIntroOne,
          cue: MiniCue.busStamp,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            DemoPlate(t: t, identity: identity, text: 'ب', size: 72, s: s),
            DemoGrid(
              t: t * 0.6,
              identity: identity,
              cells: const <String>['بنت', 'بقرة', 'بصل', 'بحر', 'بلح', 'باب'],
              s: s,
            ),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.busIntroTwo,
          cue: MiniCue.busStamp,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            _dim(DemoPlate(t: 1, identity: identity, text: 'ب', size: 72, s: s)),
            DemoGrid(
              t: t,
              identity: identity,
              cells: const <String>['بنت', 'بقرة', 'بصل', 'بحر', 'بلح', 'باب'],
              s: s,
            ),
            DemoChips(
              t: t,
              identity: identity,
              labels: const <String>['اسم', 'حيوان', 'نبات'],
              s: s,
            ),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.busIntroThree,
          cue: MiniCue.busStamp,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            _dim(
              DemoGrid(
                t: 1,
                identity: identity,
                cells: const <String>['بنت', 'بقرة', 'بصل', 'بحر', 'بلح', 'باب'],
                s: s,
              ),
            ),
            DemoChips(t: t, identity: identity, labels: const <String>['١٠', '٥', '٠'], s: s),
          ]),
        ),
        MiniIntroBeat(
          caption: MinigamesStrings.busIntroFour,
          cue: MiniCue.busStamp,
          build: (BuildContext context, double t, double s) => _stage(<Widget>[
            _dim(DemoPlate(t: 1, identity: identity, text: 'ب', size: 72, s: s)),
            DemoChips(
              t: t,
              identity: identity,
              labels: <String>[MinigamesStrings.busIntroSwap],
              s: s,
            ),
            _dim(
              DemoGrid(
                t: 1,
                identity: identity,
                cells: const <String>['بنت', 'بقرة', 'بصل', 'بحر', 'بلح', 'باب'],
                s: s,
              ),
            ),
          ]),
        ),
      ]);
  }
  return beats;
}

/// The stage as the game lays it out: what is being talked about, the thing you
/// act on, what it is worth. Spread over the whole height so the frame is used
/// instead of a small cluster in the middle of it.
Widget _stage(List<Widget> zones) {
  return Column(
    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[for (final Widget zone in zones) Center(child: zone)],
  );
}

/// Furniture that is present but not what this beat is about.
Widget _dim(Widget child) {
  return Opacity(opacity: 0.42, child: child);
}

/// Something that arrives late in a beat, once there is room for it.
Widget _pop(double t, double at, Widget child) {
  final double p = ((t - at) / 0.25).clamp(0.0, 1.0);
  return Opacity(
    opacity: p,
    child: Transform.scale(scale: 0.85 + 0.15 * p, child: child),
  );
}

/// Whether the replay badge collapses to its icon at this reader's scale.
///
/// Chrome gives way before identity: the words are a replay affordance a player
/// uses once they know where they are, and the mode's own name is what tells
/// them. The rule is measured rather than picked - the badge may not take more
/// than a third of the header - and it lives here because every screen's header
/// reserves the badge's width. A reservation computed from the expanded badge
/// while the badge is collapsed is room thrown away, and the mode name pays for
/// it: bus's title read «أتوبيس ك...» at 320 and 2.0 for exactly that reason.
bool miniIntroBadgeCollapsed(BuildContext context) {
  final TextStyle labelStyle = AppTypography.textTheme.labelMedium!;
  final double width = MediaQuery.sizeOf(context).width;
  final double painted = paintedTextWidth(
    MinigamesStrings.introReplay,
    labelStyle,
    width,
    textScaler: MediaQuery.textScalerOf(context),
  );
  return painted + 18 + 4 * AppSpacing.xs > width / 3;
}

/// The width the badge takes at this reader's scale, collapsed or not.
double miniIntroBadgeWidth(BuildContext context) {
  if (miniIntroBadgeCollapsed(context)) {
    return 44;
  }
  return paintedTextWidth(
        MinigamesStrings.introReplay,
        AppTypography.textTheme.labelMedium!,
        MediaQuery.sizeOf(context).width,
        textScaler: MediaQuery.textScalerOf(context),
      ) +
      18 +
      AppSpacing.xs * 2 +
      AppSpacing.sm;
}

/// «شوف الشرح»: a quiet way back to the explanation, on the game's own screen.
///
/// It sits in the corner while the game is being set up or has just finished,
/// and disappears while a round is live so nothing can be tapped by accident.
class MiniIntroReplay extends StatelessWidget {
  const MiniIntroReplay({
    super.key,
    required this.identity,
    required this.visible,
    required this.onReplay,
    required this.child,
  });

  final MiniIdentity identity;
  final bool visible;
  final VoidCallback onReplay;
  final Widget child;

  /// Draws the screen without the badge.
  ///
  /// The badge is an overlay, so nothing in the layout moves for it, and the
  /// only way to measure the ink it sits on is to take it away and look. A test
  /// hook rather than a parameter: no screen ever wants this.
  @visibleForTesting
  static final ValueNotifier<bool> debugHideBadges = ValueNotifier<bool>(false);

  @override
  Widget build(BuildContext context) {
    // The play screen lives in the same room as its intro: the space is the
    // theme, not a title card that ends when the game starts.
    //
    // The space is painted as a positioned child of the stack that already
    // existed, so the screen keeps the exact constraints it had before. Wrapping
    // it in a filling stack changed the layout and pushed the bottom of the bid
    // screen off the phone.
    final MiniTheme theme = kMiniThemes[identity.id]!;
    return MiniThemeScope(
      theme: theme,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(child: CustomPaint(painter: MiniSpacePainter(theme))),
            ),
          ),
          child,
          // The badges sit at the far end of the reading edge. Where that is was
          // measured, not assumed: on the right they were drawn through the
          // title on أتوبيس, باز, مين أنا and السلسلة, whose headers reach that
          // corner, and at the left all seven are bare.
          // `badge_clearance_test.dart` reads the pixels behind them, so the next
          // header that grows into the corner fails a test instead of shipping.
          ValueListenableBuilder<bool>(
            valueListenable: debugHideBadges,
            builder: (BuildContext context, bool hidden, Widget? _) {
              if (hidden) {
                return const SizedBox.shrink();
              }
              return Positioned(
                top: 0,
                left: 0,
                // One badge, not two: while the explanation is talking the
                // corner offers to stop it, and when it has finished the same
                // corner offers to replay it. Two side by side reached 136 dp
                // and covered the first letter of السلسلة's title.
                child: ValueListenableBuilder<bool>(
                  valueListenable: MiniNarration.speaking,
                  builder: (BuildContext context, bool speaking, Widget? _) {
                    if (speaking) {
                      return SizedBox(
                        width: 32,
                        height: 24,
                        child: IconButton(
                          onPressed: () => unawaited(MiniNarration.stop()),
                          tooltip: MinigamesStrings.introStopVoice,
                          icon: Icon(Icons.volume_off_rounded, size: 18, color: identity.accent),
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          style: IconButton.styleFrom(
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      );
                    }
                    if (!visible) {
                      return const SizedBox.shrink();
                    }
                    // 44 tall, not 24: the badge is the only way back to the
                    // explanation and it was an 18 px target on every mini-game
                    // screen. The ink stays the same size; the box around it is
                    // what a thumb has to find.
                    //
                    // At the cap it collapses to its icon. Chrome gives way
                    // before identity: the words are a replay affordance the
                    // player uses once they know where they are, and the mode's
                    // own name is the thing that tells them. The rule is
                    // measured - the badge may not take more than a third of the
                    // header - and the collapsed badge keeps its name for a
                    // screen reader and its 44 px target, because an icon-only
                    // control is a different control.
                    final TextStyle labelStyle = AppTypography.textTheme.labelMedium!
                        .copyWith(color: identity.accent);
                    final bool collapsed = miniIntroBadgeCollapsed(context);
                    // One tooltip either way, and it is the accessible name: the
                    // collapsed icon carries its own, the words carry this one.
                    if (collapsed) {
                      return SizedBox(
                        width: 44,
                        height: 44,
                        child: IconButton(
                          onPressed: onReplay,
                          tooltip: MinigamesStrings.introReplay,
                          icon: Icon(
                            Icons.play_circle_outline_rounded,
                            size: 18,
                            color: identity.accent,
                          ),
                          padding: EdgeInsets.zero,
                          style: IconButton.styleFrom(
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      );
                    }
                    return Tooltip(
                      message: MinigamesStrings.introReplay,
                      child: TextButton.icon(
                        onPressed: onReplay,
                        style: TextButton.styleFrom(
                          // Not compact: compact density takes 8 off the
                          // minimum, which is how a 44 px target becomes 36.
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                          minimumSize: const Size(0, 44),
                        ),
                        icon: Icon(
                          Icons.play_circle_outline_rounded,
                          size: 18,
                          color: identity.accent,
                        ),
                        label: Text(MinigamesStrings.introReplay, style: labelStyle),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
