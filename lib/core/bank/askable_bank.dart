import 'package:family_quiz/core/bank/bank_models.dart';

/// The bank reduced to the questions a mode can actually ask with buttons.
///
/// A bank row is askable when it has at least two choices and the answer is one
/// of them. The bank is written by people and checked by tools, and rows that
/// break that rule exist — the check screen warns about them — so a mode that
/// draws a question with no right button on it asks something unanswerable. The
/// web build's «الطريق» drops the same rows, for the same reason, before the
/// race starts rather than at the table.
///
/// Pictures are not checked here: `auditBankImages` already removes questions
/// whose picture the app cannot draw, and it runs at boot.
///
/// Returns [bank] unchanged when every row is askable, so the common case costs
/// one pass and no rebuild.
QuestionBank askableBank(QuestionBank bank) {
  bool askable(Question question) {
    final List<String> choices = question.choices;
    return choices.length >= 2 && choices.contains(question.answer);
  }

  final int total = bank.allQuestions.length;
  final int kept = bank.allQuestions.where(askable).length;
  if (kept == total) {
    return bank;
  }

  final List<BankCategory> categories = <BankCategory>[
    for (final BankCategory category in bank.categories)
      BankCategory(
        name: category.name,
        byTier: <Tier, List<Question>>{
          for (final Tier tier in Tier.values)
            tier: <Question>[
              for (final Question question in category.questionsIn(tier))
                if (askable(question)) question,
            ],
        },
      ),
  ];
  return QuestionBank(
    version: bank.version,
    categories: categories,
    allQuestions: <Question>[
      for (final Question question in bank.allQuestions)
        if (askable(question)) question,
    ],
    warnings: bank.warnings,
    origin: bank.origin,
  );
}
