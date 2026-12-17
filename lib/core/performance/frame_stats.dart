import 'dart:io' show Platform;
import 'dart:typed_data';
import 'dart:ui' show FramePhase;

import 'package:family_quiz/core/app_info.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// What was on screen while a frame was produced.
///
/// The label is what makes the numbers mean anything: a 27 ms frame on the board
/// and a 27 ms frame in settings are different facts, and a single worst number
/// with no attribution cannot tell them apart. The tags are short and Latin
/// because they travel into a chat line.
enum FrameLabel {
  unknown('oth', 'غير معروف'),
  home('hme', 'الرئيسية'),
  quizSetup('set', 'التحضير'),
  quizBoard('brd', 'اللوحة'),
  quizQuestion('qst', 'السؤال'),
  quizResult('res', 'النتيجة'),
  millionaire('mil', 'المليونير'),
  settings('stg', 'الإعدادات'),
  character('chr', 'الشخصيات'),
  transition('mov', 'الانتقال');

  const FrameLabel(this.tag, this.arabic);

  /// Short and Latin: it travels into a chat line, where length is the enemy.
  final String tag;

  /// The dialog is read on his own phone in his own language.
  final String arabic;
}

/// One label's worst frame, and how many frames it contributed.
class FrameLabelStat {
  FrameLabelStat(this.label);

  final FrameLabel label;
  int count = 0;
  int worstUs = 0;
  int worstBuildUs = 0;
  int worstRasterUs = 0;

  double get worstMs => worstUs / 1000;
  bool get worstWasRasterized => worstRasterUs >= 0;
}

/// Frame timing the player can read off their own phone, attributed to the
/// screen that produced it.
///
/// The performance budget cannot be measured from a test harness: a widget test
/// pumps frames it schedules itself and never touches the GPU, so every
/// millisecond figure it produces is a figure about the harness. The phone in
/// the family's hand is the only instrument that answers the question, and the
/// person holding it is not going to run a profile build and read engine logs.
///
/// So the app measures itself, per frame, and remembers which screen each frame
/// belonged to. Three rules hold it together:
///
/// * Recording allocates nothing. The rings are typed arrays sized once; a
///   frame is a handful of writes. The timings callback already arrives with a
///   list the engine made, and nothing here formats a string.
/// * A frame is labelled by when it was *produced*, not by when its timing was
///   delivered. The engine reports timings a frame or more late, so a frame
///   built on the board can be delivered after the app has moved to settings.
///   The label timeline is captured at frame start and paired to the timing by
///   its vsync timestamp, which is what keeps that frame a board frame.
/// * A frame that was built and never rasterized is counted, not averaged. It
///   carries zeros in the raster phases, so its span would be negative and it
///   could never win a max; it is recorded as build-only and counted on its own
///   line instead.
class FrameStats {
  FrameStats._();

  static final FrameStats instance = FrameStats._();

  /// 512 frames is between eight and thirty seconds of a live screen, and it is
  /// a fixed cost whether the phone is fast or slow.
  static const int _slots = 512;
  static const int _labelSlots = 256;

  final Int64List _vsyncUs = Int64List(_slots);
  final Int32List _buildUs = Int32List(_slots);
  final Int32List _rasterUs = Int32List(_slots);
  final Uint8List _labelIds = Uint8List(_slots);
  final Uint8List _filled = Uint8List(_slots);
  int _head = 0;
  int _count = 0;
  int _unrasterized = 0;

  final Int64List _labelTs = Int64List(_labelSlots);
  final Uint8List _labelIdsAt = Uint8List(_labelSlots);
  int _labelHead = 0;
  int _labelCount = 0;

  FrameLabel _screen = FrameLabel.unknown;
  bool _moving = false;
  bool _listening = false;

  /// Starts collecting. Safe to call twice: the callbacks are registered once.
  void start() {
    if (_listening) {
      return;
    }
    _listening = true;
    final SchedulerBinding binding = SchedulerBinding.instance;
    binding.addTimingsCallback(_onTimings);
    binding.addPersistentFrameCallback(_onFrameStart);
  }

  /// The screen the app is on. Set by the navigator observer and by the quiz
  /// mode's own phase listener; never by every screen for itself.
  void setScreen(FrameLabel label) {
    _screen = label;
  }

  /// A route transition is in flight. Labelled [FrameLabel.transition] while it
  /// runs, because those frames belong to the move rather than to either end.
  void setMoving(bool moving) {
    _moving = moving;
  }

  FrameLabel get _current => _moving ? FrameLabel.transition : _screen;

  void _onFrameStart(Duration _) {
    debugFrameStart(SchedulerBinding.instance.currentFrameTimeStamp.inMicroseconds);
  }

  @visibleForTesting
  void debugFrameStart(int tsUs) {
    _labelTs[_labelHead] = tsUs;
    _labelIdsAt[_labelHead] = _current.index;
    _labelHead = (_labelHead + 1) % _labelSlots;
    if (_labelCount < _labelSlots) {
      _labelCount += 1;
    }
  }

  void _onTimings(List<FrameTiming> timings) {
    for (final FrameTiming timing in timings) {
      final int vsync = timing.timestampInMicroseconds(FramePhase.vsyncStart);
      final bool rasterized = timing.timestampInMicroseconds(FramePhase.rasterFinish) != 0;
      debugTiming(
        vsyncUs: vsync,
        buildUs: timing.buildDuration.inMicroseconds,
        rasterUs: rasterized ? timing.rasterDuration.inMicroseconds : -1,
      );
    }
  }

  @visibleForTesting
  void debugTiming({required int vsyncUs, required int buildUs, required int rasterUs}) {
    if (rasterUs < 0) {
      _unrasterized += 1;
    }
    final int i = _head;
    _vsyncUs[i] = vsyncUs;
    _buildUs[i] = buildUs;
    _rasterUs[i] = rasterUs;
    _labelIds[i] = _labelFor(vsyncUs).index;
    _filled[i] = 1;
    _head = (_head + 1) % _slots;
    if (_count < _slots) {
      _count += 1;
    }
  }

  /// The label that was current when this frame was produced.
  ///
  /// The timeline is written at frame start, one entry per frame, so the newest
  /// entry at or before the timing's vsync is the one that belongs to it. A
  /// timing older than anything still in the timeline takes the oldest label we
  /// hold, which is the closest fact available rather than a guess at "now".
  FrameLabel _labelFor(int vsyncUs) {
    if (_labelCount == 0) {
      return _current;
    }
    int best = -1;
    int bestTs = -1;
    for (int k = 0; k < _labelCount; k++) {
      final int idx = (_labelHead - 1 - k + _labelSlots * 2) % _labelSlots;
      final int ts = _labelTs[idx];
      if (ts <= vsyncUs && ts > bestTs) {
        bestTs = ts;
        best = idx;
      }
    }
    if (best < 0) {
      final int oldest = (_labelHead - _labelCount + _labelSlots * 2) % _labelSlots;
      return FrameLabel.values[_labelIdsAt[oldest]];
    }
    return FrameLabel.values[_labelIdsAt[best]];
  }

  /// Frames held, across every label.
  int get frames => _count;

  bool get hasData => _count > 0;

  /// Frames that were built and never rasterized, since the last reset.
  int get unrasterizedFrames => _unrasterized;

  /// How much time the ring currently covers, in seconds. A worst frame from
  /// four seconds ago and one from ten minutes ago are different facts, and
  /// without this the line cannot tell them apart.
  double get spanSeconds {
    if (_count < 2) {
      return 0;
    }
    int newest = 0;
    int oldest = 0;
    bool first = true;
    for (int k = 0; k < _count; k++) {
      final int i = (_head - 1 - k + _slots * 2) % _slots;
      if (_filled[i] == 0) {
        continue;
      }
      final int ts = _vsyncUs[i];
      if (first) {
        newest = ts;
        oldest = ts;
        first = false;
      } else {
        if (ts > newest) newest = ts;
        if (ts < oldest) oldest = ts;
      }
    }
    return (newest - oldest) / Duration.microsecondsPerSecond;
  }

  /// One entry per label that has frames, worst first. Allocates, so it is for
  /// the dialog and the copy line, never for a frame.
  List<FrameLabelStat> summary() {
    final Map<int, FrameLabelStat> byLabel = <int, FrameLabelStat>{};
    for (int k = 0; k < _count; k++) {
      final int i = (_head - 1 - k + _slots * 2) % _slots;
      if (_filled[i] == 0) {
        continue;
      }
      final FrameLabel label = FrameLabel.values[_labelIds[i]];
      final int raster = _rasterUs[i];
      final int total = raster < 0 ? _buildUs[i] : _buildUs[i] + raster;
      final FrameLabelStat stat = byLabel.putIfAbsent(label.index, () => FrameLabelStat(label));
      stat.count += 1;
      if (total > stat.worstUs) {
        stat.worstUs = total;
        stat.worstBuildUs = _buildUs[i];
        stat.worstRasterUs = raster;
      }
    }
    return byLabel.values.toList()..sort((FrameLabelStat a, FrameLabelStat b) => b.worstUs.compareTo(a.worstUs));
  }

  /// The window as one line a player can copy into a message.
  ///
  /// Kept in Latin digits and plain words: it is a diagnostic that leaves the
  /// app into a chat, not a sentence a family reads at the table.
  String line() {
    final String where = '${AppInfo.versionLabel}+${AppInfo.build} · ${platformLabel()}';
    final List<FrameLabelStat> stats = summary();
    if (stats.isEmpty) {
      return '$where · frames 0 · no data yet';
    }
    final StringBuffer out = StringBuffer(where);
    for (final FrameLabelStat stat in stats) {
      out.write(' · ${stat.label.tag} ${stat.worstMs.toStringAsFixed(1)}ms/${stat.count}');
    }
    if (_unrasterized > 0) {
      out.write(' · not-rasterized $_unrasterized');
    }
    return out.toString();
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

  /// Forgets everything, so a measurement taken after a change is not diluted
  /// by frames from before it.
  void reset() {
    _head = 0;
    _count = 0;
    _unrasterized = 0;
    _labelHead = 0;
    _labelCount = 0;
    _filled.fillRange(0, _slots, 0);
  }
}

/// Labels frames by the route the app is on, so no screen has to remember to
/// report itself.
///
/// An unnamed route keeps the label beneath it rather than resetting to
/// [FrameLabel.unknown]: the launch intro and the explain overlays are unnamed
/// and belong to the screen they were opened over, not to nowhere.
class FrameLabelObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _enter(route);
    _watch(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _enter(previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _enter(newRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _enter(previousRoute);
  }

  void _enter(Route<dynamic>? route) {
    final FrameLabel? label = _labelOf(route?.settings.name);
    if (label != null) {
      FrameStats.instance.setScreen(label);
    }
  }

  void _watch(Route<dynamic>? route) {
    final Animation<double>? animation =
        route is TransitionRoute<dynamic> ? route.animation : null;
    if (animation == null) {
      return;
    }
    void onStatus(AnimationStatus status) {
      FrameStats.instance.setMoving(
        status == AnimationStatus.forward || status == AnimationStatus.reverse,
      );
      if (status == AnimationStatus.completed || status == AnimationStatus.dismissed) {
        animation.removeStatusListener(onStatus);
      }
    }

    animation.addStatusListener(onStatus);
  }

  static FrameLabel? _labelOf(String? name) {
    if (name == null) {
      return null;
    }
    if (name == '/') {
      return FrameLabel.home;
    }
    if (name == '/settings') {
      return FrameLabel.settings;
    }
    if (name.startsWith('/character/')) {
      return FrameLabel.character;
    }
    if (name.startsWith('/mode/')) {
      final String mode = name.substring('/mode/'.length);
      return mode == 'millionaire' ? FrameLabel.millionaire : FrameLabel.quizSetup;
    }
    return FrameLabel.unknown;
  }
}
