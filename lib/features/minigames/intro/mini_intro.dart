import 'dart:async';

import 'package:family_quiz/core/audio/narration.dart';
import 'package:family_quiz/core/settings/settings_scope.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/lesson_controls.dart';
import 'package:family_quiz/features/minigames/intro/mini_identity.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:family_quiz/features/minigames/theme/mini_sound.dart';
import 'package:family_quiz/features/minigames/theme/mini_space.dart';
import 'package:family_quiz/features/minigames/theme/mini_theme.dart';
import 'package:family_quiz/features/minigames/widgets/mini_kit.dart';
import 'package:material_ui/material_ui.dart';

@immutable
class MiniIntroBeat {
  const MiniIntroBeat({
    required this.caption,
    required this.build,
    this.hold = const Duration(milliseconds: 2200),
    this.cue,
  });

  /// Read in about two seconds, while something moves. Short on purpose: a
  /// caption that needs a paragraph means the animation is not showing it.
  final String caption;

  /// The third argument is the stage scale: 1 is the size the piece was drawn
  /// at, larger when the stage has room, so the object carries the frame
  /// instead of floating inside it.
  final Widget Function(BuildContext context, double t, double s) build;

  final Duration hold;

  /// The sound this beat fires as it starts, from [MiniCue]. Null is silent,
  /// which is the right answer until the effects land: the hook points exist
  /// now so wiring them is a file drop, not a code change.
  final String? cue;
}

/// The explanation every mini-game opens with: motion, a caption per beat, and
/// - when the family asked for it - the recorded voice.
///
/// Rules: it runs before the game's clock does, a single tap skips it at any
/// moment, and it can be watched again from the game's own screen and from the
/// mini-games list.
///
/// The recording plays only on the explainer somebody asked for. The pass that
/// opens a game stays silent: it is the door into a round, not a lesson, and a
/// family starting a game it already knows should not have to hear the rules
/// read out every time.
class MiniIntro extends StatefulWidget {
  const MiniIntro({
    super.key,
    required this.identity,
    required this.beats,
    required this.onDone,
    this.autoPlay = true,
    this.narrate = false,
  });

  final MiniIdentity identity;
  final List<MiniIntroBeat> beats;

  /// Called once, when the last beat finishes or the player skips.
  final VoidCallback onDone;

  /// A replayed intro starts from the top; the same code path either way.
  final bool autoPlay;

  /// True for the explainer the family asked for: the clip plays and the beats
  /// are paced to it, so the voice is the clock and the sequence is as long as
  /// the recording, not the other way round.
  final bool narrate;

  @override
  State<MiniIntro> createState() => _MiniIntroState();
}

class _MiniIntroState extends State<MiniIntro> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  int _index = 0;
  bool _finished = false;

  /// The recording, once one has been started. Kept even when it turned out to
  /// have no length to pace to, so it is always stopped with the sequence.
  Narrator? _narrator;

  /// How long the recording is, once known. Null means the beats' own holds.
  Duration? _clip;

  /// The platform's less-movement request, or the person's own switch.
  bool _reduce = false;

  /// Whether the first start has happened. It belongs in
  /// [didChangeDependencies], because that is the first place a widget may read
  /// the settings and the media query; starting there also means the reduce
  /// motion answer is known before anything moves or plays.
  bool _begun = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.beats.first.hold)
      ..addStatusListener(_onStatus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = SettingsScope.reduceMotionOf(context);
    if (_begun) {
      return;
    }
    _begun = true;
    if (widget.narrate) {
      unawaited(_startNarrated());
      return;
    }
    _startSilent();
  }

  @override
  void dispose() {
    unawaited(_narrator?.stop());
    _narrator = null;
    _controller.dispose();
    super.dispose();
  }

  /// The explanation with no voice: the beats' own holds, and their cues.
  void _startSilent() {
    if (_reduce) {
      // With motion off there is nothing here to watch, and nothing to hear: the
      // explanation is over before it starts, the way the launch intro ends when
      // the platform asks for less movement. A frame late, because this runs
      // while the tree is still being built.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _finish();
        }
      });
      return;
    }
    MiniSound.fire(widget.beats.first.cue ?? MiniCue.captionIn);
    if (widget.autoPlay) {
      _controller.forward();
    }
  }

  /// The explanation with the voice: the clip is the clock.
  ///
  /// Nothing here knows a duration. The length comes from the file, so a
  /// re-record that runs longer or shorter changes the pacing without a code
  /// change. Muted, unrecorded, or unplayable falls back to the silent rules.
  Future<void> _startNarrated() async {
    final String? asset = Narration.clipFor(widget.identity.id);
    if (asset != null && !Narration.isMuted()) {
      final Narrator narrator = Narration.newNarrator();
      _narrator = narrator;
      final Duration? length = await narrator.start(asset);
      if (!mounted || _finished) {
        unawaited(narrator.stop());
        return;
      }
      if (length != null && length > Duration.zero) {
        setState(() => _clip = length);
        _controller.duration = _holdAt(0);
        MiniSound.fire(widget.beats.first.cue ?? MiniCue.captionIn);
        _controller.forward();
        return;
      }
    }
    if (!mounted || _finished) {
      return;
    }
    _startSilent();
  }

  /// How long a beat holds. Without a recording it is the beat's own hold; with
  /// one, every beat takes an equal share of the clip, so the pictures and the
  /// voice finish together.
  Duration _holdAt(int index) {
    final Duration? clip = _clip;
    if (clip == null) {
      return widget.beats[index].hold;
    }
    return Narration.holdFor(clip, widget.beats.length);
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) {
      return;
    }
    if (_index >= widget.beats.length - 1) {
      _finish();
      return;
    }
    setState(() {
      _index++;
      _controller
        ..duration = _holdAt(_index)
        ..forward(from: 0);
    });
    MiniSound.fire(widget.beats[_index].cue ?? MiniCue.captionIn);
  }

  void _finish() {
    if (_finished) {
      return;
    }
    _finished = true;
    // The voice stops with the explanation, whether it ended or was skipped.
    unawaited(_narrator?.stop());
    MiniSound.fire(MiniCue.introDone);
    widget.onDone();
  }

  /// One tap anywhere ends the explanation: a family playing five rounds should
  /// not sit through it five times.
  void _skip() {
    _controller.stop();
    MiniSound.fire(MiniCue.introSkip);
    _finish();
  }

  @override
  Widget build(BuildContext context) {
    // Clamped: a rebuilt stage can hand a shorter list than the one the
    // index was counted on, and an out-of-range read would throw mid-beat.
    final MiniIntroBeat beat = widget.beats[_index.clamp(0, widget.beats.length - 1)];
    final MiniIdentity id = widget.identity;
    final MiniTheme theme = kMiniThemes[id.id]!;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _skip,
      // The game's own space, not a shared dark field: the room is the first
      // thing that tells one game from another.
      child: MiniSpaceLayer(
        theme: theme,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.md,
              AppSpacing.gutter,
              AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      MinigamesStrings.introLabel,
                      style: AppTypography.textTheme.labelLarge?.copyWith(
                        color: id.accent,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const Spacer(),
                    _dots(id),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                // The stage is the frame: it takes every pixel between the
                // header and the caption, and the objects on it are sized from
                // that height. A small diagram centred in a dark field is what
                // this replaced.
                Expanded(
                  child: LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints c) {
                      final double scale = (c.maxHeight / 360).clamp(
                        .78,
                        (c.maxWidth / 190).clamp(1.0, 2.2),
                      );
                      return SizedBox(
                        width: c.maxWidth,
                        height: c.maxHeight,
                        child: AnimatedBuilder(
                          animation: _controller,
                          builder: (BuildContext context, Widget? child) {
                            // Less movement keeps the same pictures and the
                            // same captions, drawn at their finished state: the
                            // explanation still arrives, it just does not move.
                            final double t = _reduce ? 1.0 : _controller.value;
                            final double enter = Curves.easeOutQuart.transform(
                              (t * 5).clamp(0.0, 1.0),
                            );
                            return Transform.translate(
                              offset: Offset((_index.isEven ? 1 : -1) * (1 - enter) * 22, 0),
                              child: IgnorePointer(child: beat.build(context, t, scale)),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  height: 64,
                  child: AnimatedSwitcher(
                    duration: _reduce ? Duration.zero : AppMotion.fast,
                    child: Text(
                      beat.caption,
                      key: ValueKey<String>(beat.caption),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: AppTypography.textTheme.headlineMedium?.copyWith(
                        color: theme.captionInk ?? AppColors.cream,
                        height: 1.35,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (widget.narrate)
                  LessonControls(
                    clock: _controller,
                    voice: () => _narrator,
                    color: id.accent,
                    chapter: _index,
                    count: widget.beats.length,
                    skip: _skip,
                    restart: () {
                      setState(() => _index = 0);
                      _controller
                        ..duration = _holdAt(0)
                        ..forward(from: 0);
                    },
                  )
                else
                  Text(
                    MinigamesStrings.introSkip,
                    textAlign: TextAlign.center,
                    style: AppTypography.textTheme.bodySmall?.copyWith(
                      color: theme.captionMuted ?? AppColors.creamMuted,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Where the player is in the explanation, so the length is never a surprise.
  Widget _dots(MiniIdentity id) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < widget.beats.length; i++)
          Container(
            width: i == _index ? 18 : 6,
            height: 6,
            margin: const EdgeInsets.only(left: AppSpacing.xs),
            decoration: BoxDecoration(
              color: i <= _index ? id.accent : AppColors.hairlineStrong,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// The pieces an intro is built from.
//
// Every one of them is the game's own object, moved: a plate drops in, a clock
// spends itself, a chip pops, a token walks. Nothing here is a screenshot.
// ---------------------------------------------------------------------------

/// A child that rises and fades in over the first 40% of a beat.

Widget demoRise(double t, Curve curve, Widget child, {double dy = 18, double s = 1}) {
  // A curve like easeOutBack overshoots past 1 on purpose; opacity cannot, so
  // the fade is clamped while the travel keeps its overshoot.
  final double p = curve.transform((t / 0.4).clamp(0.0, 1.0));
  return Opacity(
    opacity: p.clamp(0.0, 1.0),
    child: Transform.translate(offset: Offset(0, dy * s * (1 - p)), child: child),
  );
}

/// A pulse that says «here, now»: a ring that swells and fades.
class DemoTapRing extends StatelessWidget {
  const DemoTapRing({super.key, required this.t, required this.colour, this.size = 54});

  final double t;
  final Color colour;
  final double size;

  @override
  Widget build(BuildContext context) {
    final double p = Curves.easeOut.transform((t * 1.6).clamp(0.0, 1.0));
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Container(
            width: size * (0.4 + 0.6 * p),
            height: size * (0.4 + 0.6 * p),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: colour.withValues(alpha: 0.9 * (1 - p)), width: 2),
            ),
          ),
          Container(
            width: size * 0.28,
            height: size * 0.28,
            decoration: BoxDecoration(shape: BoxShape.circle, color: colour.withValues(alpha: 0.9)),
          ),
        ],
      ),
    );
  }
}

/// The game's plate, dropped in and then held.
class DemoPlate extends StatelessWidget {
  const DemoPlate({
    super.key,
    required this.t,
    required this.identity,
    required this.text,
    this.size = 64,
    this.label,
    this.s = 1,
  });

  final double t;
  final MiniIdentity identity;
  final String text;
  final double size;
  final String? label;
  final double s;

  @override
  Widget build(BuildContext context) {
    return demoRise(
      t,
      identity.curve,
      s: s,
      MiniPlate(
        label: label,
        surface: Color.lerp(AppColors.surfaceRaised, identity.accent, 0.10),
        border: identity.accent.withValues(alpha: 0.55),
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg * s, vertical: AppSpacing.sm * s),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: AppTypography.textTheme.displayMedium?.copyWith(
            fontSize: size * s,
            color: AppColors.cream,
            height: 1.1,
          ),
        ),
      ),
    );
  }
}

/// The clock, spending itself across the beat.
class DemoClock extends StatelessWidget {
  const DemoClock({
    super.key,
    required this.t,
    required this.identity,
    this.total = 10,
    this.size = 92,
    this.s = 1,
  });

  final double t;
  final MiniIdentity identity;
  final int total;
  final double size;
  final double s;

  @override
  Widget build(BuildContext context) {
    final int left = (total * (1 - t)).ceil().clamp(0, total);
    return demoRise(
      t,
      identity.curve,
      s: s,
      MiniClock(left: left, total: total, size: size * s),
    );
  }
}

/// Chips popping one after the other, so a list reads as a sequence.
class DemoChips extends StatelessWidget {
  const DemoChips({
    super.key,
    required this.t,
    required this.identity,
    required this.labels,
    this.accentAt = 0,
    this.s = 1,
  });

  final double t;
  final MiniIdentity identity;
  final List<String> labels;
  final int accentAt;
  final double s;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: AppSpacing.sm * s,
      runSpacing: AppSpacing.sm * s,
      children: <Widget>[
        for (int i = 0; i < labels.length; i++)
          Builder(
            builder: (BuildContext context) {
              final double from = 0.12 * i;
              final double p = identity.curve.transform(((t - from) / 0.35).clamp(0.0, 1.0));
              return Opacity(
                opacity: p.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: 0.7 + 0.3 * p,
                  child: MiniChip(
                    label: labels[i],
                    accent: i == accentAt,
                    scale: s,
                    onLight: kMiniThemes[identity.id]!.light,
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

/// A lane with a token walking it: the road, and any game where someone moves.
class DemoLane extends StatelessWidget {
  const DemoLane({
    super.key,
    required this.t,
    required this.identity,
    this.steps = 8,
    this.back = false,
    this.s = 1,
  });

  final double t;
  final MiniIdentity identity;
  final int steps;

  /// A wrong answer walks backwards instead of forwards.
  final bool back;
  final double s;

  @override
  Widget build(BuildContext context) {
    final double p = identity.curve.transform(t.clamp(0.0, 1.0));
    final double at = back ? 0.65 - 0.35 * p : 0.08 + 0.84 * p;
    final double token = 30 * s;
    return SizedBox(
      height: 92 * s,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Row(
            children: <Widget>[
              for (int i = 0; i < steps; i++)
                Expanded(
                  child: Container(
                    height: (2 * s).clamp(2.0, 6.0),
                    margin: EdgeInsets.symmetric(horizontal: 3 * s),
                    color: i.isEven ? AppColors.hairlineStrong : Colors.transparent,
                  ),
                ),
            ],
          ),
          Align(
            alignment: Alignment(at * 2 - 1, 0),
            child: Container(
              width: token,
              height: token,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: identity.accent,
                boxShadow: <BoxShadow>[
                  BoxShadow(color: identity.accent.withValues(alpha: 0.5), blurRadius: 18 * s),
                ],
              ),
              child: Icon(
                Icons.directions_walk_rounded,
                size: 18 * s,
                color: const Color(0xFF1A120C),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Two buttons facing each other, one of them being tapped.
class DemoPair extends StatelessWidget {
  const DemoPair({
    super.key,
    required this.t,
    required this.identity,
    required this.labels,
    this.tapAt = 0,
    this.far = true,
    this.s = 1,
  });

  final double t;
  final MiniIdentity identity;
  final List<String> labels;
  final int tapAt;

  /// The second button is turned half a turn, because the other player is
  /// sitting across the phone.
  final bool far;
  final double s;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        for (int i = 0; i < labels.length; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.sm * s),
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  demoRise(
                    t,
                    identity.curve,
                    s: s,
                    SizedBox(
                      height: 84 * s,
                      child: MiniFacing(
                        far: far && i == 1,
                        child: MiniAction(
                          label: labels[i],
                          primary: i == tapAt,
                          scale: s,
                          onTap: () {},
                        ),
                      ),
                    ),
                  ),
                  // The tap sits at the corner of the button like a fingertip,
                  // not over its face: a ring in the middle hides the word the
                  // button is there to say.
                  if (i == tapAt && t > 0.3)
                    Positioned(
                      right: AppSpacing.xs * s,
                      bottom: AppSpacing.xs * s,
                      child: IgnorePointer(
                        child: DemoTapRing(t: t, colour: identity.accent, size: 38 * s),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// A grid of cells filling in: the bus, and any game played on a board.
class DemoGrid extends StatelessWidget {
  const DemoGrid({
    super.key,
    required this.t,
    required this.identity,
    required this.cells,
    this.s = 1,
  });

  final double t;
  final MiniIdentity identity;
  final List<String> cells;
  final double s;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: AppSpacing.sm * s,
      runSpacing: AppSpacing.sm * s,
      children: <Widget>[
        for (int i = 0; i < cells.length; i++)
          Builder(
            builder: (BuildContext context) {
              final double p = identity.curve.transform(((t - 0.08 * i) / 0.4).clamp(0.0, 1.0));
              final bool filled = p > 0.35;
              return Container(
                width: 84 * s,
                height: 56 * s,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: filled
                      ? Color.lerp(AppColors.surfaceRaised, identity.accent, 0.22)
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: filled ? identity.accent : AppColors.hairline),
                ),
                child: Opacity(
                  opacity: filled ? 1 : 0.35,
                  child: Text(
                    cells[i],
                    style: AppTypography.textTheme.titleLarge?.copyWith(
                      color: filled ? AppColors.cream : AppColors.creamMuted,
                      fontSize: (AppTypography.textTheme.titleLarge?.fontSize ?? 20) * s,
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

/// Words stacking as they are said: the chain, and the turn game.
class DemoWords extends StatelessWidget {
  const DemoWords({
    super.key,
    required this.t,
    required this.identity,
    required this.words,
    this.strike = false,
    this.s = 1,
  });

  final double t;
  final MiniIdentity identity;
  final List<String> words;

  /// The last word is a repeat, so it gets struck out.
  final bool strike;
  final double s;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < words.length; i++)
          Builder(
            builder: (BuildContext context) {
              final double from = 0.1 * i;
              final double p = identity.curve.transform(((t - from) / 0.3).clamp(0.0, 1.0));
              final bool last = i == words.length - 1;
              final bool struck = strike && last && t > 0.62;
              return Opacity(
                opacity: p.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, 14 * s * (1 - p)),
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 3 * s),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(
                          words[i],
                          style: AppTypography.textTheme.headlineLarge?.copyWith(
                            color: struck
                                ? AppColors.creamMuted
                                : (last ? identity.accent : AppColors.cream),
                            fontSize: (AppTypography.textTheme.headlineLarge?.fontSize ?? 32) * s,
                            decoration: struck ? TextDecoration.lineThrough : null,
                            decorationColor: const Color(0xFFD9614F),
                            decorationThickness: 3,
                          ),
                        ),
                        if (last && !struck) ...<Widget>[
                          SizedBox(width: AppSpacing.sm * s),
                          Icon(Icons.check_rounded, size: 22 * s, color: identity.accent),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

/// A number swinging up and stopping: the auction's own movement.
class DemoRaise extends StatelessWidget {
  const DemoRaise({
    super.key,
    required this.t,
    required this.identity,
    required this.values,
    this.s = 1,
  });

  final double t;
  final MiniIdentity identity;
  final List<int> values;
  final double s;

  @override
  Widget build(BuildContext context) {
    final double p = (t / 0.85).clamp(0.0, 1.0);
    final int at = (p * (values.length - 1)).round().clamp(0, values.length - 1);
    final double settle = t > 0.85 ? 1 : 0;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        demoRise(
          t,
          identity.curve,
          s: s,
          MiniPlate(
            label: MinigamesStrings.introBidLabel,
            surface: Color.lerp(AppColors.surfaceRaised, identity.accent, 0.12),
            border: identity.accent.withValues(alpha: 0.6),
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.xxl * s,
              vertical: AppSpacing.xs * s,
            ),
            child: Text(
              MinigamesStrings.introNumber(values[at]),
              textAlign: TextAlign.center,
              style: AppTypography.textTheme.displayLarge?.copyWith(
                fontSize: 84 * s,
                color: AppColors.cream,
                height: 1.05,
              ),
            ),
          ),
        ),
        SizedBox(height: AppSpacing.sm * s),
        Opacity(
          opacity: settle.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: 0.8 + 0.2 * settle,
            child: MiniChip(
              label: MinigamesStrings.introStop,
              accent: true,
              scale: s,
              onLight: kMiniThemes[identity.id]!.light,
            ),
          ),
        ),
      ],
    );
  }
}
