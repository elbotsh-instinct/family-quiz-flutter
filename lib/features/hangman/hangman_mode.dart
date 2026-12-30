import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/features/hangman/hangman_root.dart';
import 'package:family_quiz/features/hangman/hangman_strings.dart';
import 'package:material_ui/material_ui.dart';

/// حبل المشنقة: a copybook page, a pencil, and a word to find.
///
/// The fourth mode, and the first one that is a single drawn page rather than a
/// stage. It carries the app's brass as its accent because the page is warm
/// paper, and it keeps the shell's top bar: this mode is not its own set the way
/// the Millionaire studio is, it is a page inside the same house.
class HangmanMode extends GameMode {
  const HangmanMode();

  @override
  String get id => 'hangman';

  @override
  String get title => HangmanStrings.modeTitle;

  @override
  String get subtitle => HangmanStrings.modeSubtitle;

  @override
  String get description => HangmanStrings.modeDescription;

  @override
  IconData get icon => Icons.draw_rounded;

  @override
  ModeAccent get accent => ModeAccent.brass;

  @override
  Widget build(BuildContext context) {
    return const HangmanRoot();
  }
}
