import 'package:family_quiz/core/bank/bank_images.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/question_deck.dart';
import 'package:family_quiz/core/modes/mode_registry.dart';
import 'package:family_quiz/core/performance/quality_tier.dart';
import 'package:family_quiz/core/settings/settings_controller.dart';
import 'package:flutter/widgets.dart';

/// Everything a mode needs from the app shell, resolved once at boot.
@immutable
class AppState {
  const AppState({
    required this.registry,
    required this.bank,
    required this.images,
    this.contentVersion,
    this.bankError,
    this.bankLoadDuration,
    this.quality = QualityProfile.standard,
    this.settings,
  });

  final ModeRegistry registry;

  /// Null when the bank failed to load; [bankError] then says why.
  final QuestionBank? bank;

  /// Where a question's picture comes from: the downloaded pack, then the app.
  final BankImages images;

  /// The content pack in use, or null when the app is playing the bundle.
  final String? contentVersion;

  final String? bankError;
  final Duration? bankLoadDuration;

  /// How much visual work this device gets. Decided once at boot.
  final QualityProfile quality;

  /// The sound and motion switches. Null means the process-wide controller,
  /// which is what the app runs on; a test hands in its own.
  final SettingsController? settings;

  SettingsController get settingsController => settings ?? SettingsController.instance;

  bool get hasBank => bank != null;

  /// A fresh no-repeat deck over the loaded bank.
  QuestionDeck? newDeck({int? seed}) {
    final QuestionBank? bank = this.bank;
    return bank == null ? null : QuestionDeck(bank: bank, seed: seed);
  }
}

/// Inherited access to [AppState]. Modes read the bank through this, never by
/// loading the asset themselves.
class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.state, required super.child});

  final AppState state;

  static AppState of(BuildContext context) {
    final AppState? state = maybeOf(context);
    assert(state != null, 'AppScope.of() called outside the app shell');
    return state!;
  }

  /// Null outside the shell, for widgets that also run in isolated tests.
  static AppState? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppScope>()?.state;
  }

  /// The quality profile, defaulting to [QualityProfile.standard] outside the
  /// shell so a widget test never needs to build the whole app.
  /// The picture resolver. Required: a question's picture has to come from
  /// somewhere, and a default here would silently resolve to nothing.
  static BankImages imagesOf(BuildContext context) {
    final AppState? state = maybeOf(context);
    assert(state != null, 'AppScope.imagesOf() called outside the app shell');
    return state!.images;
  }

  static QualityProfile qualityOf(BuildContext context) {
    return maybeOf(context)?.quality ?? QualityProfile.standard;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => oldWidget.state != state;
}
