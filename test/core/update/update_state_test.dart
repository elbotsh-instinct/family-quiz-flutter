import 'package:family_quiz/core/update/update_state.dart';
import 'package:flutter_test/flutter_test.dart';

/// The transition table is the contract the screen, the controller and the docs
/// all read. These cases are what stops a new state from being added without
/// deciding where it may come from and go to.
void main() {
  test('every phase has a row in the table', () {
    for (final UpdatePhase phase in UpdatePhase.values) {
      expect(
        kUpdateTransitions.containsKey(phase),
        isTrue,
        reason: '$phase has no row, so nothing can say where it leads',
      );
    }
  });

  test('the thirteen states the phase asked for are all here', () {
    expect(UpdatePhase.values, hasLength(13));
    expect(UpdatePhase.values, containsAll(<UpdatePhase>[
      UpdatePhase.idle,
      UpdatePhase.checking,
      UpdatePhase.upToDate,
      UpdatePhase.updateAvailable,
      UpdatePhase.downloading,
      UpdatePhase.paused,
      UpdatePhase.verifying,
      UpdatePhase.readyToInstall,
      UpdatePhase.awaitingPermission,
      UpdatePhase.installerOpened,
      UpdatePhase.installed,
      UpdatePhase.failed,
      UpdatePhase.cancelled,
    ]));
  });

  test('staying put is always allowed', () {
    for (final UpdatePhase phase in UpdatePhase.values) {
      expect(canTransition(phase, phase), isTrue);
    }
  });

  test('installed is only reachable from an install that was opened or proven', () {
    for (final UpdatePhase phase in UpdatePhase.values) {
      if (phase == UpdatePhase.installed) {
        continue;
      }
      final bool allowed = canTransition(phase, UpdatePhase.installed);
      expect(
        allowed,
        phase == UpdatePhase.installerOpened ||
            phase == UpdatePhase.readyToInstall ||
            phase == UpdatePhase.awaitingPermission ||
            phase == UpdatePhase.idle,
        reason: '$phase -> installed must not exist: nothing else proves an install',
      );
    }
  });

  test('a download cannot claim to be up to date without a check', () {
    expect(canTransition(UpdatePhase.downloading, UpdatePhase.upToDate), isFalse);
    expect(canTransition(UpdatePhase.verifying, UpdatePhase.upToDate), isFalse);
    expect(canTransition(UpdatePhase.paused, UpdatePhase.upToDate), isFalse);
  });

  test('a check cannot start from inside a download', () {
    expect(canTransition(UpdatePhase.downloading, UpdatePhase.checking), isFalse);
    expect(canTransition(UpdatePhase.verifying, UpdatePhase.checking), isFalse);
  });

  test('nothing goes backwards to idle from a running step', () {
    expect(canTransition(UpdatePhase.downloading, UpdatePhase.idle), isFalse);
    expect(canTransition(UpdatePhase.checking, UpdatePhase.updateAvailable), isTrue);
  });

  test('a failure can be retried and a cancellation can be resumed', () {
    expect(canTransition(UpdatePhase.failed, UpdatePhase.downloading), isTrue);
    expect(canTransition(UpdatePhase.cancelled, UpdatePhase.downloading), isTrue);
    expect(canTransition(UpdatePhase.paused, UpdatePhase.downloading), isTrue);
  });
}
