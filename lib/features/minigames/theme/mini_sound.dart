import 'dart:async';

import 'package:family_quiz/core/audio/sound_service.dart';

/// Where sound fires. The files come from the audio lane; this file owns the
/// names and the moments.
///
/// Nothing else in the mini-games knows what a sound is. A beat, a screen or a
/// button says a cue id, and [MiniSound.fire] hands it to whatever player is
/// installed. Wiring the effects is then a file drop plus one line that installs
/// a player: no call site changes.
abstract final class MiniCue {
  // ---- shared, identical in all eight: the caption arrives, the player skips.
  static const String captionIn = 'ui.caption.in';
  static const String introSkip = 'ui.intro.skip';
  static const String introDone = 'ui.intro.done';

  // ---- الطريق: the walk
  static const String roadStep = 'road.step';
  static const String roadBack = 'road.back';
  static const String roadWin = 'road.win';

  // ---- صح أو غلط: the referee's desk
  static const String tfFlip = 'tf.flip';
  static const String tfPaddle = 'tf.paddle';
  static const String tfRight = 'tf.right';
  static const String tfWrong = 'tf.wrong';

  // ---- سؤال السرعة: the studio
  static const String buzzLight = 'buzz.light';
  static const String buzzPress = 'buzz.press';
  static const String buzzTick = 'buzz.tick';

  // ---- المزايدة: the auction
  static const String bidGavel = 'bid.gavel';
  static const String bidStop = 'bid.stop';

  // ---- الذكر بالدور: the cloth table
  static const String maraToken = 'mara.token';
  static const String maraTick = 'mara.tick';

  // ---- أطول سلسلة: the rail
  static const String chainTile = 'chain.tile';
  static const String chainSlot = 'chain.slot';
  static const String chainWrong = 'chain.wrong';

  // ---- مين أنا: the room
  static const String whoPass = 'who.pass';
  static const String whoTick = 'who.tick';
  static const String whoCorrect = 'who.correct';

  // ---- أتوبيس كومبليت: the paper
  static const String busSheet = 'bus.sheet';
  static const String busStamp = 'bus.stamp';
  static const String busPencil = 'bus.pencil';
  static const String busSlap = 'bus.slap';

  /// Every cue, so the audio lane can check the set and a test can prove none
  /// is fired without a name.
  static const List<String> all = <String>[
    captionIn,
    introSkip,
    introDone,
    roadStep,
    roadBack,
    roadWin,
    tfFlip,
    tfPaddle,
    tfRight,
    tfWrong,
    buzzLight,
    buzzPress,
    buzzTick,
    bidGavel,
    bidStop,
    maraToken,
    maraTick,
    chainTile,
    chainSlot,
    chainWrong,
    whoPass,
    whoTick,
    whoCorrect,
    busSheet,
    busStamp,
    busPencil,
    busSlap,
  ];
}

/// What each placement plays today.
///
/// The app already has one sound service and one set of cue files, so a
/// placement does not invent a player: it names a moment and says which
/// existing cue that moment uses. The audio lane can add a per-game cue to
/// [SoundCue] later and change one line here; nothing in a game moves.
const Map<String, SoundCue> kMiniCueSound = <String, SoundCue>{
  MiniCue.captionIn: SoundCue.tap,
  MiniCue.introSkip: SoundCue.tap,
  MiniCue.introDone: SoundCue.tap,
  MiniCue.roadStep: SoundCue.tap,
  MiniCue.roadBack: SoundCue.wrong,
  MiniCue.roadWin: SoundCue.win,
  MiniCue.tfFlip: SoundCue.tap,
  MiniCue.tfPaddle: SoundCue.tap,
  MiniCue.tfRight: SoundCue.correct,
  MiniCue.tfWrong: SoundCue.wrong,
  MiniCue.buzzLight: SoundCue.tap,
  MiniCue.buzzPress: SoundCue.stamp,
  MiniCue.buzzTick: SoundCue.tick,
  MiniCue.bidGavel: SoundCue.stamp,
  MiniCue.bidStop: SoundCue.tap,
  MiniCue.maraToken: SoundCue.tap,
  MiniCue.maraTick: SoundCue.tick,
  MiniCue.chainTile: SoundCue.stamp,
  MiniCue.chainSlot: SoundCue.tap,
  MiniCue.chainWrong: SoundCue.wrong,
  MiniCue.whoPass: SoundCue.tap,
  MiniCue.whoTick: SoundCue.tick,
  MiniCue.whoCorrect: SoundCue.correct,
  MiniCue.busSheet: SoundCue.tap,
  MiniCue.busStamp: SoundCue.stamp,
  MiniCue.busPencil: SoundCue.tap,
  MiniCue.busSlap: SoundCue.stamp,
};

/// The seam between the games and the sound files.
abstract final class MiniSound {
  /// Installed by whoever owns playback. Null until the effects land, and the
  /// games run identically with it null.
  static void Function(String cue)? player;

  /// What was fired, newest last, capped. A test asserts the moment a cue goes
  /// off; the game itself never reads this.
  static final List<String> fired = <String>[];

  static void fire(String cue) {
    fired.add(cue);
    if (fired.length > 64) {
      fired.removeAt(0);
    }
    final void Function(String)? installed = player;
    if (installed != null) {
      installed(cue);
      return;
    }
    final SoundCue? sound = kMiniCueSound[cue];
    if (sound != null) {
      unawaited(SoundService.instance.play(sound));
    }
  }

  /// True when [cue] went off since the last [reset].
  static bool didFire(String cue) => fired.contains(cue);

  static void reset() {
    fired.clear();
    player = null;
  }
}
