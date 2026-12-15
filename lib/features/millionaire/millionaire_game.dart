import 'dart:math';

import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/millionaire_strings.dart';
import 'package:flutter/foundation.dart';

/// Where a run is.
///
/// The four steps are the web mode's own (ask, pick, lock, reveal), plus the two
/// ends of a run: nothing dealt yet, and over.
enum MillionairePhase {
  /// No run yet: the start screen.
  idle,

  /// The question is up and no answer is locked. A pick can still change.
  asking,

  /// The answer is locked and cannot change. The show's last beat of doubt.
  locked,

  /// The answer is turned over. The next step is decided here.
  revealed,

  /// The run is over: won, walked away, or lost.
  finished,
}

/// The game of one run: the ladder, the question on it, the four choices, the
/// lifelines and how the run ended.
///
/// It owns no widgets and no timers, so a whole run can be played in a test with
/// no screen. Screens read it through a listener; the persistence file writes it
/// through [toJson] and reads it back through [restore].
class MillionaireGame extends ChangeNotifier {
  MillionaireGame({
    required this.bank,
    required MillionaireRound round,
    Random? random,
    List<MillionaireLifeline> lifelines = shippedLifelines,
  }) : _round = round,
       _random = random ?? Random(),
       lifelines = List<MillionaireLifeline>.unmodifiable(lifelines),
       _dealt = round.questions.map((MillionaireQuestion row) => row.id).toSet() {
    _speakAsk();
  }

  final MillionaireBank bank;

  /// The lifelines this run carries, in the order the bar draws them.
  final List<MillionaireLifeline> lifelines;

  final Random _random;

  MillionaireRound _round;

  /// Every question id this run has seen, so «غيّر السؤال» cannot hand back one
  /// the player already met tonight.
  final Set<String> _dealt;

  String playerName = MillionaireStrings.defaultName;

  int _rung = 1;
  MillionairePhase _phase = MillionairePhase.asking;
  int? _chosen;
  MillionaireOutcome _outcome = MillionaireOutcome.none;
  int _banked = 0;

  final Set<MillionaireLifeline> _used = <MillionaireLifeline>{};
  final Set<int> _removed = <int>{};
  List<int>? _audience;
  int? _phone;
  bool _hintShown = false;

  String _hostLine = '';

  // ---------------------------------------------------------------- getters

  int get rung => _rung;

  int get rungCount => kMillionaireRungCount;

  MillionairePhase get phase => _phase;

  MillionaireOutcome get outcome => _outcome;

  /// What the run is worth right now: the ladder value at the current rung while
  /// playing, and the final money once it is over.
  int get banked => _phase == MillionairePhase.finished ? _banked : kMillionaireAmounts[_rung - 1];

  int get amountForRung => kMillionaireAmounts[_rung - 1];

  MillionaireQuestion? get question => _round.at(_rung);

  int? get chosen => _chosen;

  bool get isCorrect => _chosen != null && _chosen == question?.correctIndex;

  /// Choices taken off the board by اختيارات / خمسين-خمسين.
  Set<int> get removed => Set<int>.unmodifiable(_removed);

  /// Audience percentages per choice, once الجمهور has been used.
  List<int>? get audience => _audience;

  /// The one answer التليفون suggests.
  int? get phone => _phone;

  bool get hintShown => _hintShown;

  String get hintText => question?.hint ?? '';

  bool get isOver => _phase == MillionairePhase.finished;

  bool isUsed(MillionaireLifeline lifeline) => _used.contains(lifeline);

  /// True while the answer can still be changed.
  bool get canPick => _phase == MillionairePhase.asking;

  bool get canLock => _phase == MillionairePhase.asking && _chosen != null;

  bool get canReveal => _phase == MillionairePhase.locked;

  /// The show lets the player take the money only on a rung they have already
  /// banked, and only after the right answer is on the board.
  bool get canWalkAway =>
      _phase == MillionairePhase.revealed &&
      isCorrect &&
      _rung < rungCount &&
      kMillionaireSafeRungs.contains(_rung);

  bool get canGoNext => _phase == MillionairePhase.revealed && isCorrect && _rung < rungCount;

  /// The host's current line, name already filled in.
  String get hostLine => _hostLine;

  // ------------------------------------------------------------------ play

  void setName(String name) {
    final String trimmed = name.trim();
    playerName = trimmed.isEmpty ? MillionaireStrings.defaultName : trimmed;
    _speakAsk();
    notifyListeners();
  }

  /// Chooses an answer. Allowed only while the answer is not locked, so a tap
  /// after the lock changes nothing.
  bool pick(int index) {
    if (!canPick || index < 0 || index > 3 || _removed.contains(index)) {
      return false;
    }
    _chosen = index;
    _hostLine = _line(MillionaireStrings.hostPick);
    notifyListeners();
    return true;
  }

  /// Locks the answer in. From here the four options are fixed.
  bool lock() {
    if (!canLock) {
      return false;
    }
    _phase = MillionairePhase.locked;
    _hostLine = _line(MillionaireStrings.hostLock);
    notifyListeners();
    return true;
  }

  /// Turns the answer over and settles the rung: a wrong answer ends the run on
  /// the last safe haven, and the top rung is a win.
  bool reveal() {
    if (!canReveal) {
      return false;
    }
    _phase = MillionairePhase.revealed;
    _hostLine = _line(MillionaireStrings.hostReveal);
    if (!isCorrect) {
      _outcome = MillionaireOutcome.lost;
      _banked = millionairePayout(rung: _rung, outcome: MillionaireOutcome.lost);
      _phase = MillionairePhase.finished;
    } else if (_rung == rungCount) {
      _outcome = MillionaireOutcome.won;
      _banked = kMillionaireAmounts.last;
      _phase = MillionairePhase.finished;
    }
    notifyListeners();
    return true;
  }

  /// Climbs one rung. The new question arrives with a clean board: no picks, no
  /// removals, no hint, and the lifelines already spent stay spent.
  bool next() {
    if (!canGoNext) {
      return false;
    }
    _rung += 1;
    _phase = MillionairePhase.asking;
    _chosen = null;
    _removed.clear();
    _audience = null;
    _phone = null;
    _hintShown = false;
    _speakAsk();
    notifyListeners();
    return true;
  }

  /// Takes the money on a banked rung and ends the run.
  bool walkAway() {
    if (!canWalkAway) {
      return false;
    }
    _outcome = MillionaireOutcome.walked;
    _banked = millionairePayout(rung: _rung, outcome: MillionaireOutcome.walked);
    _phase = MillionairePhase.finished;
    notifyListeners();
    return true;
  }

  /// Uses a lifeline. Returns false when it is spent, unknown to this run, or
  /// has nothing to do on this question — a lifeline never silently does
  /// nothing.
  bool useLifeline(MillionaireLifeline lifeline) {
    if (_phase != MillionairePhase.asking ||
        _used.contains(lifeline) ||
        !lifelines.contains(lifeline)) {
      return false;
    }
    final MillionaireQuestion? current = question;
    if (current == null) {
      return false;
    }
    switch (lifeline) {
      case MillionaireLifeline.choices:
      case MillionaireLifeline.fiftyFifty:
        _removeTwoWrong(current);
      case MillionaireLifeline.hint:
        if (!current.hasHint) {
          return false;
        }
        _hintShown = true;
      case MillionaireLifeline.change:
        if (!_swapQuestion(current)) {
          return false;
        }
      case MillionaireLifeline.audience:
        _audience = _audienceVote(current);
      case MillionaireLifeline.phone:
        _phone = _phoneSuggestion(current);
    }
    _used.add(lifeline);
    notifyListeners();
    return true;
  }

  void _removeTwoWrong(MillionaireQuestion current) {
    final List<int> wrong = <int>[
      for (int i = 0; i < 4; i++)
        if (i != current.correctIndex) i,
    ]..shuffle(_random);
    _removed
      ..clear()
      ..addAll(wrong.take(2));
    if (_chosen != null && _removed.contains(_chosen)) {
      _chosen = null;
    }
  }

  /// Swaps the question for a spare from the same tier and starts the beat over.
  bool _swapQuestion(MillionaireQuestion current) {
    final List<MillionaireQuestion> pool =
        bank.byTier[current.tier] ?? const <MillionaireQuestion>[];
    final List<MillionaireQuestion> spares = pool
        .where((MillionaireQuestion row) => !_dealt.contains(row.id))
        .toList(growable: false);
    if (spares.isEmpty) {
      return false;
    }
    final MillionaireQuestion replacement = spares[_random.nextInt(spares.length)];
    _dealt.add(replacement.id);
    _round = _round.replaceAt(_rung, replacement);
    _chosen = null;
    _removed.clear();
    _audience = null;
    _phone = null;
    _hintShown = false;
    _speakAsk();
    return true;
  }

  /// What the studio would have voted: the right answer most of the time, and
  /// the split getting tighter as the ladder climbs.
  ///
  /// Only the answers still on the board are polled, so a share never lands on
  /// one خمسين-خمسين took away, and the wrong answers are drawn in a fresh order
  /// first, so the biggest share does not always sit right after the right one
  /// and give the answer away.
  List<int> _audienceVote(MillionaireQuestion current) {
    final int correctShare = switch (current.tier) {
      'easy' => 55 + _random.nextInt(26),
      'medium' => 45 + _random.nextInt(26),
      _ => 35 + _random.nextInt(26),
    };
    final List<int> wrong = <int>[
      for (int i = 0; i < 4; i++)
        if (i != current.correctIndex && !_removed.contains(i)) i,
    ]..shuffle(_random);
    final List<int> votes = List<int>.filled(4, 0);
    votes[current.correctIndex] = correctShare;
    int left = 100 - correctShare;
    for (int k = 0; k < wrong.length; k += 1) {
      final int share = k == wrong.length - 1
          ? left
          : (left * (40 + _random.nextInt(21)) / 100).round();
      votes[wrong[k]] = share;
      left -= share;
    }
    return votes;
  }

  /// The one answer a friend on the phone suggests. Better on the easy rungs,
  /// because that is how a friend behaves.
  int _phoneSuggestion(MillionaireQuestion current) {
    final int confidence = switch (current.tier) {
      'easy' => 80,
      'medium' => 65,
      _ => 55,
    };
    if (_random.nextInt(100) < confidence) {
      return current.correctIndex;
    }
    final List<int> wrong = <int>[
      for (int i = 0; i < 4; i++)
        if (i != current.correctIndex && !_removed.contains(i)) i,
    ];
    return wrong.isEmpty ? current.correctIndex : wrong[_random.nextInt(wrong.length)];
  }

  void _speakAsk() {
    _hostLine = _line(MillionaireStrings.hostAsk);
  }

  String _line(List<String> lines) {
    if (lines.isEmpty) {
      return '';
    }
    return MillionaireStrings.withName(lines[_random.nextInt(lines.length)], playerName);
  }

  // ----------------------------------------------------------- persistence

  /// Everything a restart needs, and nothing a restart can derive.
  Map<String, Object?> toJson() => <String, Object?>{
    'bank': bank.version,
    'rung': _rung,
    'phase': _phase.name,
    'chosen': _chosen,
    'outcome': _outcome.name,
    'banked': _banked,
    'player': playerName,
    'used': _used.map((MillionaireLifeline lifeline) => lifeline.name).toList(),
    'removed': _removed.toList(),
    'audience': _audience,
    'phone': _phone,
    'hint': _hintShown,
    'dealt': _dealt.toList(),
    'round': _round.questions.map((MillionaireQuestion row) => row.toJson()).toList(),
  };

  /// Reads a saved run back.
  ///
  /// A saved run from a different bank version is refused rather than resumed:
  /// the questions it holds may no longer exist, and a half-restored ladder is
  /// worse than a fresh one. Throws [MillionaireBankFormatException].
  static MillionaireGame restore(MillionaireBank bank, Object? raw, {Random? random}) {
    if (raw is! Map) {
      throw const MillionaireBankFormatException('المحفوظ مش object');
    }
    if (raw['bank'] != bank.version) {
      throw MillionaireBankFormatException(
        'المحفوظ من بنك ${raw['bank']} والمحمّل ${bank.version}',
      );
    }
    final Object? rows = raw['round'];
    if (rows is! List || rows.length != kMillionaireRungCount) {
      throw const MillionaireBankFormatException('الجولة المحفوظة مش ١٥ سؤال');
    }
    final MillionaireRound round = MillionaireRound(
      questions: rows.map(MillionaireQuestion.fromJson).toList(growable: false),
    );
    final MillionaireGame game = MillionaireGame(bank: bank, round: round, random: random);
    game
      .._rung = ((raw['rung'] as int?) ?? 1).clamp(1, kMillionaireRungCount).toInt()
      .._chosen = raw['chosen'] as int?
      .._banked = raw['banked'] as int? ?? 0
      ..playerName = raw['player'] as String? ?? MillionaireStrings.defaultName
      .._hintShown = raw['hint'] == true;
    game._phase = MillionairePhase.values.firstWhere(
      (MillionairePhase phase) => phase.name == raw['phase'],
      orElse: () => MillionairePhase.asking,
    );
    game._outcome = MillionaireOutcome.values.firstWhere(
      (MillionaireOutcome outcome) => outcome.name == raw['outcome'],
      orElse: () => MillionaireOutcome.none,
    );
    for (final Object? name in (raw['used'] as List?) ?? const <Object?>[]) {
      for (final MillionaireLifeline lifeline in MillionaireLifeline.values) {
        if (lifeline.name == name) {
          game._used.add(lifeline);
        }
      }
    }
    for (final Object? index in (raw['removed'] as List?) ?? const <Object?>[]) {
      if (index is int) {
        game._removed.add(index);
      }
    }
    final Object? audience = raw['audience'];
    if (audience is List && audience.length == 4) {
      game._audience = audience
          .map((Object? value) => value is int ? value : 0)
          .toList(growable: false);
    }
    game._phone = raw['phone'] as int?;
    for (final Object? id in (raw['dealt'] as List?) ?? const <Object?>[]) {
      if (id is String) {
        game._dealt.add(id);
      }
    }
    game._speakAsk();
    return game;
  }
}
