import 'dart:convert';
import 'dart:io';

import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// One team as it was when the night was put down.
@immutable
class QuizSnapshotTeam {
  const QuizSnapshotTeam({
    required this.name,
    required this.players,
    required this.score,
    required this.choicesLeft,
    required this.hintLeft,
    required this.changeLeft,
  });

  final String name;
  final List<String> players;
  final int score;
  final int choicesLeft;
  final int hintLeft;
  final int changeLeft;

  Map<String, Object?> toJson() => <String, Object?>{
    'name': name,
    'players': players,
    'score': score,
    'choicesLeft': choicesLeft,
    'hintLeft': hintLeft,
    'changeLeft': changeLeft,
  };

  static QuizSnapshotTeam? decode(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final Object? name = raw['name'];
    final Object? players = raw['players'];
    if (name is! String || players is! List) {
      return null;
    }
    return QuizSnapshotTeam(
      name: name,
      players: <String>[for (final Object? p in players) if (p is String) p],
      score: raw['score'] is int ? raw['score']! as int : 0,
      choicesLeft: raw['choicesLeft'] is int ? raw['choicesLeft']! as int : 0,
      hintLeft: raw['hintLeft'] is int ? raw['hintLeft']! as int : 0,
      changeLeft: raw['changeLeft'] is int ? raw['changeLeft']! as int : 0,
    );
  }
}

/// One night, frozen.
///
/// It exists for exactly one reason: a family that stops halfway through should
/// not lose the board. What is saved is what the screen can redraw - who is
/// playing, on what, with what score, which cells are gone - and nothing about
/// the question that was open at the time: a half-answered question is not worth
/// restoring, so a resumed night starts on the board with the next pick.
///
/// The bank version is part of the snapshot because a saved night and a new bank
/// are not the same game: the categories or the questions may have moved under
/// it, and a board with cells pointing at questions that no longer exist is
/// worse than no resume at all.
@immutable
class QuizSnapshot {
  const QuizSnapshot({
    required this.bankVersion,
    required this.teams,
    required this.categories,
    required this.rows,
    required this.turn,
    required this.used,
    required this.log,
    required this.savedAt,
    this.challengeEnabled = true,
  });

  final String bankVersion;
  final List<QuizSnapshotTeam> teams;
  final List<String> categories;
  final int rows;
  final int turn;

  /// One flag per team, category and tier: `used[team][category][tier]`.
  final List<List<List<bool>>> used;

  final List<QuizLogEntry> log;
  final DateTime savedAt;

  /// Whether a wrong answer offers the question to the other team. It is set on
  /// setup and it changes how the night plays, so a resumed night carries it.
  /// Defaults to true because every file written before this field existed was
  /// written by a build where the challenge was on.
  final bool challengeEnabled;

  /// Cells on the board, counted the way the screen counts them.
  int get totalCells => categories.length * rows;

  /// Cells somebody has played. A cell both teams answered counts once, because
  /// it is one square on one board.
  int get playedCells {
    int played = 0;
    for (int c = 0; c < categories.length; c++) {
      for (int r = 0; r < rows; r++) {
        for (final List<List<bool>> team in used) {
          if (c < team.length && r < team[c].length && team[c][r]) {
            played++;
            break;
          }
        }
      }
    }
    return played;
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'v': 1,
    'bank': bankVersion,
    'challengeEnabled': challengeEnabled,
    'savedAt': savedAt.toIso8601String(),
    'rows': rows,
    'turn': turn,
    'categories': categories,
    'teams': <Map<String, Object?>>[for (final QuizSnapshotTeam t in teams) t.toJson()],
    'used': <List<List<bool>>>[for (final List<List<bool>> t in used) t],
    'log': <Map<String, Object?>>[
      for (final QuizLogEntry e in log)
        <String, Object?>{
          'team': e.team,
          'player': e.player,
          'category': e.category,
          'tier': e.tier.wireKey,
          'correct': e.correct,
          'points': e.points,
          'seconds': e.seconds,
          'stealTeam': e.stealTeam,
          'stealPoints': e.stealPoints,
        },
    ],
  };

  /// Null for anything that is not a snapshot this build can read. A file that
  /// half-decodes is a file from a different version, and the honest answer to
  /// that is "no saved night" rather than a board with holes in it.
  static QuizSnapshot? decode(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final Object? bank = raw['bank'];
    final Object? categories = raw['categories'];
    final Object? teams = raw['teams'];
    final Object? used = raw['used'];
    if (bank is! String || categories is! List || teams is! List || used is! List) {
      return null;
    }
    final List<String> names = <String>[
      for (final Object? c in categories)
        if (c is String) c,
    ];
    final List<QuizSnapshotTeam> decodedTeams = <QuizSnapshotTeam>[
      for (final Object? t in teams)
        if (QuizSnapshotTeam.decode(t) case final QuizSnapshotTeam team) team,
    ];
    if (names.isEmpty || decodedTeams.isEmpty) {
      return null;
    }
    final List<List<List<bool>>> flags = <List<List<bool>>>[
      for (final Object? team in used)
        if (team is List)
          <List<bool>>[
            for (final Object? category in team)
              if (category is List)
                <bool>[for (final Object? cell in category) cell == true],
          ],
    ];
    final List<QuizLogEntry> entries = <QuizLogEntry>[
      for (final Object? e in (raw['log'] is List ? raw['log']! as List : const <Object?>[]))
        if (e is Map && e['tier'] is String && Tier.values.any((Tier t) => t.wireKey == e['tier']))
          QuizLogEntry(
            team: e['team'] is int ? e['team']! as int : 0,
            player: e['player'] is String ? e['player']! as String : '',
            category: e['category'] is String ? e['category']! as String : '',
            tier: Tier.values.firstWhere((Tier t) => t.wireKey == e['tier']),
            correct: e['correct'] == true,
            points: e['points'] is int ? e['points']! as int : 0,
            seconds: e['seconds'] is int ? e['seconds']! as int : 0,
            stealTeam: e['stealTeam'] is int ? e['stealTeam']! as int : null,
            stealPoints: e['stealPoints'] is int ? e['stealPoints']! as int : 0,
          ),
    ];
    return QuizSnapshot(
      bankVersion: bank,
      teams: decodedTeams,
      categories: names,
      rows: raw['rows'] is int ? raw['rows']! as int : QuizGame.maxRows,
      turn: raw['turn'] is int ? raw['turn']! as int : 0,
      used: flags,
      log: entries,
      savedAt: DateTime.tryParse('${raw['savedAt']}') ?? DateTime.now(),
      // Only an explicit false turns it off: a file written before the field
      // existed was written by a build where the challenge was on.
      challengeEnabled: raw['challengeEnabled'] != false,
    );
  }
}

/// Where the night is kept: one JSON file in the app's support directory.
///
/// Every method swallows its own failure. A resume file is a convenience; a
/// game that cannot be written must still be playable, and an unreadable file
/// must read as "nothing saved" rather than as a broken home screen.
class QuizResumeStore {
  QuizResumeStore({Future<Directory> Function()? directory})
    : _directory = directory ?? getApplicationSupportDirectory;

  static const String fileName = 'resume.json';

  final Future<Directory> Function() _directory;

  Future<File> _file() async => File('${(await _directory()).path}/$fileName');

  Future<QuizSnapshot?> read() async {
    try {
      final File file = await _file();
      if (!file.existsSync()) {
        return null;
      }
      return QuizSnapshot.decode(jsonDecode(await file.readAsString()));
    } on Object {
      return null;
    }
  }

  Future<void> write(QuizSnapshot snapshot) async {
    try {
      final File file = await _file();
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(snapshot.toJson()));
    } on Object {
      // No directory, no permission, a full disk: the night goes on unremembered.
    }
  }

  Future<void> clear() async {
    try {
      final File file = await _file();
      if (file.existsSync()) {
        await file.delete();
      }
    } on Object {
      // Same rule: never let the file decide whether the game continues.
    }
  }
}

/// For tests and for a screen that is only being looked at.
class MemoryQuizResumeStore extends QuizResumeStore {
  MemoryQuizResumeStore() : super(directory: () async => Directory.systemTemp);

  QuizSnapshot? saved;

  @override
  Future<QuizSnapshot?> read() async => saved;

  @override
  Future<void> write(QuizSnapshot snapshot) async => saved = snapshot;

  @override
  Future<void> clear() async => saved = null;
}
