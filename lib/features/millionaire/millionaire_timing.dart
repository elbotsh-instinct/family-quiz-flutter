import 'package:material_ui/material_ui.dart';

/// The table's numbers, in one place.
///
/// Every duration here is a row of the design page's motion table; nothing in
/// this screen invents a time of its own. A test reads these constants, so a
/// change here and a change on the page cannot drift apart silently.
abstract final class MillionaireTiming {
  /// The chosen plate turns amber and its edge glows.
  static const Duration tap = Duration(milliseconds: 150);

  /// The host's bubble rises and «نهائي / غيّر» appear.
  static const Duration bubble = Duration(milliseconds: 180);

  /// The studio band and the ambient glow fall to 20% light. The question bar
  /// and the four plates keep their light; the chosen plate breathes 90–100%.
  static const Duration dim = Duration(milliseconds: 600);

  /// The silence, after the dim finishes.
  static const Duration silence = Duration(milliseconds: 2400);

  /// One heartbeat, and the gap between the two.
  static const Duration beat = Duration(milliseconds: 220);
  static const Duration beatGap = Duration(milliseconds: 900);

  /// The wrong plate fades to 35%.
  static const Duration wrongFade = Duration(milliseconds: 300);

  /// The right plate: three flashes of 160 on and 120 off.
  static const Duration flashOn = Duration(milliseconds: 160);
  static const Duration flashOff = Duration(milliseconds: 120);
  static const Duration flash = Duration(milliseconds: 840);

  /// How long the reveal holds before the run moves on.
  static const Duration revealHold = Duration(milliseconds: 700);

  /// A wrong answer holds the board longer than a right one: the right answer
  /// has to be readable before the screen changes to the loss, or the player is
  /// told he lost without being shown what won.
  static const Duration wrongHold = Duration(milliseconds: 2000);

  /// The host's line when a lifeline is spent.
  static const Duration hostSpent = Duration(milliseconds: 2600);

  /// One sweep of the studio lights, and the period the crowd breathes inside.
  static const Duration studioCycle = Duration(milliseconds: 12000);

  /// The host's line when a safe haven is reached: long enough to read a rule,
  /// short enough not to hold the game.
  static const Duration hostSafeHaven = Duration(milliseconds: 3400);

  /// The question bar changing to the next one.
  static const Duration questionSwap = Duration(milliseconds: 300);

  /// The cheque: it drops and settles with one small bounce. The only overshoot
  /// on the page, and the reason the end of a run reads as a stamp rather than
  /// as a fade.
  static const Duration cheque = Duration(milliseconds: 340);
  static const Cubic chequeCurve = Cubic(0.34, 1.56, 0.64, 1);

  /// The four bars filling. Long enough to read as a room voting, short enough
  /// not to stall a family game: the whole poll is over in 1.28 s.
  static const Duration audienceGrow = Duration(milliseconds: 800);
  static const Duration audienceStagger = Duration(milliseconds: 120);
  static const Duration audienceSettle = Duration(milliseconds: 120);
  static const Duration audienceHost = Duration(milliseconds: 2000);

  /// How long the friend's note stays once it has been written.

  /// One pulse of the suggested plate's outline. Two of these.
  static const Duration friendPulse = Duration(milliseconds: 220);

  /// Milliseconds per character of the note. The only one in this mode that is
  /// not a whole [Duration], and it lives here so the motion table is in one
  /// place.
  static const int friendType = 28;

  /// The pause before a correction takes the first answer back, in ms.
  ///
  /// Not a constant: the first note has to finish being written before it is
  /// taken back, or the correction interrupts a half-written word. A fixed
  /// number next to variable-length strings is how that happens.
  static int friendPauseMs(int firstLength) {
    final int derived = 28 * firstLength + 60;
    return derived < 450 ? 450 : derived;
  }

  /// How long a finished note stays on the plate before it clears, in ms.
  ///
  /// The pause (for a correction), the second note's own writing time, and a
  /// floor for reading it. [secondLength] is 0 for a single note.
  static int friendHoldMs(int firstLength, int secondLength) {
    final int readFloor = 900 > 40 * secondLength ? 900 : 40 * secondLength;
    return friendPauseMs(firstLength) + 28 * secondLength + readFloor;
  }

  /// The pause between the friend's first answer and the one he settles on.
  /// Long enough to read the first line, short enough that the note is one
  /// moment rather than two.
}
