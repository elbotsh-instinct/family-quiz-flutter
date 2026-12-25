/// Who has won what across an evening of games.
///
/// `results` is the ledger: one entry per played round, in order. The round
/// number is derived from it, so a round cannot be played twice and cannot be
/// skipped - committing is the only way the evening moves forward, whichever
/// path committed it: the game's own declaration, or the family answering
/// «مين كسب؟» when the game could not say.
class EveningLedger {
  EveningLedger({required this.names, required this.queue});

  final List<String> names;
  final List<String> queue;

  /// One entry per played round: the seat that won it, or null for a draw.
  final List<int?> results = <int?>[];

  int get index => results.length;

  bool get finished => index >= queue.length;

  /// Wins per seat, for the evening's result.
  List<int> get wins => <int>[
    for (int i = 0; i < names.length; i++) results.where((int? seat) => seat == i).length,
  ];

  /// Commits the round to [seat], or to nobody when [seat] is null - a game
  /// that ended level. False when the evening is over or the seat is not one of
  /// the two, which is what keeps a stray second declaration from counting a
  /// round twice.
  bool commit(int? seat) {
    if (finished || (seat != null && (seat < 0 || seat >= names.length))) {
      return false;
    }
    results.add(seat);
    return true;
  }
}
