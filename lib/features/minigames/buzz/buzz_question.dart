import 'package:flutter/foundation.dart';

/// One question for «سؤال السرعة»: what is asked, and the answer the judge hears.
///
/// The answer is spoken, not chosen, so there are no choices here: the round shows
/// the question, the judge reveals the answer, and the judge taps صح or غلط.
@immutable
class BuzzQuestion {
  const BuzzQuestion(this.question, this.answer);

  final String question;
  final String answer;
}
