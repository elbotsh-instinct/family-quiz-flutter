import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

/// Measures foreground time. A suspension preserves the partial interval.
/// Each timer unregisters on cancellation or completion, even inside a callback.
final class GameTimer with WidgetsBindingObserver {
  GameTimer(Duration delay, VoidCallback callback) : this._(delay, (_) => callback(), false);

  GameTimer.periodic(Duration period, void Function(GameTimer) callback)
    : this._(period, callback, true);

  GameTimer._(this._period, this._callback, this._repeat) : _remaining = _period {
    final WidgetsBinding binding = WidgetsBinding.instance;
    binding.addObserver(this);
    if (binding.lifecycleState == null || binding.lifecycleState == AppLifecycleState.resumed) {
      _arm();
    }
  }

  final Duration _period;
  final void Function(GameTimer) _callback;
  final bool _repeat;
  final Stopwatch _elapsed = clock.stopwatch();
  Duration _remaining;
  Timer? _pending;
  bool _active = true;

  bool get isActive => _active;

  void _arm() {
    _elapsed
      ..reset()
      ..start();
    _pending = Timer(_remaining, _fire);
  }

  void _fire() {
    _pending = null;
    if (_repeat) {
      _remaining = _period;
      _arm();
    } else {
      cancel();
    }
    _callback(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_active) return;
    if (state == AppLifecycleState.resumed) {
      if (_pending == null) _arm();
    } else if (_pending != null) {
      _elapsed.stop();
      _pending!.cancel();
      _pending = null;
      _remaining -= _elapsed.elapsed;
      if (_remaining.isNegative) _remaining = Duration.zero;
    }
  }

  void cancel() {
    if (!_active) return;
    _active = false;
    _pending?.cancel();
    _pending = null;
    _elapsed.stop();
    WidgetsBinding.instance.removeObserver(this);
  }
}
