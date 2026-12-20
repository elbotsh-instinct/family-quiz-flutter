import 'dart:async';

import 'package:family_quiz/core/content/content_checker.dart';
import 'package:family_quiz/core/content/content_manifest.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:family_quiz/core/content/incremental_store.dart';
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
  ContentUpdater({
    required this.checker,
    required this.store,
    this.incremental,
    this.activeRound,
  });

  final ContentChecker checker;

  /// The whole-pack path: one zip, unpacked, activated on the next launch.
  final ContentPackStore store;

  /// The split path: one file per category, each with its own hash, so a
  /// publish of three categories costs three categories. Tried first, because
  /// it is the path the publisher is moving to; [store] answers while the
  /// publisher has not written the split index yet.
  final IncrementalContentStore? incremental;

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

  /// Check and, if the published bank is newer, take it.
  Future<void> run() async {
    if (_running || _disposed) {
      return;
    }
    _running = true;
    final int generation = ++_generation;
    try {
      final IncrementalContentStore? split = incremental;
      if (split != null && await _splitPass(split, generation)) {
        return;
      }
      await _packPass(generation);
    } finally {
      if (generation == _generation) {
        _running = false;
      }
    }
  }

  /// The split index, when the publisher has written one.
  ///
  /// Returns false only when the index is not there at all (a 404): that is the
  /// publisher saying this path is not open yet, not a failure, and the
  /// whole-pack path answers instead. Every other outcome is reported here and
  /// ends the run, because a second attempt down the zip path would spend ten
  /// megabytes to learn what this one already knows.
  Future<bool> _splitPass(IncrementalContentStore store, int generation) async {
    final IncrementalRun run;
    try {
      run = await store.update();
    } on ContentPackException catch (error) {
      if (error.status == 404) {
        return false;
      }
      _recordFailure(error);
      return true;
    } on Object catch (error) {
      _recordFailure(error);
      return true;
    }
    if (generation != _generation || _disposed) {
      return true;
    }
    if (!run.changed) {
      if (run.failures.isEmpty) {
        // Nothing newer, and nothing left broken from last time.
        _show(null);
      } else {
        _show(UpdateFailed(
          'ما قدرناش ننزّل الأسئلة الجديدة · بنلعب بالبنك اللي معانا',
          kind: UpdateFailureKind.network,
          detail: _detailOf(run),
        ));
      }
      return true;
    }
    final AssembledBank? bank = await store.assembled();
    if (generation != _generation || _disposed) {
      return true;
    }
    if (bank == null) {
      _show(UpdateFailed(
        'الأسئلة نزلت بس مش قادرين نقراها · هنحاول تاني',
        kind: UpdateFailureKind.manifest,
        detail: 'assembled() held nothing after a run that fetched '
            '${run.fetchedCategories.length} categories',
      ));
      return true;
    }
    // A partial publish is a partial update, not a broken one: say what landed
    // and that the rest is still coming, in the same breath.
    final String remainder = run.failures.isEmpty
        ? ''
        : ' · فاضل جزء هينزل في الفحص اللي بعده';
    // No promise about the next launch here. The split files are on the phone,
    // and that is what this line reports; turning them into the bank the game
    // plays is activation, which is not built yet. A sentence that said "it
    // will show next time you open the game" would be the app claiming a state
    // it cannot prove.
    _show(UpdateInstalled(null, sentence: 'نزلت أسئلة جديدة (${bank.version})$remainder'));
    return true;
  }

  String _detailOf(IncrementalRun run) => <String>[
    for (final MapEntry<String, String> entry in run.failures.entries) '${entry.key}: ${entry.value}',
    for (final MapEntry<String, String> entry in run.failedImages.entries) 'img ${entry.key}: ${entry.value}',
  ].join(' · ');

  void _recordFailure(Object error) {
    _show(UpdateFailed(
      'ما قدرناش ننزّل الأسئلة الجديدة · بنلعب بالبنك اللي معانا',
      kind: UpdateFailureKind.network,
      detail: '$error',
    ));
  }

  Future<void> _packPass(int generation) async {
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
