import 'dart:async';

import 'package:family_quiz/core/audio/narration.dart';
import 'package:family_quiz/core/l10n/app_strings.dart';
import 'package:family_quiz/core/settings/settings_scope.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/lesson_controls.dart';
import 'package:material_ui/material_ui.dart';

/// One moment of a mode's explanation, as the visual body needs it.
///
/// The page owns the clock; the stage only draws. [progress] moves every frame,
/// so a stage that wants real motion has everything it needs without touching
/// the audio, the pacing or the skip.
@immutable
class ModeExplainFrame {
  const ModeExplainFrame({
    required this.title,
    required this.accent,
    required this.sentences,
    required this.index,
    required this.progress,
    required this.total,
    required this.reduceMotion,
  });

  /// The mode's own title, as its card says it.
  final String title;

  /// The mode's accent, so the explanation is recognisably that mode's room.
  final Color accent;

  /// The script split into sentences, in order.
  final List<String> sentences;

  /// Which sentence is being spoken now.
  final int index;

  /// 0 to 1 through the whole explanation.
  final double progress;

  /// How long the whole explanation runs: the recording's length, or the silent
  /// pace when there is nothing to hear.
  final Duration total;

  /// The platform's less-movement request, or the person's own switch.
  final bool reduceMotion;
}

/// Draws the explanation.
///
/// This is the seam. The page below owns the recording, the pacing, mute,
/// reduce-motion and the tap that leaves; a stage owns everything you see. A
/// mode that deserves a real motion sequence passes its own [ModeExplainStage]
/// and the audio path does not change by a line.
typedef ModeExplainStage = Widget Function(BuildContext context, ModeExplainFrame frame);

/// The modest stage the app ships: the mode's name, the words it was recorded
/// from one sentence at a time, and a rail that says the page is moving.
///
/// Deliberately plain. A mode's board is the game itself, not a picture of it,
/// and a rushed animation of a board would be worse than a page that reads
/// clearly while the host talks.
Widget modestExplainStage(BuildContext context, ModeExplainFrame frame) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Text(
        frame.title,
        style: AppTypography.textTheme.labelLarge?.copyWith(
          color: frame.accent,
          letterSpacing: 1.2,
        ),
      ),
      const Spacer(),
      AnimatedSwitcher(
        // Less movement keeps the same words: they change without travelling.
        duration: frame.reduceMotion ? Duration.zero : AppMotion.fast,
        child: Text(
          frame.sentences[frame.index],
          key: ValueKey<int>(frame.index),
          textAlign: TextAlign.center,
          style: AppTypography.textTheme.headlineMedium?.copyWith(height: 1.5),
        ),
      ),
      const Spacer(),
      // The rail is information, not decoration, so it stays with motion off: it
      // is how the reader knows the page is not stuck.
      ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: LinearProgressIndicator(
          value: frame.progress,
          minHeight: 4,
          backgroundColor: AppColors.hairline,
          color: frame.accent,
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      Text(
        AppStrings.explainSkip,
        textAlign: TextAlign.center,
        style: AppTypography.textTheme.bodySmall?.copyWith(color: AppColors.creamMuted),
      ),
    ],
  );
}

/// The explanation of a whole mode, played before the mode is entered.
///
/// This owns the part that must not drift: which clip belongs to the mode, that
/// it is the clock, that mute means silence and reduce-motion means no travel,
/// and that a tap leaves. The body is [stage], so the two modes that deserve a
/// proper motion sequence can have one without a second audio path.
Future<void> showModeExplain(
  BuildContext context, {
  required String clipId,
  required String title,
  required String script,
  required Color accent,
  ModeExplainStage? stage,
  VoidCallback? onDone,
}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (BuildContext context) => ModeExplainPage(
        clipId: clipId,
        title: title,
        script: script,
        accent: accent,
        stage: stage,
        onDone: onDone,
      ),
    ),
  );
}

class ModeExplainPage extends StatefulWidget {
  const ModeExplainPage({
    super.key,
    required this.clipId,
    required this.title,
    required this.script,
    required this.accent,
    this.stage,
    this.onDone,
  });

  /// The id the clip is filed under in [Narration.clips].
  final String clipId;

  /// The mode's own title, as its card says it.
  final String title;

  /// The words the recording is made from, in Modern Standard Arabic.
  final String script;

  /// The mode's accent, so the page is recognisably that mode's room.
  final Color accent;

  /// The visual body. Null draws [modestExplainStage].
  final ModeExplainStage? stage;

  /// Called when the explanation ends or is skipped. Null pops the route.
  final VoidCallback? onDone;

  @override
  State<ModeExplainPage> createState() => _ModeExplainPageState();
}

class _ModeExplainPageState extends State<ModeExplainPage> with SingleTickerProviderStateMixin {
  /// The pace when there is nothing to hear: one sentence every five seconds,
  /// which is slower than reading and slower than the recordings, so a family
  /// that muted the app still gets the whole explanation as text.
  static const Duration _silentPace = Duration(seconds: 5);

  late final AnimationController _controller;
  late final List<String> _sentences;

  Narrator? _narrator;
  bool _begun = false;
  bool _reduce = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _sentences = splitSentences(widget.script);
    _controller = AnimationController(vsync: this, duration: _silentPace * _sentences.length)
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
    unawaited(_start());
  }

  @override
  void dispose() {
    unawaited(_narrator?.stop());
    _narrator = null;
    _controller.dispose();
    super.dispose();
  }

  /// Plays the clip and lets it set the length of the page.
  ///
  /// Muted, unrecorded, or unplayable falls back to [_silentPace]: the words are
  /// still the explanation, so the page keeps reading rather than ending.
  Future<void> _start() async {
    final String? asset = Narration.clipFor(widget.clipId);
    if (asset != null && !Narration.isMuted()) {
      final Narrator narrator = Narration.newNarrator();
      _narrator = narrator;
      final Duration? length = await narrator.start(asset);
      if (!mounted || _finished) {
        unawaited(narrator.stop());
        return;
      }
      if (length != null && length > Duration.zero) {
        _controller.duration = length;
      }
    }
    if (!mounted || _finished) {
      return;
    }
    _controller.forward(from: 0);
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      _finish();
    }
  }

  void _finish() {
    if (_finished) {
      return;
    }
    _finished = true;
    unawaited(_narrator?.stop());
    final VoidCallback? done = widget.onDone;
    if (done != null) {
      done();
      return;
    }
    if (mounted) {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ModeExplainStage stage = widget.stage ?? modestExplainStage;
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _finish,
        child: SafeArea(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.topCenter,
                radius: 1.15,
                colors: <Color>[Color.lerp(AppColors.ink, widget.accent, .26)!, AppColors.ink],
              ),
            ),
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints box) {
                final double pad = box.maxWidth < 360 || box.maxHeight < 670 ? 8 : 18;
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: Padding(
                      padding: EdgeInsets.all(pad),
                      child: Column(
                        children: <Widget>[
                          Expanded(
                            child: RepaintBoundary(
                              child: AnimatedBuilder(
                                animation: _controller,
                                builder: (BuildContext context, Widget? child) {
                                  final int count = _sentences.length;
                                  final double at = _controller.value.clamp(0.0, 1.0);
                                  return stage(
                                    context,
                                    ModeExplainFrame(
                                      title: widget.title,
                                      accent: widget.accent,
                                      sentences: _sentences,
                                      index: (at * count).floor().clamp(0, count - 1),
                                      progress: at,
                                      total: _controller.duration ?? Duration.zero,
                                      reduceMotion: _reduce,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          LessonControls(
                            clock: _controller,
                            voice: () => _narrator,
                            color: widget.accent,
                            restart: () => _controller.forward(from: 0),
                            skip: _finish,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// The script as sentences, because a sentence is the caption.
///
/// The recording reads these words, so splitting them here is what keeps the
/// caption and the voice the same explanation instead of two versions of it.
List<String> splitSentences(String script) {
  final List<String> out = <String>[
    for (final String part in script.split('.'))
      if (part.trim().isNotEmpty) '${part.trim()}.',
  ];
  return out.isEmpty ? <String>[script] : out;
}
