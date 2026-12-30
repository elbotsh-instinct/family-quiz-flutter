import 'package:family_quiz/features/hangman/hangman_strings.dart';
import 'package:family_quiz/features/hangman/widgets/copybook_page.dart';
import 'package:family_quiz/features/hangman/widgets/paper_button.dart';
import 'package:family_quiz/features/hangman/widgets/pencil.dart';
import 'package:material_ui/material_ui.dart';

/// The page a player lands on: who is he playing against.
///
/// Two ways to play and nothing else on the sheet. The whole mode is one sheet
/// of paper, so the menu is a heading written at the top of it and two boxes
/// drawn underneath.
class HangmanMenuScreen extends StatelessWidget {
  const HangmanMenuScreen({super.key, required this.onTwoPlayers, required this.onComputer});

  final VoidCallback onTwoPlayers;
  final VoidCallback onComputer;

  @override
  Widget build(BuildContext context) {
    return CopybookPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            HangmanStrings.menuTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Baloo',
              fontWeight: FontWeight.w700,
              fontSize: 26,
              height: 1.4,
              color: PaperColors.graphite,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            HangmanStrings.menuHintLine,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              height: 1.5,
              color: PaperColors.printed.withValues(alpha: 0.9),
            ),
          ),
          const SizedBox(height: 22),
          const SizedBox(height: 16),
          // The boxes start straight under the heading. A page that leaves a
          // band of blank paper between its title and its first choice is the
          // same empty-screen defect every other screen in this app was pulled
          // apart for, and it is not better here because the paper is nice.
          Expanded(
            child: _Choice(
              title: HangmanStrings.menuTwoPlayers,
              line: HangmanStrings.menuTwoPlayersLine,
              seed: 21,
              onTap: onTwoPlayers,
            ),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: _Choice(
              title: HangmanStrings.menuComputer,
              line: HangmanStrings.menuComputerLine,
              seed: 57,
              onTap: onComputer,
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              HangmanStrings.foldNote,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 10.5,
                height: 1.5,
                color: PaperColors.printed.withValues(alpha: 0.7),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Choice extends StatefulWidget {
  const _Choice({required this.title, required this.line, required this.seed, required this.onTap});

  final String title;
  final String line;
  final int seed;
  final VoidCallback onTap;

  @override
  State<_Choice> createState() => _ChoiceState();
}

class _ChoiceState extends State<_Choice> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.title,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) {
          setState(() => _down = false);
          widget.onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          transform: Matrix4.translationValues(0, _down ? 1.5 : 0, 0),
          child: CustomPaint(
            painter: PencilBoxPainter(
              ink: _down ? PaperColors.graphite : PaperColors.graphiteSoft,
              heavy: true,
              pressed: _down,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    widget.title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Baloo',
                      fontWeight: FontWeight.w700,
                      fontSize: 22,
                      height: 1.35,
                      color: PaperColors.graphite,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.line,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12.5,
                      height: 1.5,
                      color: PaperColors.graphiteSoft,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
