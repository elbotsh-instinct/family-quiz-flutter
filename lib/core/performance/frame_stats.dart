import 'dart:collection';

import 'dart:ui' show FramePhase;

import 'package:flutter/scheduler.dart';

/// Frame timing the player can read off their own phone.
///
/// The performance budget cannot be measured from a test harness: a widget test
/// pumps frames it schedules itself and never touches the GPU, so every
/// millisecond figure it produces is a figure about the harness. The phone in
/// the family's hand is the only instrument that answers the question, and the
/// person holding it is not going to run a profile build and read engine logs.
///
/// So the app measures itself: every frame the engine reports lands here, and
/// the settings sheet shows the last few seconds of them. Long-press the build
/// number, read three numbers, copy one line.
class FrameStats {
  FrameStats._();

  static final FrameStats instance = FrameStats._();

  /// The window the numbers describe. Three seconds is about four breaths of
  /// the host: long enough to include a tile landing, short enough that the
  /// numbers move while you watch them.
  static const Duration window = Duration(seconds: 3);

  final Queue<FrameTiming> _recent = Queue<FrameTiming>();
  bool _listening = false;

  /// Starts collecting. Safe to call twice: the callback is registered once.
  void start() {
    if (_listening) {
      return;
    }
    _listening = true;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  void _onTimings(List<FrameTiming> timings) {
    _recent.addAll(timings);
    if (_recent.isEmpty) {
      return;
    }
    final int newest = _recent.last.timestampInMicroseconds(FramePhase.vsyncStart);
    final int oldest = newest - window.inMicroseconds;
    while (_recent.isNotEmpty &&
        _recent.first.timestampInMicroseconds(FramePhase.vsyncStart) < oldest) {
      _recent.removeFirst();
    }
  }

  int get frames => _recent.length;

  bool get hasData => _recent.isNotEmpty;

  /// The slowest frame in the window, build plus raster, in milliseconds. This
  /// is the number a dropped frame shows up in: one 40 ms frame in a hundred
  /// good ones is a stutter the player sees, and an average hides it.
  double get worstMs {
    if (_recent.isEmpty) {
      return 0;
    }
    int worst = 0;
    for (final FrameTiming timing in _recent) {
      final int total = timing.totalSpan.inMicroseconds;
      if (total > worst) {
        worst = total;
      }
    }
    return worst / 1000;
  }

  double get averageBuildMs => _average((FrameTiming t) => t.buildDuration.inMicroseconds);

  double get averageRasterMs => _average((FrameTiming t) => t.rasterDuration.inMicroseconds);

  double _average(int Function(FrameTiming) pick) {
    if (_recent.isEmpty) {
      return 0;
    }
    int total = 0;
    for (final FrameTiming timing in _recent) {
      total += pick(timing);
    }
    return total / _recent.length / 1000;
  }

  /// The window as one line a player can copy into a message.
  ///
  /// Kept in Latin digits and plain words: it is a diagnostic that leaves the
  /// app into a chat, not a sentence a family reads at the table.
  String line() {
    if (_recent.isEmpty) {
      return 'frames 0 · no data yet';
    }
    return 'frames ${_recent.length} · build ${averageBuildMs.toStringAsFixed(1)} ms · '
        'raster ${averageRasterMs.toStringAsFixed(1)} ms · '
        'worst ${worstMs.toStringAsFixed(1)} ms';
  }

  /// Forgets the window, so a measurement taken after a change is not diluted
  /// by frames from before it.
  void reset() => _recent.clear();
}
