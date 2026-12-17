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

  /// Only a visible state puts anything on the home screen: a check nobody
  /// asked for must not announce itself when it fails.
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
  String get message => 'المحتوى الجديد مش نزل: $reason';

  @override
  bool get visible => true;
}

String _mb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

/// Checks for a newer content pack and installs it.
///
/// Runs at launch on its own, quietly: a failure is recorded in [view] only for
/// a caller that wants to show it, and never announced on the home screen.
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
  ///
  /// [announce] is false for the launch-time check: a pack that fails to arrive
  /// there leaves the screen exactly as it was.
  Future<void> run({bool announce = false}) async {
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
          if (announce) {
            _show(ContentFailed(reason));
          }
        case ContentUpToDate():
          if (announce) {
            _show(const ContentQuiet());
          }
        case ContentAvailable(:final ContentManifest manifest):
          if (activeRound?.call() ?? false) {
            // Nothing is downloaded and nothing is activated: the pack waits
            // for the next launch, when no round is open.
            if (announce) {
              _show(const ContentQuiet());
            }
            return;
          }
          await _install(manifest, announce: announce);
      }
    } finally {
      if (generation == _generation) {
        _running = false;
      }
    }
  }

  Future<void> _install(ContentManifest manifest, {required bool announce}) async {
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
      if (announce) {
        _show(ContentFailed('$error'));
      } else {
        _show(const ContentQuiet());
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation += 1;
    super.dispose();
  }
}
