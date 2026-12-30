import 'dart:math';

import 'package:family_quiz/features/hangman/hangman_strings.dart';
import 'package:family_quiz/features/hangman/model/hangman_round.dart';
import 'package:family_quiz/features/hangman/model/hangman_secret.dart';
import 'package:family_quiz/features/hangman/model/hangman_words.dart';
import 'package:family_quiz/features/hangman/screens/hangman_category_screen.dart';
import 'package:family_quiz/features/hangman/screens/hangman_handover_screen.dart';
import 'package:family_quiz/features/hangman/screens/hangman_menu_screen.dart';
import 'package:family_quiz/features/hangman/screens/hangman_round_screen.dart';
import 'package:family_quiz/features/hangman/screens/hangman_set_word_screen.dart';
import 'package:material_ui/material_ui.dart';

/// The mode's own little world: which page of the notebook is open.
///
/// Five pages, in the order a round moves through them. The mode does not push
/// routes for these: a route would take the phone's back button away from the
/// top bar and leave a half-played round behind it, and a notebook page is a
/// turn, not a journey.
enum HangmanStep { menu, setWord, handover, category, round }

class HangmanRoot extends StatefulWidget {
  const HangmanRoot({super.key});

  @override
  State<HangmanRoot> createState() => HangmanRootState();
}

class HangmanRootState extends State<HangmanRoot> {
  HangmanStep _step = HangmanStep.menu;

  /// The word waiting for its round: the setter's, or the computer's.
  HangmanSecret? _pending;

  /// The category the computer's word came with, shown before the page turns.
  String? _pendingCategory;

  HangmanRound? _round;

  /// True while the opponent is the computer, so «جولة تانية» knows which word
  /// to deal.
  bool _againstComputer = false;

  /// Words already played tonight, so a family does not get the same one twice.
  final Set<String> _used = <String>{};

  final Random _random = Random();

  @override
  void dispose() {
    _round?.dispose();
    super.dispose();
  }

  void _toMenu() {
    setState(() {
      _step = HangmanStep.menu;
      _pending = null;
      _pendingCategory = null;
      _round?.dispose();
      _round = null;
    });
  }

  void _chooseTwoPlayers() {
    setState(() {
      _againstComputer = false;
      _step = HangmanStep.setWord;
    });
  }

  void _chooseComputer() {
    final HangmanWordEntry entry = drawHangmanWord(random: _random, used: _used);
    setState(() {
      _againstComputer = true;
      _pending = HangmanSecret.parse(entry.word);
      _pendingCategory = entry.category;
      _step = HangmanStep.category;
    });
  }

  void _wordWritten(HangmanSecret secret) {
    setState(() {
      _pending = secret;
      _step = HangmanStep.handover;
    });
  }

  /// Turns the page onto the round. The pending secret becomes the round's and
  /// the root lets go of it: from here the word lives in one place, and that
  /// place is not a widget.
  void _deal() {
    final HangmanSecret? secret = _pending;
    if (secret == null) {
      return;
    }
    setState(() {
      _round?.dispose();
      _round = HangmanRound(secret: secret, category: _againstComputer ? _pendingCategory : null);
      _pending = null;
      _pendingCategory = null;
      _step = HangmanStep.round;
    });
  }

  void _playAgain() {
    if (_againstComputer) {
      _chooseComputer();
      // The category page is the computer's way back in, and it is one tap.
      return;
    }
    setState(() {
      _round?.dispose();
      _round = null;
      _step = HangmanStep.setWord;
    });
  }

  @override
  Widget build(BuildContext context) {
    return switch (_step) {
      HangmanStep.menu => HangmanMenuScreen(
        onTwoPlayers: _chooseTwoPlayers,
        onComputer: _chooseComputer,
      ),
      HangmanStep.setWord => HangmanSetWordScreen(onWord: _wordWritten, onBack: _toMenu),
      HangmanStep.handover => HangmanHandoverScreen(onStart: _deal, onBack: _toMenu),
      HangmanStep.category => HangmanCategoryScreen(
        category: _pendingCategory ?? '',
        onStart: _deal,
        onBack: _toMenu,
      ),
      HangmanStep.round => HangmanRoundScreen(
        round: _round!,
        onPlayAgain: _playAgain,
        onExit: _toMenu,
        playAgainLabel: _againstComputer ? HangmanStrings.playAgain : HangmanStrings.playAgain,
      ),
    };
  }
}
