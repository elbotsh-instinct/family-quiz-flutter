import 'dart:async';

/// The three things a person may do to a download that is running.
///
/// Cancelling is not the same as pausing and it is not the same as closing the
/// app: the bytes already on the phone stay on the phone either way, and the
/// socket is closed on the spot. Before this existed the only way to stop a
/// download was to leave the screen, which cancelled the subscription and left
/// the transfer pulling bytes until its ten-minute deadline.
class DownloadControl {
  bool _paused = false;
  bool _cancelled = false;
  final List<Completer<void>> _wakeups = <Completer<void>>[];
  final Completer<void> _cancelSignal = Completer<void>();

  /// Completes the moment the transfer is cancelled, and never otherwise. A
  /// download waiting on a socket that has gone quiet uses this to stop now
  /// instead of at the next chunk that may never arrive.
  Future<void> get cancelled => _cancelSignal.future;

  bool get isPaused => _paused;
  bool get isCancelled => _cancelled;

  void pause() {
    if (_cancelled) {
      return;
    }
    _paused = true;
  }

  void resume() {
    if (!_paused) {
      return;
    }
    _paused = false;
    _wakeAll();
  }

  void cancel() {
    if (_cancelled) {
      return;
    }
    _cancelled = true;
    _paused = false;
    if (!_cancelSignal.isCompleted) {
      _cancelSignal.complete();
    }
    _wakeAll();
  }

  /// Blocks while the download is paused, and returns at once when it is not.
  /// Cancelling wakes it too: a paused download that is cancelled must not stay
  /// suspended forever.
  Future<void> waitIfPaused() async {
    while (_paused && !_cancelled) {
      final Completer<void> wakeup = Completer<void>();
      _wakeups.add(wakeup);
      await wakeup.future;
    }
  }

  void _wakeAll() {
    for (final Completer<void> wakeup in _wakeups) {
      if (!wakeup.isCompleted) {
        wakeup.complete();
      }
    }
    _wakeups.clear();
  }
}
