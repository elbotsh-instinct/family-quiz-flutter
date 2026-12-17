import 'package:material_ui/material_ui.dart';

/// How many times a transfer is tried, and how long it waits in between.
///
/// A phone on a bad network is the normal case, not an error: the same request
/// that failed on a lift door usually works four seconds later. The waits grow
/// so a server that is down is not hammered, and they are capped so a person is
/// never left watching a spinner that is really a queue.
@immutable
class RetryPolicy {
  const RetryPolicy({
    this.attempts = 2,
    this.baseDelay = const Duration(milliseconds: 600),
    this.factor = 2,
    this.maxDelay = const Duration(seconds: 20),
  });

  /// Total tries, the first one included. Two means one retry.
  final int attempts;

  /// The wait before the second try.
  final Duration baseDelay;

  /// What each further wait is multiplied by.
  final int factor;

  /// The longest wait, whatever the arithmetic says.
  final Duration maxDelay;

  /// The wait before try number [attempt] (1-based, so try 1 waits nothing).
  Duration delayBefore(int attempt) {
    if (attempt <= 1) {
      return Duration.zero;
    }
    int millis = baseDelay.inMilliseconds;
    for (int i = 2; i < attempt; i++) {
      millis *= factor;
    }
    return millis > maxDelay.inMilliseconds ? maxDelay : Duration(milliseconds: millis);
  }
}
