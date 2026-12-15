import 'package:family_quiz/core/settings/settings_controller.dart';
import 'package:family_quiz/core/settings/settings_store.dart';
import 'package:material_ui/material_ui.dart';

/// Hands the [SettingsController] to the tree and rebuilds whoever reads it when
/// a switch changes, so the sound, the sheet and the animations never disagree.
class SettingsScope extends InheritedNotifier<SettingsController> {
  const SettingsScope({super.key, required SettingsController controller, required super.child})
    : super(notifier: controller);

  static SettingsController of(BuildContext context) {
    final SettingsScope? scope = context.dependOnInheritedWidgetOfExactType<SettingsScope>();
    return scope?.notifier ?? SettingsController.instance;
  }

  static AppSettings settingsOf(BuildContext context) => of(context).value;

  /// Whether motion should be skipped: the person's own switch, or the platform
  /// asking for less movement. Anything that animates asks this first.
  static bool reduceMotionOf(BuildContext context) =>
      settingsOf(context).reduceMotion ||
      (MediaQuery.maybeOf(context)?.disableAnimations ?? false);
}
