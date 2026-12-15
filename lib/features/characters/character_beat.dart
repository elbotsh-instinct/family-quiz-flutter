/// What a character is doing, in the six beats the atlases carry.
enum CharacterBeat {
  /// Entry, idle, waiting for the next move.
  waiting('الانتظار'),

  /// A choice is open and the room is thinking.
  tension('التركيز'),

  /// A milestone, and the final lock before the reveal.
  hype('الحماس'),

  /// The reveal went their way.
  win('الفوز'),

  /// The reveal did not.
  loss('الخسارة'),

  /// Spare pose the game can use instead of [waiting]. Labelled «وضع تاني»
  /// rather than «بديل»: at chip size the د and ي in بديل read as ج, and a
  /// label nobody can read is worse than a longer one.
  alternate('وضع تاني');

  const CharacterBeat(this.label);

  final String label;
}

/// Where each beat sits in the atlas.
///
/// The atlas is a 3x2 grid of 384x768 cells, row-major. The order below is what
/// the delivered art actually shows, checked cell by cell:
///
///   cell 0 neutral, arms at sides          -> waiting
///   cell 1 head tilted, mouth open         -> tension
///   cell 2 hands behind the back           -> alternate
///   cell 3 both arms up, mouth open        -> win
///   cell 4 one arm up, smiling             -> hype
///   cell 5 head down, shoulders dropped    -> loss
///
/// This is deliberately NOT the order in the brief that came with the art
/// (waiting, tension, hype, win, loss, alternate): that order would draw the
/// cheering pose for a win. If the final art follows the brief instead, change
/// this map and nothing else — every draw reads it through [cellOf].
const Map<CharacterBeat, int> kAtlasCellByBeat = <CharacterBeat, int>{
  CharacterBeat.waiting: 0,
  CharacterBeat.tension: 1,
  CharacterBeat.alternate: 2,
  CharacterBeat.win: 3,
  CharacterBeat.hype: 4,
  CharacterBeat.loss: 5,
};

int cellOf(CharacterBeat beat) => kAtlasCellByBeat[beat]!;

/// The moments a game can be in, as the web build names them.
enum CharacterMoment {
  /// On screen, nothing happening.
  idle,

  /// A question is open and someone is choosing.
  choosing,

  /// A streak or a milestone was just reached.
  milestone,

  /// The answer is locked, the verdict is not out yet.
  locked,

  /// The verdict is in and it was right.
  correct,

  /// The verdict is in and it was wrong.
  wrong,
}

/// What the host is doing in the same six cells.
///
/// The host uses the family's grid unchanged: same cell size, same foot gap,
/// same order. Only the meaning differs, because he is presenting rather than
/// playing. Cell 3 is the raised hand, which is his verdict reveal.
const Map<CharacterBeat, String> kHostBeatLabel = <CharacterBeat, String>{
  CharacterBeat.waiting: 'ترحيب',
  CharacterBeat.tension: 'تقديم السؤال',
  CharacterBeat.alternate: 'تفكير',
  CharacterBeat.win: 'إعلان الإجابة',
  CharacterBeat.hype: 'رد فعل صح',
  CharacterBeat.loss: 'رد فعل غلط',
};

/// One mapping shared by every screen, so the two implementations cannot drift.
CharacterBeat beatForMoment(CharacterMoment moment) {
  return switch (moment) {
    CharacterMoment.idle => CharacterBeat.waiting,
    CharacterMoment.choosing => CharacterBeat.tension,
    CharacterMoment.milestone => CharacterBeat.hype,
    CharacterMoment.locked => CharacterBeat.hype,
    CharacterMoment.correct => CharacterBeat.win,
    CharacterMoment.wrong => CharacterBeat.loss,
  };
}
