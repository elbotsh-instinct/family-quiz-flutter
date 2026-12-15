import 'package:family_quiz/core/bank/bank_models.dart';

/// The bank reduced to the questions a mode can actually ask with buttons.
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
