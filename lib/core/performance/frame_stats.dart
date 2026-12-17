import 'dart:collection';
import 'dart:io' show Platform;

import 'dart:ui' show FramePhase;

import 'package:family_quiz/core/app_info.dart';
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
    final String where = '${AppInfo.versionLabel}+${AppInfo.build} · ${platformLabel()}';
    if (_recent.isEmpty) {
      return '$where · frames 0 · no data yet';
    }
    return '$where · frames ${_recent.length} · build ${averageBuildMs.toStringAsFixed(1)} ms · '
        'raster ${averageRasterMs.toStringAsFixed(1)} ms · '
        'worst ${worstMs.toStringAsFixed(1)} ms';
  }

  /// The phone, as much of it as the app knows without a dependency.
  ///
  /// A number that arrives three days later without the build it was taken on,
  /// or the system it was taken under, is not a fact anyone can act on. The model
  /// would need a plugin, and a dependency for a label is not a trade worth
  /// making: two different OS lines from the family already tell us whether they
  /// play on more than one phone.
  static String platformLabel() {
    final String system = Platform.operatingSystem.toLowerCase();
    final String version = Platform.operatingSystemVersion.trim();
    final String first = version.isEmpty ? '' : version.split(' ').first;
    // On a desktop the version string is the system name again ("linux Linux"),
    // and repeating it reads like a bug in the meter rather than a label.
    final String tail = first.isEmpty || first.toLowerCase() == system ? '' : ' $first';
    return '$system$tail';
  }

  /// Forgets the window, so a measurement taken after a change is not diluted
  /// by frames from before it.
  void reset() => _recent.clear();
}
