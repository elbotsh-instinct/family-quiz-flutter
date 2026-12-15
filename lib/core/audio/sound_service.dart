import 'package:audioplayers/audioplayers.dart';
import 'package:family_quiz/core/settings/settings_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The sounds the game makes, named for what happened rather than for a file.
///
/// A cue is the game's vocabulary; the file behind it is an asset decision. That
/// keeps a screen saying «this was right» and nothing about playback.
enum SoundCue {
  /// A tap that changed something (a choice, a start).
  tap,

  /// One second of a countdown.
  tick,

  /// The answer was right.
  correct,

  /// The answer was wrong.
  wrong,

  /// Someone won.
  win,

  /// A stamp landing — the one place the motion rules allow an overshoot.
  stamp,
}

/// What the service needs from one cue's player, and nothing else.
///
/// The service holds one of these per cue and asks it to rewind and start. The
/// type exists so a test can watch those two calls without the audio plugin:
/// the plugin needs a platform that a widget test does not have.
abstract interface class CuePlayer {
  Future<void> setReleaseMode(ReleaseMode mode);
  Future<void> setSource(Source source);
  Future<void> stop();
  Future<void> resume();
  Future<void> dispose();
}

/// The real player, behind [CuePlayer].
class PlatformCuePlayer implements CuePlayer {
  PlatformCuePlayer({AudioPlayer? player}) : _player = player ?? AudioPlayer();

  final AudioPlayer _player;

  @override
  Future<void> setReleaseMode(ReleaseMode mode) => _player.setReleaseMode(mode);

  @override
  Future<void> setSource(Source source) => _player.setSource(source);

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> resume() => _player.resume();

  @override
  Future<void> dispose() => _player.dispose();
}

/// The app's one sound and haptic service.
///
/// Three layers, in this order, for every cue: a haptic, a bundled audio file
/// when one exists, and the system sound when one does not, so a cue without a
/// file is still a haptic and a click rather than nothing.
///
/// Adding a file is two steps and no code: drop it at the path in [cueAssets]
/// and add the directory to `pubspec.yaml` assets. The next [prepare] finds it
/// and the system sound steps aside for that cue only.
///
/// Nothing here throws into a game. A missing file, a platform with no audio
/// plugin, or a haptic the device does not have is a quiet cue, not a crash.
class SoundService {
  SoundService({AssetBundle? bundle, CuePlayer Function()? newPlayer})
    : _bundle = bundle ?? rootBundle,
      _newPlayer = newPlayer ?? PlatformCuePlayer.new;

  /// The instance the app uses. A field rather than a const so a test can build
  /// one on a fake bundle and leave the real one alone.
  static SoundService instance = SoundService();

  /// Where a cue's file would live. Paths match `pubspec.yaml`; a cue with no
  /// file is expected and is not an error.
  static const Map<SoundCue, String> cueAssets = <SoundCue, String>{
    SoundCue.tap: 'assets/audio/tap.wav',
    SoundCue.tick: 'assets/audio/tick.wav',
    SoundCue.correct: 'assets/audio/correct.wav',
    SoundCue.wrong: 'assets/audio/wrong.wav',
    SoundCue.win: 'assets/audio/win.wav',
    SoundCue.stamp: 'assets/audio/stamp.wav',
  };

  final AssetBundle _bundle;

  /// Builds one player per cue. A field so a test can hand in a player it can
  /// watch; production gets the real one.
  final CuePlayer Function() _newPlayer;
  final Map<SoundCue, CuePlayer> _players = <SoundCue, CuePlayer>{};
  bool _prepared = false;

  /// Where the mute switch lives. One source for the whole app, so the sheet,
  /// the quiz and the minigames cannot disagree about whether there is sound.
  SettingsController settings = SettingsController.instance;

  /// Cues that have a real audio file behind them.
  Iterable<SoundCue> get withAudio => _players.keys;

  /// Finds the cues that have a file. Safe to call more than once: the second
  /// call is a no-op, and a failure to find a file is remembered as "no file".
  Future<void> prepare() async {
    if (_prepared) {
      return;
    }
    _prepared = true;
    for (final MapEntry<SoundCue, String> cue in cueAssets.entries) {
      final bool present = await _hasAsset(cue.value);
      if (!present) {
        continue;
      }
      try {
        final CuePlayer player = _newPlayer();
        // ReleaseMode.stop, not the package default of release. On the web a
        // released player tears its audio element down on `ended`
        // (audioplayers_web: onEnded -> release()), and the next play() then has
        // nothing to start, so a cue worked once and was silent after.
        await player.setReleaseMode(ReleaseMode.stop);
        await player.setSource(AssetSource(cue.value.replaceFirst('assets/', '')));
        _players[cue.key] = player;
      } catch (error) {
        debugPrint('sound: ${cue.value} could not be prepared ($error)');
      }
    }
  }

  /// Plays one cue. Call it with `unawaited(...)` from a tap handler.
  Future<void> play(SoundCue cue) async {
    if (settings.value.muted) {
      return;
    }
    await _haptic(cue);
    final CuePlayer? player = _players[cue];
    if (player != null) {
      try {
        // stop() rewinds, and rebuilds the element on a player that released
        // one; seek() would instead wait for a seeked event that a released
        // element never sends, and the cue would be dropped.
        await player.stop();
        await player.resume();
        return;
      } catch (error) {
        debugPrint('sound: ${cue.name} failed to play ($error)');
      }
    }
    await _system(cue);
  }

  /// Stops everything and gives the players back. Called when the audio is
  /// rebuilt or the app is closing; a game that is torn down mid-cue is silent
  /// either way.
  Future<void> dispose() async {
    for (final CuePlayer player in _players.values) {
      await player.dispose();
    }
    _players.clear();
    _prepared = false;
  }

  Future<bool> _hasAsset(String path) async {
    try {
      await _bundle.load(path);
      return true;
    } catch (error) {
      debugPrint('sound: no cue at $path ($error)');
      return false;
    }
  }

  Future<void> _haptic(SoundCue cue) async {
    try {
      switch (cue) {
        case SoundCue.tap:
        case SoundCue.tick:
          await HapticFeedback.selectionClick();
        case SoundCue.correct:
        case SoundCue.win:
          await HapticFeedback.mediumImpact();
        case SoundCue.wrong:
        case SoundCue.stamp:
          await HapticFeedback.heavyImpact();
      }
    } catch (error) {
      debugPrint('sound: no haptic for ${cue.name} ($error)');
    }
  }

  Future<void> _system(SoundCue cue) async {
    try {
      final SystemSoundType type = cue == SoundCue.wrong
          ? SystemSoundType.alert
          : SystemSoundType.click;
      await SystemSound.play(type);
    } catch (error) {
      debugPrint('sound: no system sound for ${cue.name} ($error)');
    }
  }
}
