import 'dart:math';

import 'package:family_quiz/features/millionaire/millionaire_audience.dart';
import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_friend.dart';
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

/// What a lifeline did.
enum LifelineResult {
  /// It did its job and is now spent.
  spent,

  /// The friend had nothing and said so. Nothing is spent.
  refused,

  /// Already used, not in this run, or nothing to do on this question.
  unavailable,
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

  /// Right answers in a row before this question. The audience reads it: a
  /// family on a run believes itself more. It never survives a miss, because a
  /// miss ends the run.
  int _streak = 0;
  MillionairePhase _phase = MillionairePhase.asking;
  int? _chosen;
  MillionaireOutcome _outcome = MillionaireOutcome.none;
  int _banked = 0;

  final Set<MillionaireLifeline> _used = <MillionaireLifeline>{};
  final Set<int> _removed = <int>{};
  List<int>? _audience;

  /// What the friend on the phone said, or null before anyone called him.
  FriendCall? _friend;

  /// The question a friend refused to help on. An apology greys the medal for
  /// that question and gives the lifeline back on the next one: a refusal that
  /// cost the lifeline would read as a bug, and a free retry on the same
  /// question would be the exploit.
  String? _friendRefusedFor;
  bool _hintShown = false;

  String _hostLine = '';

  // ---------------------------------------------------------------- getters

  int get rung => _rung;

  int get streak => _streak;

  int get rungCount => kMillionaireRungCount;

  MillionairePhase get phase => _phase;

  MillionaireOutcome get outcome => _outcome;

  /// What the run is worth right now: the ladder value at the current rung while
  /// playing, and the final money once it is over.
  int get banked => _phase == MillionairePhase.finished ? _banked : kMillionaireAmounts[_rung - 1];

  int get amountForRung => kMillionaireAmounts[_rung - 1];

  MillionaireQuestion? get question => _round.at(_rung);

  int? get chosen => _chosen;

  /// A player can advance only after a correct reveal. Earlier rungs are
  /// therefore known even when restoring a run saved by an older version.
  List<MillionaireQuestion> get completedQuestions => isOver
      ? List<MillionaireQuestion>.unmodifiable(_round.questions.take(_rung))
      : const <MillionaireQuestion>[];

  bool get isCorrect => _chosen != null && _chosen == question?.correctIndex;

  /// Choices taken off the board by اختيارات / خمسين-خمسين.
  Set<int> get removed => Set<int>.unmodifiable(_removed);

  /// Audience percentages per choice, once الجمهور has been used.
  List<int>? get audience => _audience;

  /// The one answer التليفون suggests.
  /// The answer he named, if he named one. The plate highlight and the saved
  /// format read this.
  int? get phone => _friend is FriendAnswered ? (_friend! as FriendAnswered).index : null;

  FriendCall? get friendCall => _friend;

  bool get hintShown => _hintShown;

  String get hintText => question?.hint ?? '';

  bool get isOver => _phase == MillionairePhase.finished;

  bool isUsed(MillionaireLifeline lifeline) => lifeline == MillionaireLifeline.phone
      ? _used.contains(lifeline) || _friendRefusedFor == question?.id
      : _used.contains(lifeline);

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
    if (isCorrect) {
      _streak += 1;
    }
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
    _friend = null;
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
  LifelineResult useLifeline(MillionaireLifeline lifeline) {
    if (_phase != MillionairePhase.asking ||
        _used.contains(lifeline) ||
        !lifelines.contains(lifeline)) {
      return LifelineResult.unavailable;
    }
    final MillionaireQuestion? current = question;
    if (current == null) {
      return LifelineResult.unavailable;
    }
    switch (lifeline) {
      case MillionaireLifeline.choices:
      case MillionaireLifeline.fiftyFifty:
        _removeTwoWrong(current);
      case MillionaireLifeline.hint:
        if (!current.hasHint) {
          return LifelineResult.unavailable;
        }
        _hintShown = true;
      case MillionaireLifeline.change:
        if (!_swapQuestion(current)) {
          return LifelineResult.unavailable;
        }
      case MillionaireLifeline.audience:
        _audience = millionaireAudiencePoll(
          questionId: current.id,
          tier: current.tier,
          category: current.category,
          rung: _rung,
          streak: _streak,
          fiftyUsed: _used.contains(MillionaireLifeline.fiftyFifty),
          correctIndex: current.correctIndex,
          removed: _removed,
          random: _random,
        );
      case MillionaireLifeline.phone:
        final FriendCall call = millionaireFriendCall(
          questionId: current.id,
          tier: current.tier,
          correctIndex: current.correctIndex,
          removed: _removed,
          random: _random,
        );
        _friend = call;
        if (call is FriendRefused) {
          // Nothing was spent: he apologised, the medal greys for this question
          // and comes back on the next one.
          _friendRefusedFor = current.id;
          notifyListeners();
          return LifelineResult.refused;
        }
        if (call is FriendEliminated) {
          _removed.add(call.index);
          if (_chosen == call.index) {
            _chosen = null;
          }
        }
    }
    _used.add(lifeline);
    notifyListeners();
    return LifelineResult.spent;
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
    _friend = null;
    _hintShown = false;
    _speakAsk();
    return true;
  }

  String _line(List<String> lines) {
    if (lines.isEmpty) {
      return '';
    }
    return MillionaireStrings.withName(lines[_random.nextInt(lines.length)], playerName);
  }

  void _speakAsk() {
    _hostLine = _line(MillionaireStrings.hostAsk);
  }

  /// Reads the friend back, preferring the new shape and falling back to the
  /// answer index older saves carry.
  void _restoreFriend(Map<Object?, Object?> raw) {
    final Object? friend = raw['friend'];
    if (friend is Map) {
      final Object? index = friend['index'];
      final String? register = friend['register'] as String?;
      switch (friend['kind']) {
        case 'answered':
          _friend = FriendAnswered(
            index as int,
            FriendRegister.values.firstWhere(
              (FriendRegister value) => value.name == register,
              orElse: () => FriendRegister.hedging,
            ),
          );
        case 'eliminated':
          _friend = FriendEliminated(index as int);
        case 'refused':
          _friend = const FriendRefused();
      }
      _friendRefusedFor = friend['refusedFor'] as String?;
      return;
    }
    final Object? phone = raw['phone'];
    if (phone is int) {
      _friend = FriendAnswered(phone, FriendRegister.hedging);
    }
  }

  /// Everything a restart needs, and nothing a restart can derive.
  Map<String, Object?> toJson() => <String, Object?>{
    'bank': bank.version,
    'rung': _rung,
    'streak': _streak,
    'phase': _phase.name,
    'chosen': _chosen,
    'outcome': _outcome.name,
    'banked': _banked,
    'player': playerName,
    'used': _used.map((MillionaireLifeline lifeline) => lifeline.name).toList(),
    'removed': _removed.toList(),
    'audience': _audience,
    'phone': phone,
    'friend': _friend == null
        ? null
        : <String, Object?>{
            'kind': switch (_friend!) {
              FriendAnswered() => 'answered',
              FriendEliminated() => 'eliminated',
              FriendRefused() => 'refused',
            },
            'index': switch (_friend!) {
              FriendAnswered(:final int index) => index,
              FriendEliminated(:final int index) => index,
              FriendRefused() => null,
            },
            'register': _friend is FriendAnswered
                ? (_friend! as FriendAnswered).register.name
                : null,
            'refusedFor': _friendRefusedFor,
          },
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
      .._streak = raw['streak'] as int? ?? 0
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
    game._restoreFriend(raw);
    for (final Object? id in (raw['dealt'] as List?) ?? const <Object?>[]) {
      if (id is String) {
        game._dealt.add(id);
      }
    }
    game._speakAsk();
    return game;
  }
}
