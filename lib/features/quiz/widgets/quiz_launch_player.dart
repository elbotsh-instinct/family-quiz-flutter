import 'dart:async';

import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_exit_guard.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_launch_intro.dart';
import 'package:flutter/services.dart' show AssetManifest, rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

/// The launch intro with the studio's rendered film in front of the hand-built
/// animation, and the animation as the thing that guarantees a picture.
///
/// The rule this widget exists to keep: the intro never waits on the video. The
/// animation is mounted from the first frame and runs whether or not the file
/// ever arrives, so there is no blank screen and no spinner between the tap and
/// the first moving pixel. The film is an overlay that either shows up or does
/// not.
///
/// The wait for the file is bounded by [patience] rather than only by a
/// try-catch, because a decode that is merely slow looks identical to a hang:
/// `initialize()` can sit there for seconds without throwing. When it misses the
/// deadline the controller is thrown away and the animation simply carries on
/// from where it already is - it was never paused, so nothing has to restart.
class QuizLaunchPlayer extends StatefulWidget {
  const QuizLaunchPlayer({
    super.key,
    required this.picked,
    required this.rows,
    required this.onDone,
    this.short = false,
    this.muted = false,
  });

  final int picked;
  final int rows;
  final bool short;
  final bool muted;
  final VoidCallback onDone;

  /// Where the studio's render is read from. A missing file is not an error
  /// here, it is the normal state until they deliver.
  static const String asset = 'assets/intro/launch_intro.mp4';

  /// Longer than a local file needs, shorter than a person notices.
  static const Duration patience = Duration(milliseconds: 700);

  @override
  State<QuizLaunchPlayer> createState() => _QuizLaunchPlayerState();
}

class _QuizLaunchPlayerState extends State<QuizLaunchPlayer> {
  VideoPlayerController? _video;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    // The short cut is the animation's own; there is one rendered film, and it
    // is the full sequence.
    if (!widget.short) {
      unawaited(_prepare());
    }
  }

  /// Is the film in the bundle at all?
  ///
  /// Checked before any controller is built, so the usual case today - no film
  /// yet - costs one manifest lookup and never touches the video plugin. That
  /// also keeps widget tests honest: an app that has no film must not open a
  /// platform channel to find out.
  Future<bool> _assetExists() async {
    try {
      final AssetManifest manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      return manifest.listAssets().contains(QuizLaunchPlayer.asset);
    } catch (_) {
      return false;
    }
  }

  Future<void> _prepare() async {
    if (!await _assetExists()) {
      return;
    }
    final VideoPlayerController controller = VideoPlayerController.asset(QuizLaunchPlayer.asset);
    try {
      await controller.initialize().timeout(QuizLaunchPlayer.patience);
    } catch (_) {
      // Missing file, unsupported codec, or a decode that will not make the
      // deadline. The animation has been on screen the whole time; there is
      // nothing to swap and nothing to wait for.
      unawaited(controller.dispose().catchError((Object _) {}));
      return;
    }
    if (!mounted || _done) {
      unawaited(controller.dispose().catchError((Object _) {}));
      return;
    }
    // The animation keeps the sound: it is the same track the studio matched its
    // frames to, and playing both would double it.
    await controller.setVolume(0);
    if (!mounted || _done) {
      unawaited(controller.dispose().catchError((Object _) {}));
      return;
    }
    controller.addListener(_onVideo);
    unawaited(controller.play().catchError((Object _) {}));
    setState(() => _video = controller);
  }

  void _onVideo() {
    final VideoPlayerController? controller = _video;
    if (controller == null) {
      return;
    }
    final VideoPlayerValue value = controller.value;
    if (value.hasError) {
      _drop();
      return;
    }
    if (value.isCompleted) {
      _finish();
    }
  }

  void _drop() {
    final VideoPlayerController? controller = _video;
    if (controller == null) {
      return;
    }
    controller.removeListener(_onVideo);
    unawaited(controller.dispose().catchError((Object _) {}));
    if (!mounted) {
      _video = null;
      return;
    }
    setState(() => _video = null);
  }

  void _finish() {
    if (_done) {
      return;
    }
    _done = true;
    _drop();
    widget.onDone();
  }

  @override
  void dispose() {
    _done = true;
    final VideoPlayerController? controller = _video;
    _video = null;
    if (controller != null) {
      controller.removeListener(_onVideo);
      unawaited(controller.dispose().catchError((Object _) {}));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final VideoPlayerController? video = _video;
    // The intro is the one part of the mode that is its own route: the mode's
    // guard sits under it, so a back press here used to close the intro without
    // asking and land the family on the board with the film cut off. It asks
    // now, in the mode's own words, for as long as the intro is running. Once
    // it finishes `_done` is set and the route pops straight away, so there is
    // no moment where the guard holds something with nothing left to keep.
    return QuizExitGuard(
      guard: !_done,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          QuizLaunchIntro(
            picked: widget.picked,
            rows: widget.rows,
            short: widget.short,
            muted: widget.muted,
            onDone: _finish,
          ),
          if (video != null)
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  color: AppColors.ink,
                  child: FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox(
                      width: video.value.size.width,
                      height: video.value.size.height,
                      child: VideoPlayer(video),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
