/// When the app looks for an update, as one rule instead of four call sites.
///
/// The defect this replaces: the app checked once, at launch, and never again
/// while it stayed open. A phone left on the home screen for hours never looked,
/// so a publish could sit for a day while the screen looked fine. There was no
/// timer and no re-check on resume, only a launch that happened to be the same
/// moment as the process starting.
///
/// Two things this deliberately is not:
/// - not a stream of checks. Every look is a network request the person did not
///   ask for, so the answer to "may I look now" is a time gap, not a tick.
/// - not stateful. It takes the clock as an argument, so a test proves the
///   schedule by arithmetic rather than by waiting.
library;

/// Why a check is being considered. The reason decides which gap applies.
enum CheckReason {
  /// The process started. The persisted last check may be minutes old.
  launch,

  /// The app came back to the foreground.
  resumed,

  /// The app has been open and the periodic timer fired.
  whileOpen,

  /// The person pressed the button. Always allowed: refusing a check somebody
  /// asked for is the behaviour this whole class exists to remove.
  asked,
}

/// The intervals, and the one rule that reads them.
class CheckSchedule {
  const CheckSchedule({
    this.whileOpen = const Duration(minutes: 15),
    this.minGap = const Duration(minutes: 5),
    this.firstRetry = const Duration(seconds: 30),
    this.maxRetry = const Duration(minutes: 10),
  });

  /// How often a check happens while the app stays open. The number is a
  /// constant on purpose: it moves without touching any other behaviour.
  final Duration whileOpen;

  /// The shortest gap between two automatic checks, whatever asked for them.
  /// Coming back from a game twice in a minute is not two reasons to fetch.
  final Duration minGap;

  /// The first wait after a failed check. A failure is retried sooner than a
  /// success is repeated, because the next attempt may well be the one that
  /// answers.
  final Duration firstRetry;

  /// The longest wait after repeated failures: a server that is down must not
  /// be hammered, and a person must not watch a spinner that is really a queue.
  final Duration maxRetry;

  /// The wait after [failures] failures in a row, doubled each time, capped.
  Duration retryGap(int failures) {
    if (failures <= 0) {
      return firstRetry;
    }
    final int millis = firstRetry.inMilliseconds * (1 << (failures - 1).clamp(0, 16));
    return millis >= maxRetry.inMilliseconds ? maxRetry : Duration(milliseconds: millis);
  }

  /// The gap that applies right now, before any failure is taken into account.
  Duration gapFor(CheckReason reason) => switch (reason) {
    // A launch may legitimately be minutes after the last check: the app was
    // closed and opened again, and the persisted answer is still fresh.
    CheckReason.launch => minGap,
    CheckReason.resumed => minGap,
    CheckReason.whileOpen => whileOpen,
    // Asked never waits.
    CheckReason.asked => Duration.zero,
  };

  /// Whether a check may run now.
  ///
  /// [failures] is how many automatic checks in a row have failed; it makes the
  /// next automatic attempt come sooner, up to [maxRetry]. A person asking is
  /// never held back by a previous failure.
  bool due(
    CheckReason reason, {
    required DateTime now,
    DateTime? lastCheckAt,
    int failures = 0,
  }) {
    if (reason == CheckReason.asked) {
      return true;
    }
    if (lastCheckAt == null) {
      return true;
    }
    final Duration gap = failures > 0 ? retryGap(failures) : gapFor(reason);
    return now.difference(lastCheckAt) >= gap;
  }

  /// How long until the next automatic check, or null when one is due now.
  ///
  /// The timer the app runs asks this rather than the interval directly, so a
  /// failure shortens the wait and a success keeps the long one.
  Duration? untilNext({
    required DateTime now,
    DateTime? lastCheckAt,
    int failures = 0,
  }) {
    if (lastCheckAt == null) {
      return Duration.zero;
    }
    final Duration gap = failures > 0 ? retryGap(failures) : whileOpen;
    final Duration elapsed = now.difference(lastCheckAt);
    if (elapsed >= gap) {
      return Duration.zero;
    }
    return gap - elapsed;
  }

  @override
  String toString() =>
      'CheckSchedule(whileOpen $whileOpen, minGap $minGap, retry $firstRetry..$maxRetry)';
}
