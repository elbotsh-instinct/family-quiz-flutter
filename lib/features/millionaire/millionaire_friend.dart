import 'dart:math';

import 'package:family_quiz/features/millionaire/millionaire_audience.dart'
    show millionaireKnowability;

/// What the friend on the phone said.
sealed class FriendCall {
  const FriendCall();
}

/// He named an answer.
final class FriendAnswered extends FriendCall {
  const FriendAnswered(this.index, this.register);

  final int index;
  final FriendRegister register;
}

/// He took an answer off the table without naming one.
final class FriendEliminated extends FriendCall {
  const FriendEliminated(this.index);

  final int index;
}

/// He had nothing. An apology does not spend the lifeline.
final class FriendRefused extends FriendCall {
  const FriendRefused();
}

/// How he said it. Independent of whether he is right, on purpose: if the tone
/// predicted the truth, the lifeline would be "read the tone" and the family
/// would learn it in five nights.
enum FriendRegister { confident, hedging, guessing }

/// How often he knows the answer, by tier. The same latent the audience reads,
/// which is why the two lifelines agree more often than chance.
const Map<String, double> kFriendKnows = <String, double>{
  'easy': 0.86,
  'medium': 0.66,
  'hard': 0.48,
};

/// How often his elimination takes out the right answer instead of a wrong one.
const Map<String, double> kFriendBadElimination = <String, double>{
  'easy': 0.04,
  'medium': 0.06,
  'hard': 0.08,
};

/// One call. Pure: the same arguments and the same [random] state give the same
/// call, so a test can pin the numbers and a restored run shows the call it was
/// saved with.
FriendCall millionaireFriendCall({
  required String questionId,
  required String tier,
  required int correctIndex,
  required Set<int> removed,
  required Random random,
}) {
  final List<int> visible = <int>[
    for (int i = 0; i < 4; i++)
      if (!removed.contains(i)) i,
  ];
  final List<int> wrong = <int>[
    for (final int i in visible)
      if (i != correctIndex) i,
  ];
  final double knows = kFriendKnows[tier] ?? 0.66;
  final bool heKnows = millionaireKnowability(questionId) < knows;
  final FriendRegister register = _register(random);

  // Two answers left: there is nothing to eliminate and nothing to refuse, so he
  // always answers and a guess is a coin toss between the two.
  if (visible.length == 2) {
    if (heKnows || random.nextDouble() < 0.5) {
      return FriendAnswered(correctIndex, register);
    }
    return FriendAnswered(wrong.first, register);
  }

  if (heKnows) {
    return FriendAnswered(correctIndex, register);
  }
  final double r = random.nextDouble();
  if (r < 0.25) {
    return FriendAnswered(wrong[random.nextInt(wrong.length)], register);
  }
  if (r < 0.70) {
    final double rate = kFriendBadElimination[tier] ?? 0.06;
    if (random.nextDouble() < rate) {
      return FriendEliminated(correctIndex);
    }
    return FriendEliminated(wrong[random.nextInt(wrong.length)]);
  }
  return const FriendRefused();
}

FriendRegister _register(Random random) {
  final double r = random.nextDouble();
  if (r < 0.55) {
    return FriendRegister.confident;
  }
  if (r < 0.85) {
    return FriendRegister.hedging;
  }
  return FriendRegister.guessing;
}

/// The two written beats that ride on top of the note itself.
///
/// Both are decided from the question and the call, never from the truth, and
/// both are stable: the same question asked again draws the same beats, so a
/// note does not change under a player who reads it twice.
///
/// `selfCorrect` is the friend changing his mind inside the same note, one
/// answered call in five. `background` is the house being audible behind him,
/// one call in sixteen, as a second line under what he wrote.
final class FriendBeat {
  const FriendBeat({required this.selfCorrect, required this.background});

  final bool selfCorrect;
  final bool background;
}

FriendBeat friendBeatFor(String questionId, int callIndex) {
  final double roll = millionaireKnowability('$questionId#$callIndex#beat');
  final double house = millionaireKnowability('$questionId#$callIndex#house');
  return FriendBeat(selfCorrect: roll < 0.20, background: house < 0.0625);
}
