import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:family_quiz/core/settings/settings_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The recorded explanations the app plays, and the one player that carries
/// them.
///
/// Two kinds of explanation use this: the mini-games' beat sequences (see
/// `features/minigames/intro/mini_intro.dart`) and the two whole modes, whose
/// page is `core/widgets/mode_explain_page.dart`. In both, the explainer is a
/// live sequence rather than a video, so there is no frame to seek and no track
/// to sync to: **the clip is the clock**. However long the recording runs is how
/// long the explanation runs, and each caption takes an equal share of it.
///
/// A clip that is absent, muted, or unplayable is silence, and the explanation
/// falls back to its own pace. Nothing is blocked on audio, and a clip nobody
/// has recorded yet cannot break a screen.
abstract final class Narration {
  /// Where each explanation's clip lives, keyed by the id of the thing it
  /// explains: a mini-game id, or a mode id.
  ///
  /// The names follow the rest of assets/audio: lowercase, snake_case, `.wav`,
  /// and the id itself. The folder is already declared in `pubspec.yaml`, so a
  /// file dropped in is found with no code change.
  static const Map<String, String> clips = <String, String>{
    // The eight mini-games.
    'road': 'assets/audio/explain_road.wav',
    'tf': 'assets/audio/explain_tf.wav',
    'buzz': 'assets/audio/explain_buzz.wav',
    'bid': 'assets/audio/explain_bid.wav',
    'mara': 'assets/audio/explain_mara.wav',
    'chain': 'assets/audio/explain_chain.wav',
    'who': 'assets/audio/explain_who.wav',
    'bus': 'assets/audio/explain_bus.wav',
    // The two modes that have an explanation of their own.
    'quiz': 'assets/audio/explain_quiz.wav',
    'millionaire': 'assets/audio/explain_millionaire.wav',
  };

  /// The clip for one game or mode, or null when it is explained in silence.
  static String? clipFor(String id) => clips[id];

  /// Whether the app may make a sound at all.
  ///
  /// The one settings switch, read here rather than at each call site, so the
  /// narration cannot disagree with the cues. A function so a test can say the
  /// answer without touching the real store.
  static bool Function() isMuted = () => SettingsController.instance.value.muted;

  /// Builds a player. A field so a test can watch what was started without a
  /// platform that has an audio plugin.
  static Narrator Function() newNarrator = AudioNarrator.new;

  /// How long each of [count] captions holds when the recording is [length].
  ///
  /// An even split, because the script has three sentences and the pictures are
  /// three to five: it keeps the last caption on screen while the voice lands
  /// the last line, and no caption outlives the voice.
  static Duration holdFor(Duration length, int count) {
    if (count <= 0) {
      return Duration.zero;
    }
    return Duration(milliseconds: length.inMilliseconds ~/ count);
  }
}

/// What an explainer needs from a recording: start it, say how long it is, and
/// stop it when the player leaves.
abstract interface class Narrator {
  /// Starts [asset] and returns its length, or null when there is nothing to
  /// hear. Never throws, and never leaves a half-started player behind.
  Future<Duration?> start(String asset);

  /// Stops playback. Safe to call twice, and safe after a failed [start].
  Future<void> stop();
}

/// A player that can start a clip without first learning how long it is.
///
/// [Narrator.start] waits for the file to report its length before it resumes,
/// because both of its callers pace their own captions by that number and a
/// voice running against a clock that started earlier than the captions is worse
/// than silence. A caller that only wants the sound - the mini-games'
/// explanations, which play over an arrival that has its own clock - does not
/// need to wait, and waiting is what put a few hundred milliseconds of silence
/// in front of the board.
///
/// Kept as a second interface rather than a change to [Narrator] so the two
/// paced call sites and the fakes in their tests stay exactly as they are. A
/// player that does not implement this still works: it is started through
/// [Narrator.start], length and all.
abstract interface class ImmediateNarrator implements Narrator {
  /// Starts [asset] now, without waiting to learn how long it is.
  ///
  /// Returns whether anything is playing. Never throws, and never leaves a
  /// half-started player behind.
  Future<bool> playNow(String asset);
}

/// The real player: one audioplayers player per explanation.
class AudioNarrator implements ImmediateNarrator {
  AudioPlayer? _player;

  /// How long to wait for the file to report its own length before giving up.
  ///
  /// A clip we cannot measure is a clip we cannot pace the explanation to, and a
  /// voice over the wrong pacing is worse than the silent version: past this,
  /// the explanation runs silent instead of guessing.
  static const Duration lengthTimeout = Duration(milliseconds: 2000);

  @override
  Future<bool> playNow(String asset) async {
    if (!await _hasAsset(asset)) {
      return false;
    }
    try {
      final AudioPlayer player = AudioPlayer();
      _player = player;
      // The same ReleaseMode.stop as [start], for the same reason: a released
      // player tears its audio element down and the next play has nothing to
      // start.
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setSource(AssetSource(asset.replaceFirst('assets/', '')));
      // Resumed before the length is known, which is the whole point: the sound
      // is what the caller wanted, and the number was only ever for pacing.
      await player.resume();
      return true;
    } catch (error) {
      debugPrint('narration: $asset could not be started ($error)');
      await stop();
      return false;
    }
  }

  @override
  Future<Duration?> start(String asset) async {
    if (!await _hasAsset(asset)) {
      return null;
    }
    final Completer<Duration?> length = Completer<Duration?>();
    StreamSubscription<Duration>? reading;
    try {
      final AudioPlayer player = AudioPlayer();
      _player = player;
      reading = player.onDurationChanged.listen((Duration value) {
        if (!length.isCompleted && value > Duration.zero) {
          length.complete(value);
        }
      });
      // ReleaseMode.stop, not the package default of release: on the web a
      // released player tears its audio element down and the next play has
      // nothing to start. The same note is on the cue player in
      // core/audio/sound_service.dart, for the same reason.
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setSource(AssetSource(asset.replaceFirst('assets/', '')));
      final Duration? known = await length.future.timeout(lengthTimeout, onTimeout: () => null);
      if (known == null) {
        await stop();
        return null;
      }
      // Started only once the length is known, so the explanation is never
      // running against a clock that started earlier than the voice.
      await player.resume();
      return known;
    } catch (error) {
      debugPrint('narration: $asset could not be started ($error)');
      await stop();
      return null;
    } finally {
      // The length is read once and then the file has nothing left to tell us, so
      // the subscription goes with the answer instead of living as long as the
      // player does.
      await reading?.cancel();
    }
  }

  Future<void> control({required bool paused, required bool restart}) async {
    final AudioPlayer? player = _player;
    if (player == null) return;
    try {
      if (restart) await player.seek(Duration.zero);
      if (player != _player) return;
      if (paused) {
        await player.pause();
      } else {
        await player.resume();
      }
    } catch (error) {
      debugPrint('narration: playback interrupted ($error)');
      await stop();
    }
  }

  @override
  Future<void> stop() async {
    final AudioPlayer? player = _player;
    _player = null;
    if (player == null) {
      return;
    }
    try {
      await player.stop();
      await player.dispose();
    } catch (error) {
      debugPrint('narration: could not stop cleanly ($error)');
    }
  }

  Future<bool> _hasAsset(String path) async {
    try {
      await rootBundle.load(path);
      return true;
    } catch (error) {
      debugPrint('narration: no clip at $path ($error)');
      return false;
    }
  }
}
