import 'package:family_quiz/core/update/check_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

/// The schedule, proved by arithmetic rather than by waiting.
///
/// The defect it answers: an app left open for hours never checked again, so a
/// publish could sit unseen while the screen looked fine. Every case here is a
/// clock the test controls, so "fifteen minutes passed" costs nothing.
void main() {
  final DateTime start = DateTime.utc(2026, 12, 20, 9, 0);

  group('while the app stays open', () {
    test('a check that just happened is not repeated', () {
      const CheckSchedule schedule = CheckSchedule();
      expect(
        schedule.due(CheckReason.whileOpen, now: start.add(const Duration(minutes: 1)), lastCheckAt: start),
        isFalse,
      );
    });

    test('fifteen minutes later the app looks again', () {
      const CheckSchedule schedule = CheckSchedule();
      expect(
        schedule.due(CheckReason.whileOpen, now: start.add(const Duration(minutes: 15)), lastCheckAt: start),
        isTrue,
        reason: 'this is the case that did not exist: an open app never looked again',
      );
    });

    test('fourteen minutes is not fifteen', () {
      const CheckSchedule schedule = CheckSchedule();
      expect(
        schedule.due(CheckReason.whileOpen, now: start.add(const Duration(minutes: 14)), lastCheckAt: start),
        isFalse,
      );
    });

    test('untilNext counts down to the same moment', () {
      const CheckSchedule schedule = CheckSchedule();
      expect(
        schedule.untilNext(now: start.add(const Duration(minutes: 5)), lastCheckAt: start),
        const Duration(minutes: 10),
      );
      expect(
        schedule.untilNext(now: start.add(const Duration(minutes: 20)), lastCheckAt: start),
        Duration.zero,
      );
      expect(schedule.untilNext(now: start), Duration.zero, reason: 'nothing has been checked yet');
    });
  });

  group('coming back to the app', () {
    test('a resume within the gap is not a second reason to fetch', () {
      const CheckSchedule schedule = CheckSchedule();
      expect(
        schedule.due(CheckReason.resumed, now: start.add(const Duration(minutes: 2)), lastCheckAt: start),
        isFalse,
      );
    });

    test('a resume after the gap checks, even though the open timer has not fired', () {
      const CheckSchedule schedule = CheckSchedule();
      expect(
        schedule.due(CheckReason.resumed, now: start.add(const Duration(minutes: 6)), lastCheckAt: start),
        isTrue,
      );
    });

    test('a launch minutes after the last check trusts the answer it already has', () {
      const CheckSchedule schedule = CheckSchedule();
      expect(
        schedule.due(CheckReason.launch, now: start.add(const Duration(minutes: 3)), lastCheckAt: start),
        isFalse,
      );
      expect(
        schedule.due(CheckReason.launch, now: start.add(const Duration(minutes: 7)), lastCheckAt: start),
        isTrue,
      );
    });

    test('a launch with no previous check always checks', () {
      const CheckSchedule schedule = CheckSchedule();
      expect(schedule.due(CheckReason.launch, now: start), isTrue);
    });
  });

  group('failure', () {
    test('a failed check is retried long before a successful one is repeated', () {
      const CheckSchedule schedule = CheckSchedule();
      final DateTime failedAt = start;
      expect(
        schedule.due(
          CheckReason.whileOpen,
          now: failedAt.add(const Duration(seconds: 31)),
          lastCheckAt: failedAt,
          failures: 1,
        ),
        isTrue,
        reason: 'the next attempt may be the one that answers',
      );
      expect(
        schedule.due(
          CheckReason.whileOpen,
          now: failedAt.add(const Duration(seconds: 10)),
          lastCheckAt: failedAt,
          failures: 1,
        ),
        isFalse,
      );
    });

    test('repeated failures back off and then stop growing', () {
      const CheckSchedule schedule = CheckSchedule();
      expect(schedule.retryGap(1), const Duration(seconds: 30));
      expect(schedule.retryGap(2), const Duration(seconds: 60));
      expect(schedule.retryGap(3), const Duration(seconds: 120));
      expect(schedule.retryGap(9), const Duration(minutes: 10), reason: 'capped, not doubling for ever');
      expect(schedule.retryGap(40), const Duration(minutes: 10));
    });

    test('a person asking is never held back by a failure', () {
      const CheckSchedule schedule = CheckSchedule();
      expect(
        schedule.due(
          CheckReason.asked,
          now: start.add(const Duration(seconds: 1)),
          lastCheckAt: start,
          failures: 6,
        ),
        isTrue,
      );
    });
  });

  test('the numbers are the ones the design names, and they are constants', () {
    const CheckSchedule schedule = CheckSchedule();
    expect(schedule.whileOpen, const Duration(minutes: 15));
    expect(schedule.minGap, const Duration(minutes: 5));
    expect(schedule.toString(), contains('whileOpen'));
  });
}
