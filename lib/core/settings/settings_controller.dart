import 'package:family_quiz/core/settings/settings_store.dart';
import 'package:material_ui/material_ui.dart';

/// The one place the two switches are held, changed and saved.
///
/// Everything that makes a noise or moves reads [value] from here: the sound
/// service, the screens, the entrance animations. A second copy of "muted" is
/// how an app ends up silent in one screen and loud in the next, so there is
/// exactly one, and it lives in the app state the whole tree can reach.
class SettingsController extends ChangeNotifier {
  SettingsController({SettingsStore? store}) : _store = store ?? FileSettingsStore();

  /// The process-wide one. Tests hand in their own; the app has one.
  static final SettingsController instance = SettingsController();

  final SettingsStore _store;

  AppSettings _value = const AppSettings();

  AppSettings get value => _value;

  /// Reads the saved switches once. A failure is the defaults, never a crash.
  Future<void> load() async {
    final AppSettings loaded = await _store.load();
    if (loaded == _value) {
      return;
    }
    _value = loaded;
    notifyListeners();
  }

  /// Changes the switches, tells the tree, then saves. The UI does not wait for
  /// the file: the choice is already in memory and the write is best effort.
  Future<void> update(AppSettings next) async {
    if (next == _value) {
      return;
    }
    _value = next;
    notifyListeners();
    await _store.save(next);
  }

  Future<void> setMuted(bool muted) => update(_value.copyWith(muted: muted));

  Future<void> setReduceMotion(bool reduceMotion) =>
      update(_value.copyWith(reduceMotion: reduceMotion));
}
