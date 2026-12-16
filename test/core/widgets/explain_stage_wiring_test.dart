import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/core/modes/mode_registrations.dart';
import 'package:family_quiz/features/millionaire/millionaire_mode.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/widgets/millionaire_explain_stage.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_explain_stage.dart';
import 'package:flutter_test/flutter_test.dart';


/// The two modes' explanations are wired, and their beats sit on the words.
///
/// The stage draws from `progress`, so the only thing that can silently break the
/// sync is a beat time moving away from the recording. These tests pin the ones
/// that were measured off the clip, so a later tweak has to say so out loud.
void main() {
  group('the explainer seam', () {
    test('the quiz mode brings its own stage', () {
      expect(const QuizMode().explainerStage, same(quizExplainStage));
      expect(const QuizMode().explainerClip, 'quiz');
      expect(const QuizMode().explainerScript, isNotEmpty);
    });

    test('the millionaire mode brings its own stage', () {
      expect(const MillionaireMode().explainerStage, same(millionaireExplainStage));
      expect(const MillionaireMode().explainerClip, 'millionaire');
      expect(const MillionaireMode().explainerScript, isNotEmpty);
    });

    test('a mode with no stage falls back to the page\'s own version', () {
      for (final GameMode mode in kRegisteredModes) {
        if (mode is QuizMode || mode is MillionaireMode) {
          continue;
        }
        expect(mode.explainerStage, isNull, reason: '${mode.id} has no motion sequence');
      }
    });
  });

  group('the beats sit on the recording', () {
    test('every quiz beat is inside the clip and in order', () {
      const List<double> beats = <double>[
        QuizExplainBeats.deal,
        QuizExplainBeats.rows,
        QuizExplainBeats.easy,
        QuizExplainBeats.medium,
        QuizExplainBeats.hard,
        QuizExplainBeats.teams,
        QuizExplainBeats.wrong,
        QuizExplainBeats.steal,
        QuizExplainBeats.half,
        QuizExplainBeats.choices,
        QuizExplainBeats.plates,
        QuizExplainBeats.halveQuestion,
        QuizExplainBeats.settle,
      ];
      for (int i = 0; i < beats.length; i++) {
        expect(beats[i], greaterThan(0));
        expect(beats[i], lessThan(QuizExplainBeats.total));
        if (i > 0) {
          expect(beats[i], greaterThan(beats[i - 1]), reason: 'beat $i is out of order');
        }
      }
    });

    test('every millionaire beat is inside the clip and in order', () {
      const List<double> beats = <double>[
        MillionaireExplainBeats.wake,
        MillionaireExplainBeats.hundred,
        MillionaireExplainBeats.million,
        MillionaireExplainBeats.medals,
        MillionaireExplainBeats.havens,
        MillionaireExplainBeats.fifth,
        MillionaireExplainBeats.tenth,
        MillionaireExplainBeats.fifteenth,
        MillionaireExplainBeats.hold,
        MillionaireExplainBeats.fall,
        MillionaireExplainBeats.landed,
        MillionaireExplainBeats.withdraw,
        MillionaireExplainBeats.kept,
      ];
      for (int i = 0; i < beats.length; i++) {
        expect(beats[i], greaterThan(0));
        expect(beats[i], lessThan(MillionaireExplainBeats.total));
        if (i > 0) {
          expect(beats[i], greaterThan(beats[i - 1]), reason: 'beat $i is out of order');
        }
      }
    });

    test('the havens the piece draws are the rail\'s own predicate, and the words still land', () {
      // Measured off explain_millionaire.wav: «الخامس» at 11.64, «والعاشر» at
      // 12.72, «والخامس عشر» at 14.01. This is the strongest sync in either
      // piece and it must not drift.
      expect(MillionaireExplainBeats.fifth, closeTo(11.64, 0.01));
      expect(MillionaireExplainBeats.tenth, closeTo(12.72, 0.01));
      expect(MillionaireExplainBeats.fifteenth, closeTo(14.01, 0.01));
      // The plate carries exactly what the rail marks as safe: every
      // `kMillionaireSafeRungs` entry except the top rung, which is not a place
      // to stop. That is [5, 10] - two cards. This assertion used to name a
      // getter that no longer exists and a list of three, from the version that
      // drew a third card on the million labelled «نقطة أمان»; the card went
      // because it told the player the top prize was a fallback they could land
      // on. The app's own strings still say three («ثلاث محطات آمنة... الخامس
      // والعاشر والخامس عشر»), so the third onset stays asserted above: the
      // voice does name it. If the owner keeps three, the third card comes back
      // here and this expectation moves with it.
      expect(MillionaireExplainBeats.havenRungs, <int>[5, 10]);
      expect(
        MillionaireExplainBeats.havenRungs,
        kMillionaireSafeRungs.where((int level) => level != kMillionaireRungCount).toList(),
        reason: 'the plate and the rail must read the same set, or one frame says two and three',
      );
    });

    test('the quiz rows stamp on the three words that name them', () {
      // «سهل بعشرة» at 3.52, «ومتوسط بعشرين» at 4.66, «وصعب بثلاثين» at 6.22.
      expect(QuizExplainBeats.easy, closeTo(3.52, 0.01));
      expect(QuizExplainBeats.medium, closeTo(4.66, 0.01));
      expect(QuizExplainBeats.hard, closeTo(6.22, 0.01));
    });

    test('the fall lands on the haven below the rung, never on the rung itself', () {
      // millionaire_rules.dart: a loss falls to the highest haven strictly
      // below the rung, and rung 5 pays nothing on a loss.
      expect(MillionaireExplainBeats.fallFrom, greaterThan(MillionaireExplainBeats.fallTo));
      expect(kMillionaireSafeRungs.contains(MillionaireExplainBeats.fallTo), isTrue);
      expect(
        millionairePayout(rung: MillionaireExplainBeats.fallFrom, outcome: MillionaireOutcome.lost),
        kMillionaireAmounts[MillionaireExplainBeats.fallTo - 1],
      );
    });
  });
}
