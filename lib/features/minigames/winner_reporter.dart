import 'package:material_ui/material_ui.dart';

/// A game screen telling the evening who won.
///
/// The games already compute their own winner - a finished road race, the top
/// score in true/false, the auction's slip - and until now the hub asked the
/// family «مين كسب؟» anyway, so the same question was answered twice and the
/// second answer was by hand. A screen that knows reports here instead, once.
///
/// Reported from `build` on purpose. Every screen rebuilds when its game
/// notifies, so a phase that lands on `finished` is seen here whether or not the
/// listener that made the transition thought to say anything. The callback on
/// the host only records the declaration; it never calls setState, so reporting
/// during build is safe.
///
/// A finished game reports even when nobody won: null is a draw, and the round
/// is committed as one. Not reporting at all is reserved for a game that never
/// reached its end card, which is the only case where nothing on the screen says
/// who was ahead and the family is asked.
mixin WinnerReporter<T extends StatefulWidget> on State<T> {
  bool _winnerReported = false;

  /// What the host passed in. Null means nobody is listening, as in a golden.
  ValueChanged<int?>? get winnerCallback;

  /// Reports a finished game: [seat] won, or nobody did when it is null. Called
  /// from build with the game's own end state, and reports once per screen.
  void reportOutcome({required bool finished, required int? seat}) {
    if (_winnerReported || !finished) {
      return;
    }
    _winnerReported = true;
    winnerCallback?.call(seat);
  }
}
