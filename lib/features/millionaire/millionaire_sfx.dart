import 'dart:async';

import 'package:family_quiz/core/audio/sound_service.dart';

/// Every sound the Millionaire mode asks for, by name.
///
/// This file was a seam for a whole build while core had no audio: the mode
/// named its cues and [SilentSfx] swallowed them, which is how nine cues and
/// zero sounds survived to a release. Core has an audio service now, so
/// [MillionaireSoundSfx] is the player the mode ships with: it maps each cue
/// below onto a [SoundCue] and plays it through the same service every other
/// screen uses. [SilentSfx] stays for tests, which have no audio plugin.
///
/// Cue names are the show's own beats, not widget names: a cue belongs to what
/// happened, so the same cue can be asked for from two different screens.
///
/// **A cue here is only real when a round state calls it.** A name added to this
/// enum and not asked for from a state change in the screen is a sound that will
/// never play, and no test of the enum can tell — this file carried nine cues
/// and zero callers for a whole build. Add the call first, then the name.
enum MillionaireCue {
  /// A new question lands on the board.
  questionIn,

  /// The player picks an answer.
  pick,

  /// The answer is locked. The show's held breath.
  lock,

  /// The two-second beat is over and the answer turns.
  reveal,

  /// Right.
  right,

  /// Wrong.
  wrong,

  /// The light moves up a rung.
  climb,

  /// The money is banked and the run ends well.
  bank,

  /// A lifeline is spent.
  lifeline,

  /// The poll opens: the room starts voting.
  crowdMurmur,

  /// The bars have filled and the room settles.
  crowdSettle,

  /// The phone-a-friend lifeline: the friend's phone rings before he answers.
  phoneRing,
}

/// What the mode calls when something happens.
abstract interface class MillionaireSfx {
  void play(MillionaireCue cue);
}

/// The player for tests and for anything that must make no noise.
class SilentSfx implements MillionaireSfx {
  const SilentSfx();

  @override
  void play(MillionaireCue cue) {}
}

/// The show's sound, through the app's one audio service.
///
/// Every cue here is a [SoundCue] with a file behind it, so a cue added to the
/// enum without an entry in [cues] would be silent again - the exact defect this
/// class exists to end. `millionaire_sfx_test.dart` holds that line: every name
/// in the enum must map, and every mapping must be a cue the service has a file
/// for.
class MillionaireSoundSfx implements MillionaireSfx {
  const MillionaireSoundSfx();

  /// Which sound the show plays for each of its beats.
  static const Map<MillionaireCue, SoundCue> cues = <MillionaireCue, SoundCue>{
    MillionaireCue.questionIn: SoundCue.fxPageTurn,
    MillionaireCue.pick: SoundCue.tap,
    MillionaireCue.lock: SoundCue.fxThud,
    MillionaireCue.reveal: SoundCue.fxFlip,
    MillionaireCue.right: SoundCue.correct,
    MillionaireCue.wrong: SoundCue.stingWrong,
    MillionaireCue.climb: SoundCue.fxClick,
    MillionaireCue.bank: SoundCue.applause,
    MillionaireCue.lifeline: SoundCue.fxPress,
    MillionaireCue.crowdMurmur: SoundCue.crowdMurmur,
    MillionaireCue.crowdSettle: SoundCue.crowdMurmur,
    MillionaireCue.phoneRing: SoundCue.phoneRing,
  };

  @override
  void play(MillionaireCue cue) {
    final SoundCue? sound = cues[cue];
    if (sound == null) {
      return;
    }
    unawaited(SoundService.instance.play(sound));
  }
}
