/// قواعد طور «المليونير»: السلّم، نقاط الأمان، وترتيب الأسئلة.
///
/// The numbers are not invented here. They are the ones the broadcast content
/// file ships (`src/js/18d-millionaire-content.js` in
/// `elbotsh-instinct/family-quiz-bank`), copied value for value so the app and
/// the web mode can never drift apart: fifteen rungs, three safe havens, and a
/// round that is five easy, five medium, five hard.
///
/// The currency is settled: the brief for this mode asks for «جنيه» on every
/// amount, so the ladder, the cheque and the result print
/// `millionaireMoneyWithPound` and nothing here carries a bare number to the
/// screen. The digits themselves are Western, the same as the bank's own
/// questions: the money formatter owns that, not this file.
library;

/// The fifteen rungs, lowest first. Level `n` (counted from 1) pays
/// `amounts[n - 1]`.
const List<int> kMillionaireAmounts = <int>[
  100,
  200,
  300,
  500,
  1000,
  2000,
  4000,
  8000,
  16000,
  32000,
  64000,
  125000,
  250000,
  500000,
  1000000,
];

/// Rungs the player can walk away on, and the rungs a loss falls back to.
/// The last rung is here because winning it ends the run, not because it is a
/// place to stop.
const Set<int> kMillionaireSafeRungs = <int>{5, 10, 15};

/// How many rungs a run climbs.
int get kMillionaireRungCount => kMillionaireAmounts.length;

/// The bank tier a rung is drawn from: the first five easy, then five medium,
/// then five hard. One place decides this; no screen counts it out again.
String tierWireKeyForRung(int rung) {
  if (rung <= 5) {
    return 'easy';
  }
  if (rung <= 10) {
    return 'medium';
  }
  return 'hard';
}

/// How a run ended.
enum MillionaireOutcome { none, won, walked, lost }

/// The money a run ends with.
///
/// * won — the top rung.
/// * walked — what the player took.
/// * lost — the highest safe haven *below* the rung they fell on, or zero when
///   they fell before the first one. Rung 5 itself pays nothing on a loss: it
///   is banked only by reaching it, which the show does by letting the player
///   walk from it, and this is the same rule the web mode plays.
int millionairePayout({required int rung, required MillionaireOutcome outcome}) {
  switch (outcome) {
    case MillionaireOutcome.none:
      return 0;
    case MillionaireOutcome.won:
      return kMillionaireAmounts.last;
    case MillionaireOutcome.walked:
      return kMillionaireAmounts[rung - 1];
    case MillionaireOutcome.lost:
      int safe = 0;
      for (final int haven in kMillionaireSafeRungs) {
        if (haven < rung) {
          safe = haven;
        }
      }
      return safe == 0 ? 0 : kMillionaireAmounts[safe - 1];
  }
}

/// The lifelines the mode can carry.
///
/// The shipped set is [shippedLifelines], and it is the brief's four, in the
/// brief's order: 50:50, اتصال بصديق, رأي الجمهور, غيّر السؤال. The mode's own
/// three (`choices`, `hint`, `change`) stay in the enum so the set is one
/// constant to change, not a rewrite, and so the engine has one shape for both.
enum MillionaireLifeline {
  /// اختيارات: takes two wrong answers off the board.
  choices,

  /// تلميح: shows the question's hint.
  hint,

  /// غيّر السؤال: swaps in another question from the same tier.
  change,

  /// خمسين-خمسين: the show's own 50:50. Same effect as [choices]; kept apart
  /// because its name, motion and sound are the show's.
  fiftyFifty,

  /// الجمهور: shows what the studio audience would have voted.
  audience,

  /// التليفون: one suggested answer.
  phone,
}

/// What the mode ships with. Change this list to switch the lifeline set; the
/// engine, the bar and the tests read it, and nothing hardcodes three buttons.
const List<MillionaireLifeline> shippedLifelines = <MillionaireLifeline>[
  MillionaireLifeline.fiftyFifty,
  MillionaireLifeline.phone,
  MillionaireLifeline.audience,
  MillionaireLifeline.change,
];
