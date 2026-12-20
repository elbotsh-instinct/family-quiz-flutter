import 'dart:async';

import 'package:family_quiz/core/content/content_checker.dart';
import 'package:family_quiz/core/content/content_manifest.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Checks for a newer content pack and installs it.
///
/// Runs at launch on its own, quietly: nothing is ever announced over the game.
/// A failure is still recorded in [view], because the settings sheet shows the
/// bank's own line and a check that failed silently there is a person looking at
/// an old bank with no way to know why. The row lives in settings and nowhere
/// else, so recording the failure puts nothing in front of a player.
///
/// [view] is an [UpdateView] - the same object the app updater speaks. A content
/// pack and an app build travel the same row, through the same visibility rule
/// and the same failure line, because they are the same question ("is there
/// something newer than what I have?") asked about two different things. Only
/// the noun changes.
class ContentUpdater extends ChangeNotifier {
  ContentUpdater({required this.checker, required this.store, this.activeRound});

  final ContentChecker checker;
  final ContentPackStore store;

  /// Whether a round is open right now. A pack is never activated under a game
  /// that is being played: the questions on the board would change between two
  /// taps. Today the only caller is the home screen's launch, which cannot be
  /// mid-round, so this returns false there - the hook is here so that the next
  /// caller cannot get it wrong.
  final bool Function()? activeRound;

  UpdateView? _view;
  bool _disposed = false;

  /// One check at a time. The launch runs one and a person pressing "check" can
  /// start another; two packs unpacking into the same folder is the one thing
  /// this class must not allow.
  bool _running = false;

  /// Which request the newest answer belongs to, so a slow check cannot land on
  /// top of a newer one or on a screen that is already gone.
  int _generation = 0;

  bool get running => _running;

  /// What the content line says, or null when it says nothing. Quiet is the
  /// absence of a view, not a view that renders empty: nothing to show and
  /// nothing on screen are the same fact.
  UpdateView? get view => _view;

  void _show(UpdateView? view) {
    if (_disposed) {
      return;
    }
    _view = view;
    notifyListeners();
  }

  /// Check and, if the published pack is newer, install it.
  Future<void> run() async {
    if (_running || _disposed) {
      return;
    }
    _running = true;
    final int generation = ++_generation;
    try {
      final ContentCheck check = await checker.check();
      if (generation != _generation || _disposed) {
        return;
      }
      switch (check) {
        case ContentCheckFailed(:final String reason):
          // Recorded, not announced: the row that reads it is in settings.
          _show(UpdateFailed(
            'ما قدرناش نفحص الأسئلة الجديدة · بنلعب بالبنك اللي معانا',
            kind: UpdateFailureKind.network,
            detail: reason,
          ));
        case ContentUpToDate():
          // The one thing that clears a recorded failure.
          _show(null);
        case ContentAvailable(:final ContentManifest manifest):
          if (activeRound?.call() ?? false) {
            // Nothing is downloaded and nothing is activated: the pack waits
            // for the next launch, when no round is open.
            _show(null);
            return;
          }
          await _install(manifest);
      }
    } finally {
      if (generation == _generation) {
        _running = false;
      }
    }
  }

  Future<void> _install(ContentManifest manifest) async {
    final int generation = _generation;
    _show(UpdateDownloading(
      received: 0,
      total: manifest.archive.bytes,
      label: 'بننزّل الأسئلة الجديدة',
    ));
    try {
      await store.install(
        manifest,
        onProgress: (int received, int? total) {
          if (generation != _generation || _disposed) {
            return;
          }
          _show(UpdateDownloading(
            received: received,
            total: total ?? manifest.archive.bytes,
            label: 'بننزّل الأسئلة الجديدة',
          ));
        },
      );
      if (generation != _generation || _disposed) {
        return;
      }
      _show(UpdateInstalled(
        null,
        sentence: 'نزلت أسئلة جديدة (${manifest.version}) · هتظهر لما تفتح اللعبة تاني',
      ));
    } on Object catch (error) {
      _show(UpdateFailed(
        'ما قدرناش ننزّل الأسئلة الجديدة · بنلعب بالبنك اللي معانا',
        kind: UpdateFailureKind.network,
        detail: '$error',
      ));
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation += 1;
    super.dispose();
  }
}
