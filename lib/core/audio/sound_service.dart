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

  /// Someone won: the room erupts.
  win,

  /// A stamp landing — the one place the motion rules allow an overshoot.
  stamp,

  // ---- The mini-games' fifteen effects.
  //
  // Each one is a file in assets/audio. Which moment plays which is the
  // mini-games' business, in features/minigames/theme/mini_sound.dart; this
  // list only says what the app can play.

  /// A palm flat on a desk.
  fxSlap,

  /// A hammer coming down.
  fxKnock,

  /// A rubber stamp pressed onto paper.
  fxPress,

  /// A card turned and handed over.
  fxPageTurn,

  /// A tile laid into a row.
  fxTile,

  /// A stone set down on a table.
  fxStone,

  /// One second of a countdown.
  fxTick,

  /// A right answer: one small bell.
  fxRing,

  /// A wrong answer: a thud under the plate.
  fxThud,

  /// A buzzer under a thumb.
  fxBuzzPress,

  /// One step onto a cell.
  fxStep,

  /// A plate flipping over.
  fxFlip,

  /// A pen crossing paper.
  fxPen,

  /// Lighter than a button: a light coming on.
  fxClick,

  /// The buzzer for a word that was wrong.
  fxBuzzWrong,

  /// A short comic vehicle horn: a wrong answer on the road.
  fxHornWrong,

  /// A hand coming down on the desk: «أوقف».
  fxWoodenStop,

  // ---- The Millionaire's own four.
  //
  // The mode named its beats for a whole build while core had no audio, and
  // three of them - the room, the phone, the sting under a wrong answer - are
  // sounds no mini-game had a use for. They live here because the app has one
  // audio service, not one per mode.

  /// The room erupting: a run banked, or won.
  applause,

  /// The room before it reacts: the audience lifeline is open.
  crowdMurmur,

  /// The room settling: the poll's bars have filled.
  crowdSettle,

  /// A phone ringing: the phone-a-friend lifeline.
  phoneRing,

  /// A wrong answer: two falling notes under the verdict.
  stingWrong,
  question,
  lock,
  reveal,
  climb,
  help,
  fall,
  slot,
  sheet,
  palm,
  cheer,
  board,
  timeout,
  finale,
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
    SoundCue.tap: 'assets/audio/show_tap.wav',
    SoundCue.tick: 'assets/audio/show_tick.wav',
    SoundCue.correct: 'assets/audio/show_correct.wav',
    SoundCue.wrong: 'assets/audio/show_wrong.wav',
    SoundCue.win: 'assets/audio/ml_fx_win_sting.wav',
    SoundCue.stamp: 'assets/audio/stamp.wav',
    SoundCue.fxSlap: 'assets/audio/ml_fx_paddle_slap.wav',
    SoundCue.fxKnock: 'assets/audio/ml_fx_hammer_knock.wav',
    SoundCue.fxPress: 'assets/audio/ml_fx_stamp_press.wav',
    SoundCue.fxPageTurn: 'assets/audio/ml_fx_paper_turn.wav',
    SoundCue.fxTile: 'assets/audio/ml_fx_tile_click.wav',
    SoundCue.fxStone: 'assets/audio/ml_fx_stone_click.wav',
    SoundCue.fxTick: 'assets/audio/ml_fx_tick.wav',
    SoundCue.fxRing: 'assets/audio/ml_fx_ring_right.wav',
    SoundCue.fxThud: 'assets/audio/ml_fx_thud_wrong.wav',
    SoundCue.fxBuzzPress: 'assets/audio/ml_fx_button_press.wav',
    SoundCue.fxStep: 'assets/audio/ml_fx_step_cell.wav',
    SoundCue.fxFlip: 'assets/audio/ml_fx_card_turn.wav',
    SoundCue.fxPen: 'assets/audio/ml_fx_pen_paper.wav',
    SoundCue.fxClick: 'assets/audio/ml_fx_light_click.wav',
    SoundCue.fxBuzzWrong: 'assets/audio/ml_fx_buzzer_wrong.wav',
    SoundCue.fxHornWrong: 'assets/audio/ml_fx_horn_wrong.wav',
    SoundCue.fxWoodenStop: 'assets/audio/ml_fx_wooden_stop.wav',
    SoundCue.applause: 'assets/audio/applause.wav',
    SoundCue.crowdMurmur: 'assets/audio/crowd_murmur.wav',
    SoundCue.crowdSettle: 'assets/audio/crowd_settle.wav',
    SoundCue.phoneRing: 'assets/audio/phone_ring.wav',
    SoundCue.stingWrong: 'assets/audio/sting_wrong.wav',
    SoundCue.question: 'assets/audio/show_question.wav',
    SoundCue.lock: 'assets/audio/show_lock.wav',
    SoundCue.reveal: 'assets/audio/show_reveal.wav',
    SoundCue.climb: 'assets/audio/show_climb.wav',
    SoundCue.help: 'assets/audio/show_help.wav',
    SoundCue.fall: 'assets/audio/show_fall.wav',
    SoundCue.slot: 'assets/audio/show_slot.wav',
    SoundCue.sheet: 'assets/audio/show_sheet.wav',
    SoundCue.palm: 'assets/audio/show_palm.wav',
    SoundCue.cheer: 'assets/audio/show_cheer.wav',
    SoundCue.board: 'assets/audio/show_board.wav',
    SoundCue.timeout: 'assets/audio/show_timeout.wav',
    SoundCue.finale: 'assets/audio/show_finale.wav',
  };

  final AssetBundle _bundle;

  /// Builds one player per cue. A field so a test can hand in a player it can
  /// watch; production gets the real one.
  final CuePlayer Function() _newPlayer;
  final Map<SoundCue, CuePlayer> _players = <SoundCue, CuePlayer>{};
  bool _prepared = false;

  /// The pass that is running, so two callers share one pass instead of the
  /// second one being told "done" while the first is still building players.
  Future<void>? _preparing;

  /// Cues with no file in the bundle. Remembered so a cue that has no sound
  /// does not cost a bundle lookup on every tap.
  final Set<SoundCue> _noFile = <SoundCue>{};

  /// Where the mute switch lives. One source for the whole app, so the sheet,
  /// the quiz and the minigames cannot disagree about whether there is sound.
  SettingsController settings = SettingsController.instance;

  /// Cues that have a real audio file behind them.
  Iterable<SoundCue> get withAudio => _players.keys;

  /// Finds the cues that have a file. Safe to call more than once, and safe to
  /// call twice at the same time: the second caller waits on the pass that is
  /// already running rather than being told the work is done. That race is how
  /// a tap in the first moments of the app got a system click while the boot
  /// pass was still building players.
  Future<void> prepare() {
    if (_prepared) {
      return Future<void>.value();
    }
    return _preparing ??= _prepareOnce();
  }

  Future<void> _prepareOnce() async {
    try {
      for (final MapEntry<SoundCue, String> cue in cueAssets.entries) {
        await _buildPlayer(cue.key, cue.value);
      }
      // Only now is the pass finished. A pass that failed half way leaves this
      // false, so the next play can heal the cue it needed instead of the app
      // staying quiet for the rest of the session.
      _prepared = true;
    } finally {
      _preparing = null;
    }
  }

  /// Builds one cue's player, or remembers that there is nothing to build.
  final Map<SoundCue, Future<CuePlayer?>> _loading = <SoundCue, Future<CuePlayer?>>{};
  final Map<SoundCue, int> _requests = <SoundCue, int>{};
  int _generation = 0;

  Future<CuePlayer?> _buildPlayer(SoundCue cue, String asset) {
    final CuePlayer? cached = _players[cue];
    if (cached != null || _noFile.contains(cue)) {
      return Future<CuePlayer?>.value(cached);
    }
    return _loading.putIfAbsent(
      cue,
      () => _load(cue, asset).whenComplete(() {
        _loading.removeWhere((SoundCue key, _) => key == cue);
      }),
    );
  }

  Future<CuePlayer?> _load(SoundCue cue, String asset) async {
    final bool present = await _hasAsset(asset);
    if (!present) {
      _noFile.add(cue);
      return null;
    }
    CuePlayer? player;
    try {
      player = _newPlayer();
      // ReleaseMode.stop, not the package default of release. On the web a
      // released player tears its audio element down on `ended`
      // (audioplayers_web: onEnded -> release()), and the next play() then has
      // nothing to start, so a cue worked once and was silent after.
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setSource(AssetSource(asset.replaceFirst('assets/', '')));
      _players[cue] = player;
      return player;
    } catch (error) {
      if (player != null) await _release(player);
      debugPrint('sound: $asset could not be prepared ($error)');
      return null;
    }
  }

  /// Plays one cue. Call it with `unawaited(...)` from a tap handler.
  Future<void> play(SoundCue cue) async {
    if (settings.value.muted) {
      return;
    }
    final int generation = _generation;
    final int request = (_requests[cue] ?? 0) + 1;
    _requests[cue] = request;
    bool stale() => generation != _generation || settings.value.muted || _requests[cue] != request;

    await _haptic(cue);
    if (stale()) return;
    CuePlayer? player = _players[cue];
    // A cue whose player was never built - a pass that failed, or a play before
    // the pass finished - is built here, once, rather than falling back to the
    // system click for the rest of the session.
    if (player == null && !_noFile.contains(cue)) {
      final String? asset = cueAssets[cue];
      if (asset != null) {
        player = await _buildPlayer(cue, asset);
      }
    }
    if (player != null) {
      try {
        // stop() rewinds, and rebuilds the element on a player that released
        // one; seek() would instead wait for a seeked event that a released
        // element never sends, and the cue would be dropped.
        if (stale()) return;
        await player.stop();
        if (stale()) return;
        await player.resume();
        return;
      } catch (error) {
        debugPrint('sound: ${cue.name} failed to play ($error)');
      }
    }
    if (!stale()) await _system(cue);
  }

  /// Stops everything and gives the players back. Called when the audio is
  /// rebuilt or the app is closing; a game that is torn down mid-cue is silent
  /// either way.
  Future<void> dispose() async {
    _generation++;
    await _preparing;
    await Future.wait(_loading.values.toList());
    final List<CuePlayer> players = _players.values.toList();
    _players.clear();
    _noFile.clear();
    _preparing = null;
    _prepared = false;
    await Future.wait(players.map(_release));
  }

  Future<void> _release(CuePlayer player) async {
    try {
      await player.dispose();
    } catch (error) {
      debugPrint('sound: release failed ($error)');
    }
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
        case SoundCue.question:
        case SoundCue.reveal:
        case SoundCue.sheet:
        case SoundCue.slot:
        case SoundCue.board:
        case SoundCue.tap:
        case SoundCue.tick:
        case SoundCue.fxPageTurn:
        case SoundCue.fxTile:
        case SoundCue.fxStone:
        case SoundCue.fxTick:
        case SoundCue.fxBuzzPress:
        case SoundCue.fxStep:
        case SoundCue.fxFlip:
        case SoundCue.fxPen:
        case SoundCue.fxClick:
        case SoundCue.crowdMurmur:
        case SoundCue.crowdSettle:
          await HapticFeedback.selectionClick();
        case SoundCue.climb:
        case SoundCue.help:
        case SoundCue.cheer:
        case SoundCue.finale:
        case SoundCue.correct:
        case SoundCue.win:
        case SoundCue.fxRing:
        case SoundCue.fxWoodenStop:
        case SoundCue.applause:
        case SoundCue.phoneRing:
          await HapticFeedback.mediumImpact();
        case SoundCue.lock:
        case SoundCue.fall:
        case SoundCue.palm:
        case SoundCue.timeout:
        case SoundCue.wrong:
        case SoundCue.stamp:
        case SoundCue.fxSlap:
        case SoundCue.fxKnock:
        case SoundCue.fxPress:
        case SoundCue.fxThud:
        case SoundCue.fxBuzzWrong:
        case SoundCue.fxHornWrong:
        case SoundCue.stingWrong:
          await HapticFeedback.heavyImpact();
      }
    } catch (error) {
      debugPrint('sound: no haptic for ${cue.name} ($error)');
    }
  }

  Future<void> _system(SoundCue cue) async {
    // The one place a cue leaves the app's audio stream. A system sound is not
    // routed through the app, so a recording of the app reads it as silence:
    // saying it out loud is what tells a dead pipeline from a fallback.
    debugPrint('sound: ${cue.name} fell back to the system sound');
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
