import 'dart:math';

/// How much the studio believes it knows, by tier, before anything else moves it.
const Map<String, double> kAudienceBase = <String, double>{
  'easy': 0.82,
  'medium': 0.62,
  'hard': 0.55,
};

/// How much a category moves the crowd. Positive: the family knows it.
const Map<String, double> kAudienceCategory = <String, double>{
  'مصر': 0.030,
  'دين': 0.025,
  'العالم العربي': 0.025,
  'رياضة': 0.015,
  'تاريخ': 0.010,
  'جغرافيا': 0.010,
  'من سيربح المليون (بث)': 0.010,
  'عالم الحيوان والنبات': 0.005,
  'معلومات عامة': 0.0,
  'علوم وطبيعة': 0.0,
  'فن وترفيه': -0.010,
  'أدب ولغة عربية': -0.030,
  'تقنية واختراعات': -0.030,
};

/// A stable [0,1) value for a question id. The audience and the friend both
/// read it, so a question is "knowable" or not for everyone in the studio at
/// once, which is what makes the two lifelines agree more than chance.
///
/// FNV-1a then a murmur3 finaliser. The finaliser is not decoration: without
/// it, two ids that differ only in the last character differ only in the low
/// bits, and every bank id shares a prefix, so `h / 2^32` would barely move.
double millionaireKnowability(String id) {
  int h = 0x811c9dc5;
  for (final int unit in id.codeUnits) {
    h ^= unit;
    h = (h * 0x01000193) & 0xffffffff;
  }
  h ^= h >> 16;
  h = (h * 0x7feb352d) & 0xffffffff;
  h ^= h >> 15;
  h = (h * 0x846ca68b) & 0xffffffff;
  h ^= h >> 16;
  return h / 4294967296.0;
}

/// One poll. Returns four shares that sum to 100; an answer off the board
/// carries 0. Pure: the same arguments and the same [random] state give the
/// same poll, which is what lets a test pin the numbers and a restored run
/// show the poll it was saved with.
List<int> millionaireAudiencePoll({
  required String questionId,
  required String tier,
  required String category,
  required int rung,
  required int streak,
  required bool fiftyUsed,
  required int correctIndex,
  required Set<int> removed,
  required Random random,
}) {
  final List<int> visible = <int>[
    for (int i = 0; i < 4; i++)
      if (!removed.contains(i)) i,
  ];
  final List<int> visibleWrong = <int>[
    for (final int i in visible)
      if (i != correctIndex) i,
  ];
  final double q = _informedChance(
    tier: tier,
    category: category,
    rung: rung,
    streak: streak,
    fiftyUsed: fiftyUsed,
  );
  final (int misledWeight, int splitWeight) = _remainderRatio(tier);
  final double misled = (1 - q) * misledWeight / (misledWeight + splitWeight);
  final double knowability = millionaireKnowability(questionId);
  final List<double> values = List<double>.filled(4, 0);

  if (knowability < q) {
    // Informed: a majority on the right answer, the rest thin and spread.
    final double share = fiftyUsed
        ? 100 * (0.62 + random.nextDouble() * (0.88 - 0.62))
        : 100 * _uniform(random, _informedRange(tier));
    final double correct = min(share.roundToDouble(), 100);
    values[correctIndex] = correct;
    final double rest = 100 - correct;
    if (visibleWrong.length == 1) {
      values[visibleWrong.first] = rest;
    } else {
      final List<double> parts = _spread(random, rest, visibleWrong.length);
      for (int i = 0; i < visibleWrong.length; i++) {
        values[visibleWrong[i]] = parts[i];
      }
    }
  } else if (knowability < q + misled && visibleWrong.isNotEmpty) {
    // Misled: one wrong answer carries the crowd with it.
    double lead = (100 * _uniform(random, _misledLeadRange(tier))).roundToDouble();
    final double correct = (100 * (0.12 + random.nextDouble() * 0.18)).roundToDouble();
    // With one wrong answer left there is nobody to spread the rest over, so
    // that answer carries the whole remainder. Without this the poll kept the
    // lead's 43 and the correct 29 and dropped the other 28 points on the
    // floor: a poll that sums to 72 crashes the bars.
    if (visibleWrong.length == 1) {
      lead = 100 - correct;
    } else if (lead + correct > 100) {
      lead = 100 - correct;
    }
    final int target = visibleWrong[random.nextInt(visibleWrong.length)];
    values[target] = lead;
    values[correctIndex] = correct;
    final double rest = 100 - lead - correct;
    final List<int> others = <int>[
      for (final int i in visibleWrong)
        if (i != target) i,
    ];
    if (others.length == 1) {
      values[others.first] = rest;
    } else if (others.isNotEmpty) {
      final List<double> parts = _spread(random, rest, others.length);
      for (int i = 0; i < others.length; i++) {
        values[others[i]] = parts[i];
      }
    }
  } else {
    // Split: no majority, and the right answer is in the leading pair half the
    // time and takes the larger share only when it is.
    final double top = (100 * (0.33 + random.nextDouble() * 0.11)).roundToDouble();
    final double second = max(0, top - (1 + random.nextInt(5)));
    if (visibleWrong.length == 1) {
      final bool correctFirst = random.nextDouble() < 0.5;
      values[correctFirst ? correctIndex : visibleWrong.first] = top;
      values[correctFirst ? visibleWrong.first : correctIndex] = 100 - top;
    } else {
      final int rival = visibleWrong[random.nextInt(visibleWrong.length)];
      final bool correctFirst = random.nextDouble() < 0.5;
      values[correctIndex] = correctFirst ? top : second;
      values[rival] = correctFirst ? second : top;
      final double rest = 100 - top - second;
      final List<int> others = <int>[
        for (final int i in visibleWrong)
          if (i != rival) i,
      ];
      if (others.length == 1) {
        values[others.first] = rest;
      } else if (others.isNotEmpty) {
        final List<double> parts = _spread(random, rest, others.length);
        for (int i = 0; i < others.length; i++) {
          values[others[i]] = parts[i];
        }
      }
    }
  }

  final List<int> shares = _toHundred(values);
  _nearMiss(random, shares, visible);
  final int sum = shares.reduce((int a, int b) => a + b);
  assert(sum == 100, 'a poll that does not sum to 100 breaks the bars: $shares');
  return shares;
}

double _uniform(Random random, (double, double) range) =>
    range.$1 + random.nextDouble() * (range.$2 - range.$1);

double _informedChance({
  required String tier,
  required String category,
  required int rung,
  required int streak,
  required bool fiftyUsed,
}) {
  final double base = kAudienceBase[tier] ?? 0.62;
  final double categoryPull = kAudienceCategory[category] ?? 0.0;
  final int bandStart = switch (tier) {
    'easy' => 1,
    'medium' => 6,
    _ => 11,
  };
  final double drift = max(-0.048, -0.012 * (rung - bandStart));
  final double streakPull = min(0.05, 0.015 * max(0, streak - 1));
  final double fifty = fiftyUsed ? 0.10 : 0.0;
  return (base + categoryPull + drift + streakPull + fifty).clamp(0.20, 0.95);
}

(double, double) _informedRange(String tier) => switch (tier) {
      'easy' => (0.60, 0.86),
      'medium' => (0.54, 0.78),
      _ => (0.46, 0.70),
    };

(double, double) _misledLeadRange(String tier) => switch (tier) {
      'easy' => (0.42, 0.58),
      'medium' => (0.44, 0.60),
      _ => (0.46, 0.64),
    };

(int, int) _remainderRatio(String tier) => switch (tier) {
      'easy' => (6, 12),
      'medium' => (16, 22),
      _ => (30, 25),
    };

/// Lays [total] points over [slots] with a Dirichlet draw, so one wrong answer
/// is sometimes nearly as tall as the leader and sometimes a sliver.
List<double> _spread(Random random, double total, int slots) {
  if (slots <= 0 || total <= 0) {
    return const <double>[];
  }
  final double pick = random.nextDouble();
  final double alpha = pick < 0.45 ? 0.45 : (pick < 0.80 ? 1.2 : 3.0);
  final List<double> raw = <double>[
    for (int i = 0; i < slots; i++) _gamma(random, alpha),
  ];
  final double sum = raw.fold(0.0, (double a, double b) => a + b);
  return <double>[
    for (final double value in raw) total * (sum == 0 ? 1 / slots : value / sum),
  ];
}

/// Tightens a runaway leader, sometimes: the audience that nearly agrees is what
/// makes "the audience is split" happen at a steady rate. It runs on the whole
/// numbers, after rounding, so the leader it moves is the leader on the bars.
void _nearMiss(Random random, List<int> shares, List<int> visible) {
  if (visible.length < 2 || random.nextDouble() >= 0.12) {
    return;
  }
  final List<int> order = List<int>.of(visible)
    ..sort((int a, int b) => shares[b].compareTo(shares[a]));
  final int top = order[0];
  final int second = order[1];
  final int gap = shares[top] - shares[second];
  if (gap <= 5) {
    return;
  }
  final int move = max(1, (gap - 4) ~/ 2);
  shares[top] -= move;
  shares[second] += move;
}

/// Floors every share, then hands the leftover points to the largest fractions,
/// ties by index. The shares already sum to 100 before this runs; it is a
/// tidy-up, not a repair.
List<int> _toHundred(List<double> values) {
  final List<int> out = <int>[for (final double v in values) v.floor()];
  final int rest = 100 - out.reduce((int a, int b) => a + b);
  final List<int> order = <int>[0, 1, 2, 3]
    ..sort((int a, int b) {
      final int byFraction = (values[b] - values[b].floor())
          .compareTo(values[a] - values[a].floor());
      return byFraction != 0 ? byFraction : a.compareTo(b);
    });
  for (int i = 0; i < rest && i < order.length; i++) {
    out[order[i]] += 1;
  }
  return out;
}

double _gamma(Random random, double shape) {
  if (shape < 1) {
    final double u = random.nextDouble();
    return _gamma(random, shape + 1) * pow(u, 1 / shape).toDouble();
  }
  final double d = shape - 1 / 3;
  final double c = 1 / sqrt(9 * d);
  while (true) {
    double x;
    double v;
    do {
      x = _normal(random);
      v = 1 + c * x;
    } while (v <= 0);
    v = v * v * v;
    final double u = random.nextDouble();
    if (u < 1 - 0.0331 * x * x * x * x) return d * v;
    if (log(u) < 0.5 * x * x + d * (1 - v + log(v))) return d * v;
  }
}

double _normal(Random random) {
  final double u1 = 1 - random.nextDouble();
  final double u2 = random.nextDouble();
  return sqrt(-2 * log(u1)) * cos(2 * pi * u2);
}

/// Which of the five sentences fits these bars.
///
/// Order matters: a split is a split even when its leader is wrong, and
/// "misled" needs a real lead. The host reads the shape of the vote, never the
/// rung.
String millionairePollShape(List<int> shares, int correctIndex) {
  final List<int> order = <int>[0, 1, 2, 3]
    ..sort((int a, int b) => shares[b].compareTo(shares[a]));
  final int top = order[0];
  final int gap = shares[top] - shares[order[1]];
  if (gap <= 5) {
    return 'split';
  }
  if (top != correctIndex && shares[top] >= 40) {
    return 'misled';
  }
  if (top == correctIndex && shares[top] >= 65) {
    return 'confident';
  }
  return 'clueless';
}
