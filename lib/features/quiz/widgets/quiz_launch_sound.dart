import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

/// The launch intro's sound, behind an interface.
///
/// The intro is the only screen in the app that makes a noise, and audioplayers
/// is the only package that does it. Keeping both behind this interface means
/// the package appears in exactly one file, a test can run the intro without an
/// audio plugin at all, and swapping the audio package later is one file rather
/// than a hunt.
abstract interface class LaunchSound {
  /// Fire and forget: the picture must never wait on the audio.
  void play(String asset);

  Future<void> stop();
}

/// The real one: one player, built on the first sound and reused.
class AudioLaunchSound implements LaunchSound {
  AudioPlayer? _player;

  @override
  void play(String asset) {
    // Guarded on purpose. A platform with no audio implementation - a widget
    // test, a build without the plugin - throws from the player's own
    // construction on a future nobody awaits, and that lands as an unhandled
    // error that fails whatever screen is on top. A device with no audio should
    // play the intro silently, not fail it.
    unawaited(
      runZonedGuarded(
        () async {
          final AudioPlayer player = _player ??= AudioPlayer();
          await player.play(AssetSource(asset), volume: 1);
        },
        (Object error, StackTrace stack) {
          // Silent intro. The picture is the point.
        },
      ),
    );
  }

  @override
  Future<void> stop() async {
    final AudioPlayer? player = _player;
    if (player == null) {
      return;
    }
    try {
      await player.stop();
    } catch (_) {
      // Nothing to stop, or no audio to stop it with.
    }
  }
}

/// For tests and for anything that must stay quiet.
class SilentLaunchSound implements LaunchSound {
  const SilentLaunchSound();

  @override
  void play(String asset) {}

  @override
  Future<void> stop() async {}
}

/// The sound the intro uses.
///
/// A library-level default rather than a constructor argument on every call
/// site: the intro is pushed from one place in the app, and the thing a test
/// needs to replace is the platform, not one widget.
LaunchSound launchSound = AudioLaunchSound();
