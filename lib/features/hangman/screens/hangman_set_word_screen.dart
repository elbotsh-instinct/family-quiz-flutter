import 'package:family_quiz/features/hangman/hangman_strings.dart';
import 'package:family_quiz/features/hangman/model/hangman_secret.dart';
import 'package:family_quiz/features/hangman/widgets/copybook_page.dart';
import 'package:family_quiz/features/hangman/widgets/paper_button.dart';
import 'package:family_quiz/features/hangman/widgets/pencil.dart';
import 'package:material_ui/material_ui.dart';

/// The setter's page: he writes the word, then hands the phone over.
///
/// This is the only screen that ever shows the word being typed, and it is
/// behind the player who typed it. The word leaves this screen as a
/// [HangmanSecret], which is what the rest of the mode plays against.
class HangmanSetWordScreen extends StatefulWidget {
  const HangmanSetWordScreen({super.key, required this.onWord, required this.onBack});

  final void Function(HangmanSecret secret) onWord;
  final VoidCallback onBack;

  @override
  State<HangmanSetWordScreen> createState() => _HangmanSetWordScreenState();
}

class _HangmanSetWordScreenState extends State<HangmanSetWordScreen> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();
  HangmanWordProblem _problem = HangmanWordProblem.none;
  bool _touched = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged() {
    final HangmanWordProblem problem = HangmanSecret.validate(_controller.text);
    if (problem != _problem) {
      setState(() => _problem = problem);
    } else {
      setState(() {});
    }
  }

  String? get _error {
    if (!_touched) {
      return null;
    }
    return switch (_problem) {
      HangmanWordProblem.none => null,
      HangmanWordProblem.empty => HangmanStrings.setErrorEmpty,
      HangmanWordProblem.tooShort => HangmanStrings.setErrorShort,
      HangmanWordProblem.tooLong => HangmanStrings.setErrorLong,
      HangmanWordProblem.notLetters => HangmanStrings.setErrorLetters,
    };
  }

  void _submit() {
    setState(() => _touched = true);
    if (_problem != HangmanWordProblem.none) {
      _focus.requestFocus();
      return;
    }
    widget.onWord(HangmanSecret.parse(_controller.text));
  }

  @override
  Widget build(BuildContext context) {
    final String? error = _error;
    return CopybookPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            HangmanStrings.setTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Baloo',
              fontWeight: FontWeight.w700,
              fontSize: 26,
              height: 1.4,
              color: PaperColors.graphite,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            HangmanStrings.setLine,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13,
              height: 1.6,
              color: PaperColors.graphiteSoft,
            ),
          ),
          const SizedBox(height: 26),
          // The field is a ruled line with writing on it, not a boxed input.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  bottom: 6,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: CustomPaint(
                      painter: _WriteLinePainter(),
                      child: const SizedBox(height: 30, width: double.infinity),
                    ),
                  ),
                ),
                TextField(
                  controller: _controller,
                  focusNode: _focus,
                  autofocus: true,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  style: const TextStyle(
                    fontFamily: 'Hand',
                    fontSize: 34,
                    height: 1.5,
                    color: PaperColors.graphite,
                  ),
                  decoration: const InputDecoration(
                    hintText: HangmanStrings.setFieldHint,
                    hintStyle: TextStyle(
                      fontFamily: 'Hand',
                      fontSize: 30,
                      color: PaperColors.graphiteFaint,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 22,
            child: Text(
              error ?? HangmanStrings.setSpacesNote,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                height: 1.4,
                color: error == null
                    ? PaperColors.printed.withValues(alpha: 0.75)
                    : PaperColors.redPencil,
              ),
            ),
          ),
          const Spacer(),
          PaperButton(label: HangmanStrings.setConfirm, emphasis: true, onPressed: _submit),
          const SizedBox(height: 10),
          PaperButton(label: HangmanStrings.backToMenu, onPressed: widget.onBack, height: 44),
        ],
      ),
    );
  }
}

class _WriteLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final PencilStroke stroke = PencilStroke.through(
      <Offset>[Offset(4, size.height - 4), Offset(size.width - 4, size.height - 4)],
      seed: 811,
      wobble: 0.7,
      overshoot: 2.5,
    );
    PencilPainter.paint(canvas, stroke, color: PaperColors.graphiteSoft, width: 1.6);
  }

  @override
  bool shouldRepaint(covariant _WriteLinePainter oldDelegate) => false;
}
