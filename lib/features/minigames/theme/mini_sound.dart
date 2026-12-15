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

  // ---- every game: the round is over and someone won
  static const String gameWin = 'game.win';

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
    gameWin,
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

/// What each placement plays.
///
/// Every name in [MiniCue] is here, including the ones whose own sound has not
/// been made yet: those are null on purpose, and the game is silent at that
/// moment rather than borrowing a sound from another moment. A name dropped
/// from this map is a cue nobody will ever remember to add back.
const Map<String, SoundCue?> kMiniCueSound = <String, SoundCue?>{
  // The caption arrives, the player skips: the app's own tap, not an effect.
  MiniCue.captionIn: SoundCue.tap,
  MiniCue.introSkip: SoundCue.tap,
  MiniCue.introDone: SoundCue.tap,

  // ---- الطريق: the walk
  MiniCue.roadStep: SoundCue.fxStep,
  MiniCue.roadBack: SoundCue.fxHornWrong,
  MiniCue.roadWin: SoundCue.win,

  // ---- صح أو غلط: the referee's desk
  MiniCue.tfFlip: SoundCue.fxFlip,
  MiniCue.tfPaddle: SoundCue.fxSlap,
  MiniCue.tfRight: SoundCue.fxRing,
  MiniCue.tfWrong: SoundCue.fxThud,

  // ---- سؤال السرعة: the studio
  MiniCue.buzzLight: SoundCue.fxClick,
  MiniCue.buzzPress: SoundCue.fxBuzzPress,
  MiniCue.buzzTick: SoundCue.fxTick,

  // ---- المزايدة: the auction
  MiniCue.bidGavel: SoundCue.fxKnock,
  // Deliberately brighter than the gavel so a bid and a stop are told apart by
  // ear, not by when they happen.
  MiniCue.bidStop: SoundCue.fxWoodenStop,

  // ---- الذكر بالدور: the cloth table
  MiniCue.maraToken: SoundCue.fxStone,
  MiniCue.maraTick: SoundCue.fxTick,

  // ---- أطول سلسلة: the rail
  MiniCue.chainTile: SoundCue.fxTile,
  // The slot slide is still missing.
  MiniCue.chainSlot: null,
  MiniCue.chainWrong: SoundCue.fxBuzzWrong,

  // ---- مين أنا: the room
  MiniCue.whoPass: SoundCue.fxPageTurn,
  MiniCue.whoTick: SoundCue.fxTick,
  // The cheer when the word gets through needs a real crowd recording, which
  // is not something to synthesise. Silent until it lands.
  MiniCue.whoCorrect: null,

  // ---- أتوبيس كومبليت: the paper
  // The paper slide is still missing.
  MiniCue.busSheet: null,
  MiniCue.busStamp: SoundCue.fxPress,
  MiniCue.busPencil: SoundCue.fxPen,
  // A palm flat on the table is still missing.
  MiniCue.busSlap: null,

  // ---- every game: the room erupts
  MiniCue.gameWin: SoundCue.win,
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
