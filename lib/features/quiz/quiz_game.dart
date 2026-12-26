import 'dart:math';

import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/question_deck.dart';
import 'package:family_quiz/features/characters/referee/referee_pose.dart';
import 'package:family_quiz/features/quiz/quiz_resume.dart';
import 'package:flutter/foundation.dart';

/// Where the quiz mode is right now.
enum QuizPhase {
  /// Choosing categories, rows and teams.
  setup,

  /// The categories x difficulty board.
  board,

  /// One question on screen.
  question,

  /// Final scores.
  result,
}

/// One answered question, kept for the turn logic (who plays next, streaks)
/// and for the result sheet.
@immutable
class QuizLogEntry {
  const QuizLogEntry({
    required this.team,
    required this.player,
    required this.category,
    required this.tier,
    required this.correct,
    required this.points,
    required this.seconds,
    this.stealTeam,
    this.stealPoints = 0,
  });

  final int team;
  final String player;
  final String category;
  final Tier tier;
  final bool correct;

  /// Points this answer put on the board, for [team] or for [stealTeam].
  final int points;

  /// Seconds the team spent before answering.
  final int seconds;

  /// Set when the other team stole the question in a challenge.
  final int? stealTeam;
  final int stealPoints;
}

/// A team's live state: name, players, score and what is left of its lifelines.
class QuizTeam {
  QuizTeam({required this.name, required this.players});

  String name;
  List<String> players;
  int score = 0;

  /// The game's own lifeline allowance: choices twice per team, hint once,
  /// change question once.
  int choicesLeft = 2;
  int hintLeft = 1;
  int changeLeft = 1;

  QuizTeam copy() {
    return QuizTeam(name: name, players: List<String>.of(players))
      ..score = score
      ..choicesLeft = choicesLeft
      ..hintLeft = hintLeft
      ..changeLeft = changeLeft;
  }
}

/// The question on screen and everything the players can still change about it.
class QuizCurrent {
  QuizCurrent({
    required this.team,
    required this.categoryIndex,
    required this.tier,
    required this.question,
    required this.optionOrder,
    required this.secondsLeft,
  });

  final int team;
  final int categoryIndex;
  final Tier tier;
  final Question question;

  /// A fresh order for the four choices, drawn once per question so a rebuild,
  /// the timer or an undo can never move them under the players' eyes. The
  /// correct answer is matched by text, never by position.
  final List<int> optionOrder;

  /// Which clue «من أنا» is on: 0 is the hardest, 2 the easiest.
  int stage = 0;

  bool halved = false;
  bool hinted = false;
  bool answerVisible = false;
  bool timeUp = false;
  bool timerRunning = true;
  int timerRevision = 0;
  int secondsLeft;

  /// 0 = no challenge, 1 = offered to the other team, 2 = the other team is answering.
  int challengeStep = 0;
  int challengePoints = 0;

  QuizCurrent copy() {
    return QuizCurrent(
        team: team,
        categoryIndex: categoryIndex,
        tier: tier,
        question: question,
        optionOrder: List<int>.of(optionOrder),
        secondsLeft: secondsLeft,
      )
      ..stage = stage
      ..halved = halved
      ..hinted = hinted
      ..answerVisible = answerVisible
      ..timeUp = timeUp
      ..timerRevision = timerRevision
      ..timerRunning = timerRunning
      ..challengeStep = challengeStep
      ..challengePoints = challengePoints;
  }
}

/// The quiz board's engine: board state, turn logic, lifelines and scoring.
class QuizGame extends ChangeNotifier {
  QuizGame({required this.bank, int? seed, this.challengeEnabled = true})
    : _deck = QuestionDeck(bank: bank, seed: seed),
      _random = Random(seed) {
    for (final BankCategory category in bank.categories.take(defaultCategoryCount)) {
      _selected.add(category.name);
    }
    _teams = <QuizTeam>[
      // Empty, not «لاعب ١»: a name nobody typed is not a name, and the host must
      // never be able to read a placeholder out loud as if it were one. The
      // screen shows the position; the state keeps only what was typed.
      QuizTeam(name: 'الفريق الأول', players: <String>['']),
      QuizTeam(name: 'الفريق الثاني', players: <String>['']),
    ];
    _used = _emptyUsed();
  }

  /// How many categories a fresh board starts with, the same seven the HTML
  /// build defaults to.
  static const int defaultCategoryCount = 7;

  /// The game's answer time, in seconds.
  static const int questionSeconds = 60;

  /// Rows on the board: the bank's own three tiers.
  static const int maxRows = 3;

  final QuestionBank bank;
  final QuestionDeck _deck;
  final Random _random;

  bool challengeEnabled;

  QuizPhase phase = QuizPhase.setup;

  int _turn = 0;
  late List<QuizTeam> _teams;
  late List<List<List<bool>>> _used;
  final List<QuizLogEntry> _log = <QuizLogEntry>[];
  final List<_Snapshot> _history = <_Snapshot>[];

  /// Selected category names, in bank order.
  final List<String> _selected = <String>[];

  int _rows = maxRows;

  QuizCurrent? _current;

  /// The reaction the host is playing, and a serial that changes every time it
  /// is set. The field rather than a getter over the log is the point:
  /// `log.last.stealTeam` stays set until the next entry, so a widget reading it
  /// would hold a steal reaction over every later question.
  RefereeReaction? _hostReaction;
  int _hostSerial = 0;

  RefereeReaction? get hostReaction => _hostReaction;

  int get hostSerial => _hostSerial;
  bool _changing = false;
  int? _tiebreakWinner;

  // ---------------------------------------------------------------- getters

  List<QuizTeam> get teams => List<QuizTeam>.unmodifiable(_teams);

  QuizTeam team(int index) => _teams[index];

  int get turn => _turn;

  int get rows => _rows;

  bool get changing => _changing;

  QuizCurrent? get current => _current;

  int? get tiebreakWinner => _tiebreakWinner;

  List<QuizLogEntry> get log => List<QuizLogEntry>.unmodifiable(_log);

  bool get canUndo => _history.isNotEmpty;

  /// The categories on the board, in bank order.
  List<String> get categories {
    final List<String> all = bank.categoryNames;
    return <String>[
      for (final String name in all)
        if (_selected.contains(name)) name,
    ];
  }

  bool isSelected(String category) => _selected.contains(category);

  /// A category can be played when every selected row has at least one question.
  bool isCategoryPlayable(String category, {int? rowCount}) {
    final BankCategory? found = bank.category(category);
    if (found == null) {
      return false;
    }
    final int count = rowCount ?? _rows;
    for (int row = 0; row < count; row++) {
      if (found.countIn(Tier.values[row]) < 1) {
        return false;
      }
    }
    return true;
  }

  int get totalCells => categories.length * _rows;

  int get questionsPlayed => _log.length;

  int remainingFor(int teamIndex) {
    int left = 0;
    for (int c = 0; c < categories.length; c++) {
      for (int row = 0; row < _rows; row++) {
        if (!_used[teamIndex][c][row]) {
          left++;
        }
      }
    }
    return left;
  }

  int doneBy(int teamIndex) => totalCells - remainingFor(teamIndex);

  bool isUsed(int teamIndex, int categoryIndex, int row) {
    return _used[teamIndex][categoryIndex][row];
  }

  /// The cell's outcome for the log, or null when it is still open.
  QuizLogEntry? entryFor(int teamIndex, int categoryIndex, int row) {
    final String category = categories[categoryIndex];
    for (final QuizLogEntry entry in _log) {
      if (entry.team == teamIndex && entry.category == category && entry.tier == Tier.values[row]) {
        return entry;
      }
    }
    return null;
  }

  /// The cell's outcome for whoever played it tonight, or null when nobody has.
  ///
  /// [entryFor] answers for one team, which is what the turn rules need. The
  /// board needs the other question - has this cell been taken at all - because
  /// a cell the other team answered is not a fresh cell on screen.
  QuizLogEntry? playedEntry(int categoryIndex, int row) {
    final String category = categories[categoryIndex];
    for (final QuizLogEntry entry in _log) {
      if (entry.category == category && entry.tier == Tier.values[row]) {
        return entry;
      }
    }
    return null;
  }

  /// The player whose turn it is, or an empty string when nobody typed a name.
  ///
  /// Empty is a real answer, not a missing one: an unnamed player is unnamed, and
  /// every line that says a name has to read whole without one. Returning
  /// «لاعب ١» here would put a position into the host's mouth as if it were a
  /// name, which is the one thing the roster must never do.
  String currentPlayer(int teamIndex) {
    final List<String> players = _teams[teamIndex].players;
    if (players.isEmpty) {
      return '';
    }
    return players[doneBy(teamIndex) % players.length].trim();
  }

  /// Correct answers in a row for a team, newest first.
  int streak(int teamIndex) {
    int count = 0;
    for (int i = _log.length - 1; i >= 0; i--) {
      final QuizLogEntry entry = _log[i];
      if (entry.team != teamIndex) {
        continue;
      }
      if (entry.correct) {
        count++;
      } else {
        break;
      }
    }
    return count;
  }

  /// Points the question on screen is worth right now.
  int currentPoints() {
    final QuizCurrent? c = _current;
    if (c == null) {
      return 0;
    }
    final int base = c.tier.points;
    if (c.question.format == QuestionFormat.whoAmI) {
      return _whoPoints(base, c.stage);
    }
    int value = c.halved ? base ~/ 2 : base;
    if (c.hinted) {
      value = max(0, value - 5);
    }
    return value;
  }

  static int _whoPoints(int base, int stage) {
    switch (stage) {
      case 0:
        return base;
      case 1:
        return (base / 2).round();
      default:
        return (base * 0.27).round();
    }
  }

  bool get hasHintText => (_current?.question.hint ?? '').trim().isNotEmpty;

  /// Lifelines that the current question cannot use at all: «من أنا» has no
  /// choices and no hint, and a question without hint text cannot sell one.
  ///
  /// A «صح أم خطأ» item is excluded from the choices lifeline too. Its two
  /// options are in the question text, so the lifeline reveals nothing and its
  /// only effect would be to halve the points for free knowledge. The options
  /// are drawn without it, and the button is absent rather than greyed - the
  /// same way «من أنا» omits it.
  bool get choicesAllowed =>
      _current != null &&
      _current!.question.format != QuestionFormat.whoAmI &&
      _current!.question.choices.isNotEmpty &&
      !_current!.question.optionsAreVerdicts;

  /// A hint can be sold on this row at all: the format allows one and the
  /// bank has text for it.
  ///
  /// The second term is not a detail. Without it the chip stayed live on every
  /// row the bank has nothing for - 2,527 of the tree's 5,801 items - and a tap
  /// bought «مفيش تلميح على السؤال ده». `useHint()` already refused, so no
  /// lifeline was ever lost; what was wrong was a chip offering something it
  /// did not have. The web build settled this in 9.90, drawing its chip off on
  /// such a row because it "spent a tap to say nothing on 72.9% of the bank".
  ///
  /// No category list is needed for this: a shelf can be partly hinted (أمثال
  /// شعبية is 116 of 178), so the row is the only honest place to ask.
  bool get hintAllowed =>
      _current != null &&
      _current!.question.format != QuestionFormat.whoAmI &&
      hasHintText;

  // ---------------------------------------------------------------- setup

  void toggleCategory(String name) {
    if (_selected.contains(name)) {
      // Deselecting the last one is allowed: an empty board is a real state,
      // [setupBlocker] names it and [startGame] refuses to start from it, so
      // the setup screen can let the family clear everything and see the
      // start button leave rather than trapping one category on the board.
      _selected.remove(name);
    } else if (isCategoryPlayable(name)) {
      _selected.add(name);
    }
    notifyListeners();
  }

  void setRows(int rows) {
    final int next = rows.clamp(1, maxRows);
    if (next == _rows) {
      return;
    }
    _rows = next;
    _selected.removeWhere((String name) => !isCategoryPlayable(name));
    notifyListeners();
  }

  void setTeamName(int teamIndex, String name) {
    _teams[teamIndex].name = name.trim().isEmpty
        ? (teamIndex == 0 ? 'الفريق الأول' : 'الفريق الثاني')
        : name.trim();
    notifyListeners();
  }

  void setPlayer(int teamIndex, int index, String name) {
    final List<String> players = _teams[teamIndex].players;
    if (index < 0 || index >= players.length) {
      return;
    }
    players[index] = name;
    notifyListeners();
  }

  /// Three a side: the game was designed around teams of one to three, and a
  /// roster longer than the team bar can hold is a roster nobody can read.
  static const int maxPlayersPerTeam = 3;

  void addPlayer(int teamIndex) {
    if (_teams[teamIndex].players.length >= maxPlayersPerTeam) {
      return;
    }
    _teams[teamIndex].players.add('');
    notifyListeners();
  }

  /// Moves a player to the other team, if that team has room.
  ///
  /// One tap rather than a drag: the player lives in the card that names their
  /// team, so moving them is the only thing the control has to say.
  bool movePlayer(int teamIndex, int index) {
    final int other = teamIndex == 0 ? 1 : 0;
    final List<String> from = _teams[teamIndex].players;
    final List<String> to = _teams[other].players;
    if (index < 0 || index >= from.length || to.length >= maxPlayersPerTeam) {
      return false;
    }
    if (from.length <= 1) {
      return false;
    }
    to.add(from.removeAt(index));
    notifyListeners();
    return true;
  }

  void removePlayer(int teamIndex, int index) {
    final List<String> players = _teams[teamIndex].players;
    if (players.length <= 1 || index < 0 || index >= players.length) {
      return;
    }
    players.removeAt(index);
    notifyListeners();
  }

  /// Why the game cannot start yet, or null when it can.
  String? get setupBlocker {
    if (categories.isEmpty) {
      return 'اختار تصنيف واحد على الأقل';
    }
    // No rule about names. A family that opens the app and wants to play plays:
    // a team with nobody named is a team whose players are unnamed, not a form
    // that has to be filled in first. Every line that would say a name reads
    // whole without one.
    return null;
  }

  void startGame() {
    if (setupBlocker != null) {
      return;
    }
    _resetGame();
    phase = QuizPhase.board;
    notifyListeners();
  }

  void _resetGame() {
    _turn = 0;
    _used = _emptyUsed();
    _log.clear();
    _history.clear();
    _current = null;
    _changing = false;
    _tiebreakWinner = null;
    _deck.reset();
    for (final QuizTeam team in _teams) {
      team
        ..score = 0
        ..choicesLeft = 2
        ..hintLeft = 1
        ..changeLeft = 1;
    }
  }

  void backToSetup() {
    _resetGame();
    phase = QuizPhase.setup;
    notifyListeners();
  }

  void playAgain() {
    _resetGame();
    phase = QuizPhase.board;
    notifyListeners();
  }

  // ---------------------------------------------------------------- board

  /// Whether the bank has any question for this cell at all.
  ///
  /// A cell whose scope is empty used to look live and do nothing when pressed:
  /// [openQuestion] returns false and the screen has no way to say why. The
  /// board draws those cells closed instead, so a dead cell is never a silent
  /// tap.
  bool cellPlayable(int categoryIndex, int row) {
    if (categoryIndex < 0 || categoryIndex >= categories.length) {
      return false;
    }
    if (row < 0 || row >= _rows) {
      return false;
    }
    return bank.questions(category: categories[categoryIndex], tier: Tier.values[row]).isNotEmpty;
  }

  /// Opens the question in a cell, or starts the «change question» pick.
  bool openQuestion(int categoryIndex, int row) {
    if (phase != QuizPhase.board) {
      return false;
    }
    // A new question clears the last verdict's reaction; the host goes back to
    // whatever his beat decides.
    if (_hostReaction != null) {
      _setHostReaction(null);
    }
    if (categoryIndex < 0 || categoryIndex >= categories.length) {
      return false;
    }
    if (row < 0 || row >= _rows) {
      return false;
    }
    final int team = _turn;
    if (_used[team][categoryIndex][row]) {
      return false;
    }
    if (_changing && categoryIndex != _current?.categoryIndex) {
      return false;
    }
    final Tier tier = Tier.values[row];
    final Question? question = _deck.draw(category: categories[categoryIndex], tier: tier);
    if (question == null) {
      return false;
    }
    _snap();
    if (_changing) {
      _teams[team].changeLeft = max(0, _teams[team].changeLeft - 1);
      _changing = false;
    }
    _current = QuizCurrent(
      team: team,
      categoryIndex: categoryIndex,
      tier: tier,
      question: question,
      optionOrder: _shuffledOrder(question.choices.length),
      secondsLeft: questionSeconds,
    );
    phase = QuizPhase.question;
    notifyListeners();
    return true;
  }

  /// «غيّر السؤال»: pick another cell in the same category.
  bool beginChange() {
    final QuizCurrent? c = _current;
    if (c == null || phase != QuizPhase.question || c.challengeStep != 0) {
      return false;
    }
    if (_teams[c.team].changeLeft < 1 || !canChange()) {
      return false;
    }
    _snap();
    _changing = true;
    phase = QuizPhase.board;
    notifyListeners();
    return true;
  }

  bool canChange() {
    final QuizCurrent? c = _current;
    if (c == null || _teams[c.team].changeLeft < 1) {
      return false;
    }
    for (int row = 0; row < _rows; row++) {
      if (row != c.tier.index && !_used[c.team][c.categoryIndex][row]) {
        return true;
      }
    }
    return false;
  }

  void cancelChange() {
    if (!_changing) {
      return;
    }
    _changing = false;
    phase = QuizPhase.question;
    notifyListeners();
  }

  // ---------------------------------------------------------------- question

  /// Choices lifeline: shows the four choices and halves the points.
  bool useChoices() {
    final QuizCurrent? c = _current;
    if (c == null || phase != QuizPhase.question || c.challengeStep != 0) {
      return false;
    }
    if (!choicesAllowed || c.halved || _teams[c.team].choicesLeft < 1) {
      return false;
    }
    _snap();
    _teams[c.team].choicesLeft--;
    c.halved = true;
    _resetTimer();
    notifyListeners();
    return true;
  }

  /// Hint lifeline: shows the hint and takes 5 points off. Spends nothing when
  /// the question carries no hint text.
  bool useHint() {
    final QuizCurrent? c = _current;
    if (c == null || phase != QuizPhase.question || c.challengeStep != 0) {
      return false;
    }
    if (!hintAllowed || c.hinted || _teams[c.team].hintLeft < 1 || !hasHintText) {
      return false;
    }
    _snap();
    _teams[c.team].hintLeft--;
    c.hinted = true;
    _resetTimer();
    notifyListeners();
    return true;
  }

  /// Reveals the answer. The players keep judging afterwards: the sheet sits
  /// above the action row and never covers it.
  void revealAnswer() {
    final QuizCurrent? c = _current;
    if (c == null || c.answerVisible) {
      return;
    }
    c.answerVisible = true;
    notifyListeners();
  }

  void hideAnswer() {
    final QuizCurrent? c = _current;
    if (c == null || !c.answerVisible) {
      return;
    }
    c.answerVisible = false;
    notifyListeners();
  }

  /// Covers over a live question: the lifeline confirmations, the explanation,
  /// the leave guard. The clock stops while one is open and starts again when
  /// the last one closes.
  ///
  /// A timer that runs under a cover takes seconds off a team for time they
  /// could not spend looking at the question - twenty of sixty seconds reading
  /// a confirmation is a tax, not a game. Only what was running before is
  /// restored, so a pause the family chose stays paused when the dialog closes.
  int _covers = 0;
  bool _ranBeforeCover = false;

  int get openCovers => _covers;

  void coverOpened() {
    _covers++;
    if (_covers > 1) {
      return;
    }
    final QuizCurrent? c = _current;
    _ranBeforeCover = c?.timerRunning ?? false;
    if (c != null && c.timerRunning) {
      c.timerRunning = false;
      notifyListeners();
    }
  }

  void coverClosed() {
    if (_covers == 0) {
      return;
    }
    _covers--;
    if (_covers > 0) {
      return;
    }
    final QuizCurrent? c = _current;
    if (_ranBeforeCover && c != null && c.secondsLeft > 0 && !c.timeUp) {
      c.timerRunning = true;
      notifyListeners();
    }
    _ranBeforeCover = false;
  }

  /// Runs [open] as a cover: the clock is held for as long as the thing it
  /// returns is on screen, whatever it throws or however it is dismissed.
  Future<T?> underCover<T>(Future<T?> Function() open) async {
    coverOpened();
    try {
      return await open();
    } finally {
      coverClosed();
    }
  }

  void tickDown() {
    final QuizCurrent? c = _current;
    if (c == null || !c.timerRunning || c.secondsLeft <= 0) {
      return;
    }
    c.secondsLeft--;
    if (c.secondsLeft == 0) {
      c.timerRunning = false;
      c.timeUp = true;
    }
    notifyListeners();
  }

  void toggleTimer() {
    final QuizCurrent? c = _current;
    if (c == null) {
      return;
    }
    if (c.secondsLeft <= 0) {
      _resetTimer();
    } else {
      c.timerRunning = !c.timerRunning;
    }
    notifyListeners();
  }

  void restartTimer() {
    if (_current == null) {
      return;
    }
    _resetTimer();
    notifyListeners();
  }

  void _resetTimer() {
    final QuizCurrent? c = _current;
    if (c == null) {
      return;
    }
    c
      ..timerRevision = c.timerRevision + 1
      ..secondsLeft = questionSeconds
      ..timeUp = false
      ..timerRunning = true;
  }

  /// The team answered correctly.
  bool award() {
    final QuizCurrent? c = _current;
    if (c == null || phase != QuizPhase.question || c.challengeStep != 0) {
      return false;
    }
    final int points = currentPoints();
    _snap();
    _teams[c.team].score += points;
    _finish(correct: true, points: points, team: c.team);
    notifyListeners();
    return true;
  }

  /// The team answered wrong: the next clue in «من أنا», a challenge offer, or
  /// the end of the question.
  bool wrong() {
    final QuizCurrent? c = _current;
    if (c == null || phase != QuizPhase.question) {
      return false;
    }
    if (c.challengeStep == 2) {
      return challengeWrong();
    }
    _snap();
    if (c.question.format == QuestionFormat.whoAmI && c.stage < 2) {
      c.stage++;
      _resetTimer();
      notifyListeners();
      return true;
    }
    if (challengeEnabled && !c.answerVisible && currentPoints() > 0 && c.challengeStep == 0) {
      c.challengeStep = 1;
      c.challengePoints = max(1, (currentPoints() / 2).ceil());
      c.timerRunning = false;
      notifyListeners();
      return true;
    }
    _finish(correct: false, points: 0, team: c.team);
    notifyListeners();
    return true;
  }

  bool startChallenge() {
    final QuizCurrent? c = _current;
    if (c == null || c.challengeStep != 1) {
      return false;
    }
    _snap();
    c.challengeStep = 2;
    _resetTimer();
    notifyListeners();
    return true;
  }

  bool skipChallenge() {
    final QuizCurrent? c = _current;
    if (c == null || c.challengeStep != 1) {
      return false;
    }
    _snap();
    _finish(correct: false, points: 0, team: c.team);
    notifyListeners();
    return true;
  }

  bool challengeRight() {
    final QuizCurrent? c = _current;
    if (c == null || c.challengeStep != 2) {
      return false;
    }
    _snap();
    final int other = 1 - c.team;
    final int points = c.challengePoints;
    _teams[other].score += points;
    _finish(correct: false, points: 0, team: c.team, stealTeam: other, stealPoints: points);
    notifyListeners();
    return true;
  }

  bool challengeWrong() {
    final QuizCurrent? c = _current;
    if (c == null || c.challengeStep != 2) {
      return false;
    }
    _snap();
    _finish(correct: false, points: 0, team: c.team);
    notifyListeners();
    return true;
  }

  void _finish({
    required bool correct,
    required int points,
    required int team,
    int? stealTeam,
    int stealPoints = 0,
  }) {
    final QuizCurrent? c = _current;
    if (c == null) {
      return;
    }
    final int spent = (questionSeconds - c.secondsLeft).clamp(0, questionSeconds);
    _log.add(
      QuizLogEntry(
        team: team,
        player: currentPlayer(team),
        category: categories[c.categoryIndex],
        tier: c.tier,
        correct: correct,
        points: points,
        seconds: spent,
        stealTeam: stealTeam,
        stealPoints: stealPoints,
      ),
    );
    _used[team][c.categoryIndex][c.tier.index] = true;
    final int other = 1 - team;
    _turn = remainingFor(other) > 0 ? other : team;
    _current = null;
    _changing = false;
    phase = remainingFor(0) + remainingFor(1) == 0 ? QuizPhase.result : QuizPhase.board;
    // A steal has no reaction of its own in this tree: RefereeReaction carries
    // idle, listening, locked, correct, wrong, celebrate, defeat and thinking,
    // and the character lane's timeout and steal clips are not here yet. A steal
    // therefore plays the wrong-answer reaction, which is what the verdict is
    // for the team that lost the question.
    _setHostReaction(correct ? RefereeReaction.correct : RefereeReaction.wrong);
  }

  void _setHostReaction(RefereeReaction? reaction) {
    _hostReaction = reaction;
    _hostSerial += 1;
  }

  // ---------------------------------------------------------------- result

  /// -1 for a tie, otherwise the winning team's index.
  int get winnerIndex {
    if (_teams[0].score == _teams[1].score) {
      return -1;
    }
    return _teams[0].score > _teams[1].score ? 0 : 1;
  }

  void tieWin(int teamIndex) {
    if (phase != QuizPhase.result || _teams[0].score != _teams[1].score) {
      return;
    }
    _snap();
    _teams[teamIndex].score++;
    _tiebreakWinner = teamIndex;
    notifyListeners();
  }

  // ---------------------------------------------------------------- undo

  void undo() {
    if (_history.isEmpty) {
      return;
    }
    final _Snapshot snapshot = _history.removeLast();
    phase = snapshot.phase;
    _turn = snapshot.turn;
    _teams = <QuizTeam>[for (final QuizTeam team in snapshot.teams) team.copy()];
    _used = <List<List<bool>>>[
      for (final List<List<bool>> team in snapshot.used)
        <List<bool>>[for (final List<bool> row in team) List<bool>.of(row)],
    ];
    _log
      ..clear()
      ..addAll(snapshot.log);
    _current = snapshot.current?.copy();
    _changing = snapshot.changing;
    _tiebreakWinner = snapshot.tiebreakWinner;
    notifyListeners();
  }

  void _snap() {
    _history.add(
      _Snapshot(
        phase: phase,
        turn: _turn,
        teams: <QuizTeam>[for (final QuizTeam team in _teams) team.copy()],
        used: <List<List<bool>>>[
          for (final List<List<bool>> team in _used)
            <List<bool>>[for (final List<bool> row in team) List<bool>.of(row)],
        ],
        log: List<QuizLogEntry>.of(_log),
        current: _current?.copy(),
        changing: _changing,
        tiebreakWinner: _tiebreakWinner,
      ),
    );
    if (_history.length > 40) {
      _history.removeAt(0);
    }
  }

  List<int> _shuffledOrder(int length) {
    final List<int> order = <int>[for (int i = 0; i < length; i++) i];
    for (int i = length - 1; i > 0; i--) {
      final int j = _random.nextInt(i + 1);
      final int swap = order[i];
      order[i] = order[j];
      order[j] = swap;
    }
    return order;
  }

  /// Everything a saved night needs, taken from the live game.
  QuizSnapshot snapshot() {
    return QuizSnapshot(
      bankVersion: bank.version,
      drawn: _deck.drawn.toList(),
      active: _saveQuestion(),
      teams: <QuizSnapshotTeam>[
        for (final QuizTeam team in _teams)
          QuizSnapshotTeam(
            name: team.name,
            players: List<String>.of(team.players),
            score: team.score,
            choicesLeft: team.choicesLeft,
            hintLeft: team.hintLeft,
            changeLeft: team.changeLeft,
          ),
      ],
      categories: List<String>.of(categories),
      rows: _rows,
      turn: _turn,
      used: <List<List<bool>>>[
        for (final List<List<bool>> team in _used)
          <List<bool>>[for (final List<bool> category in team) List<bool>.of(category)],
      ],
      log: List<QuizLogEntry>.of(_log),
      savedAt: DateTime.now(),
      challengeEnabled: challengeEnabled,
    );
  }

  Map<String, Object?>? _saveQuestion() {
    final QuizCurrent? c = current;
    if (c == null) return null;
    return <String, Object?>{
      'id': c.question.id,
      'category': categories[c.categoryIndex],
      'tier': c.tier.index,
      'seconds': c.secondsLeft,
      'running': c.timerRunning,
      'stage': c.stage,
      'order': List<int>.of(c.optionOrder),
      'hint': c.hinted,
      'half': c.halved,
      'visible': c.answerVisible,
      'challenge': c.challengeStep,
      'changing': changing,
    };
  }

  // An older or damaged question record falls back to the saved board.
  void _restoreQuestion(Map<String, Object?>? data) {
    if (data case {
      'id': final String id,
      'category': final String category,
      'tier': final int row,
      'seconds': final int seconds,
      'stage': final int stage,
      'order': final List<Object?> order,
      'challenge': final int challenge,
    }) {
      final int col = categories.indexOf(category);
      if (col < 0 ||
          row < 0 ||
          row >= rows ||
          _used[turn][col][row] ||
          seconds < 0 ||
          seconds > questionSeconds ||
          stage < 0 ||
          stage > 2 ||
          challenge < 0 ||
          challenge > 2 ||
          (!challengeEnabled && challenge != 0)) {
        return;
      }
      final Tier tier = Tier.values[row];
      final Question? q = bank
          .questions(category: category, tier: tier)
          .where((Question q) => q.id == id)
          .firstOrNull;
      if (q == null ||
          order.length != q.choices.length ||
          order.toSet().length != order.length ||
          order.any((Object? i) => i is! int || i < 0 || i >= order.length)) {
        return;
      }
      _current =
          QuizCurrent(
              team: turn,
              categoryIndex: col,
              tier: tier,
              question: q,
              optionOrder: order.cast<int>().toList(),
              secondsLeft: seconds,
            )
            ..stage = stage
            ..timeUp = seconds == 0
            ..timerRunning = seconds > 0 && challenge != 1 && data['running'] == true
            ..answerVisible = data['visible'] == true
            ..halved = data['half'] == true
            ..hinted = data['hint'] == true
            ..challengeStep = challenge;
      if (challenge != 0) _current!.challengePoints = max(1, (currentPoints() / 2).ceil());
      _changing = challenge == 0 && data['changing'] == true;
      phase = _changing ? QuizPhase.board : QuizPhase.question;
    }
  }

  /// Whether this night can still be played on this bank.
  ///
  /// The bank version is not the question. It moves with almost every release
  /// (v528 shipped 0.1.22, v529 shipped 0.2.0), so a night written by the
  /// previous build is the ordinary update, not a file from another game. What
  /// decides is whether anything of the night is still here: a category the bank
  /// no longer carries is dropped by name, and a question it no longer has
  /// leaves the board standing. Only a night with nothing left is refused, and
  /// the screen that offers it is expected to say so instead of showing nothing.
  static bool canRestore(QuestionBank bank, QuizSnapshot saved) {
    if (saved.teams.length > 2 ||
        saved.log.any(
          (QuizLogEntry entry) =>
              entry.team < 0 ||
              entry.team > 1 ||
              (entry.stealTeam != null && entry.stealTeam != 0 && entry.stealTeam != 1),
        )) {
      return false;
    }
    final Set<String> available = <String>{
      for (final BankCategory category in bank.categories) category.name,
    };
    return saved.categories.any(available.contains);
  }

  bool restore(QuizSnapshot saved) {
    if (!canRestore(bank, saved)) {
      return false;
    }
    final Set<String> available = <String>{
      for (final BankCategory category in bank.categories) category.name,
    };
    final List<String> kept = <String>[
      for (final String name in saved.categories)
        if (available.contains(name)) name,
    ];
    if (kept.isEmpty) {
      return false;
    }
    _selected
      ..clear()
      ..addAll(kept);
    _rows = saved.rows.clamp(1, maxRows);
    _teams = <QuizTeam>[
      for (final QuizSnapshotTeam team in saved.teams)
        QuizTeam(name: team.name, players: List<String>.of(team.players))
          ..score = team.score
          ..choicesLeft = team.choicesLeft
          ..hintLeft = team.hintLeft
          ..changeLeft = team.changeLeft,
    ];
    while (_teams.length < 2) {
      _teams.add(QuizTeam(name: 'الفريق الثاني', players: <String>['']));
    }
    _used = _emptyUsed();
    // The used grid is positional and the saved category list may be longer than
    // the kept one, so the saved column for each kept category is looked up by
    // name instead of assumed to be at the same index.
    final List<int> keptFrom = <int>[
      for (int i = 0; i < saved.categories.length; i++)
        if (available.contains(saved.categories[i])) i,
    ];
    for (int t = 0; t < _used.length && t < saved.used.length; t++) {
      for (int c = 0; c < _used[t].length && c < keptFrom.length; c++) {
        final int from = keptFrom[c];
        if (from >= saved.used[t].length) {
          continue;
        }
        for (int r = 0; r < maxRows && r < saved.used[t][from].length; r++) {
          _used[t][c][r] = saved.used[t][from][r];
        }
      }
    }
    _log
      ..clear()
      ..addAll(saved.log);
    // Undo does not cross a resume: the history that would let it is not saved,
    // and an undo button that silently does nothing is worse than one that is
    // not offered.
    _history.clear();
    _current = null;
    _changing = false;
    _turn = saved.turn % _teams.length;
    challengeEnabled = saved.challengeEnabled;
    phase = QuizPhase.board;
    _deck.restoreDrawn(saved.drawn);
    _restoreQuestion(saved.active);
    notifyListeners();
    return true;
  }

  List<List<List<bool>>> _emptyUsed() {
    return <List<List<bool>>>[
      for (int t = 0; t < 2; t++)
        <List<bool>>[for (int c = 0; c < categories.length; c++) List<bool>.filled(maxRows, false)],
    ];
  }
}

class _Snapshot {
  _Snapshot({
    required this.phase,
    required this.turn,
    required this.teams,
    required this.used,
    required this.log,
    required this.current,
    required this.changing,
    required this.tiebreakWinner,
  });

  final QuizPhase phase;
  final int turn;
  final List<QuizTeam> teams;
  final List<List<List<bool>>> used;
  final List<QuizLogEntry> log;
  final QuizCurrent? current;
  final bool changing;
  final int? tiebreakWinner;
}
