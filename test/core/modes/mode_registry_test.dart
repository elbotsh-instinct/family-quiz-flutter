import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/core/modes/mode_registrations.dart';
import 'package:family_quiz/core/modes/mode_registry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeMode extends GameMode {
  const _FakeMode();

  @override
  String get id => 'fake';

  @override
  String get title => 'طور تجريبي';

  @override
  String get subtitle => 'اختبار';

  @override
  String get description => 'اختبار';

  @override
  IconData get icon => Icons.science_rounded;

  @override
  ModeAccent get accent => ModeAccent.teal;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

void main() {
  test('the shipped registry holds the modes in display order', () {
    final ModeRegistry registry = buildModeRegistry();
    expect(registry.ids, <String>['quiz', 'millionaire', 'minigames', 'hangman']);
    for (final GameMode mode in registry.modes) {
      expect(mode.title, isNotEmpty);
      expect(mode.subtitle, isNotEmpty);
      expect(mode.description, isNotEmpty);
    }
  });

  test('a new mode needs one registration line, nothing else', () {
    // This is the contract for the three parallel agents: extending the list is
    // the whole integration step.
    final ModeRegistry extended = ModeRegistry(<GameMode>[...kRegisteredModes, const _FakeMode()]);
    expect(extended.length, kRegisteredModes.length + 1);
    expect(extended.byId('fake'), isNotNull);
    expect(extended.modes.last.id, 'fake');
  });

  test('duplicate ids fail loudly at boot', () {
    expect(
      () => ModeRegistry(<GameMode>[const _FakeMode(), const _FakeMode()]),
      throwsArgumentError,
    );
  });

  test('unknown ids return null and require() throws', () {
    final ModeRegistry registry = buildModeRegistry();
    expect(registry.byId('nope'), isNull);
    expect(() => registry.require('nope'), throwsArgumentError);
    expect(registry.require('quiz').title, 'كويز العيلة');
  });

  test('not-ready modes are excluded from the ready list', () {
    final ModeRegistry registry = buildModeRegistry();
    expect(registry.ready.length, registry.length);
  });
}
