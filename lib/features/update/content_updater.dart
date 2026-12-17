import 'dart:async';

import 'package:family_quiz/core/content/content_checker.dart';
import 'package:family_quiz/core/content/content_manifest.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:material_ui/material_ui.dart';

/// What the content row is showing.
@immutable
sealed class ContentView {
  const ContentView();

  String get message;

  /// Only a visible state puts anything on screen. The row is in settings, not
  /// over the game, so a failure may be visible: what must never happen is a
  /// pack that failed to arrive and a screen that says nothing about it.
  bool get visible;
}

class ContentQuiet extends ContentView {
  const ContentQuiet();

  @override
  String get message => '';

  @override
  bool get visible => false;
}

class ContentDownloading extends ContentView {
  const ContentDownloading({required this.received, required this.total});

  final int received;
  final int? total;

  double? get fraction => total == null || total == 0 ? null : received / total!;

  @override
  String get message => total == null
      ? 'بننزّل الأسئلة الجديدة · ${_mb(received)} ميجا'
      : 'بننزّل الأسئلة الجديدة · ${_mb(received)} من ${_mb(total!)} ميجا';

  @override
  bool get visible => true;
}

/// The pack is installed. It is not the bank this session is playing: the bank
/// is loaded once at boot, so the new questions arrive on the next launch and
/// the row says exactly that instead of pretending the game changed.
class ContentInstalled extends ContentView {
  const ContentInstalled(this.version);

  final String version;

  @override
  String get message => 'نزلت أسئلة جديدة ($version) · هتظهر لما تفتح اللعبة تاني';

  @override
  bool get visible => true;
}

class ContentFailed extends ContentView {
  const ContentFailed(this.reason);

  final String reason;

  @override
  String get message => 'ما قدرناش نفحص الأسئلة الجديدة · بنلعب بالبنك اللي معانا';

  @override
  bool get visible => true;
}

String _mb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

/// Checks for a newer content pack and installs it.
///
/// Runs at launch on its own, quietly: nothing is ever announced over the game.
/// A failure is still recorded in [view], because the settings sheet shows the
/// bank's own line and a check that failed silently there is a person looking at
/// an old bank with no way to know why. The row lives in settings and nowhere
/// else, so recording the failure puts nothing in front of a player.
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

  ContentView _view = const ContentQuiet();
  bool _disposed = false;

  /// One check at a time. The launch runs one and a person pressing "check" can
  /// start another; two packs unpacking into the same folder is the one thing
  /// this class must not allow.
  bool _running = false;

  /// Which request the newest answer belongs to, so a slow check cannot land on
  /// top of a newer one or on a screen that is already gone.
  int _generation = 0;

  bool get running => _running;

  ContentView get view => _view;

  void _show(ContentView view) {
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
          _show(ContentFailed(reason));
        case ContentUpToDate():
          // The one thing that clears a recorded failure.
          _show(const ContentQuiet());
        case ContentAvailable(:final ContentManifest manifest):
          if (activeRound?.call() ?? false) {
            // Nothing is downloaded and nothing is activated: the pack waits
            // for the next launch, when no round is open.
            _show(const ContentQuiet());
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
    _show(ContentDownloading(received: 0, total: manifest.archive.bytes));
    try {
      await store.install(
        manifest,
        onProgress: (int received, int? total) {
          if (generation != _generation || _disposed) {
            return;
          }
          _show(ContentDownloading(received: received, total: total ?? manifest.archive.bytes));
        },
      );
      if (generation != _generation || _disposed) {
        return;
      }
      _show(ContentInstalled(manifest.version));
    } on Object catch (error) {
      _show(ContentFailed('$error'));
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation += 1;
    super.dispose();
  }
}
