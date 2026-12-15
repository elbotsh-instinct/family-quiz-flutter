/// Every sound the Millionaire mode asks for, by name.
///
/// The app has no audio yet (CHANGELOG 0.1.4: "No audio"), so this file is a
/// seam and nothing more: the mode names its cues and a no-op player swallows
/// them. When the shared audio service lands in core, one implementation of
/// [MillionaireSfx] replaces [SilentSfx], and every cue below already has its
/// moment in the code.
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
}

/// What the mode calls when something happens.
abstract interface class MillionaireSfx {
  void play(MillionaireCue cue);
}

/// The player the mode ships with until core has audio.
class SilentSfx implements MillionaireSfx {
  const SilentSfx();

  @override
  void play(MillionaireCue cue) {}
}
