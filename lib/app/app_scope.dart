import 'package:flutter/widgets.dart';

import '../core/bank/bank_models.dart';
import '../core/bank/question_deck.dart';
import '../core/modes/mode_registry.dart';

/// Everything a mode needs from the app shell, resolved once at boot.
@immutable
class AppState {
  const AppState({
    required this.registry,
    required this.bank,
    this.bankError,
    this.bankLoadDuration,
  });

  final ModeRegistry registry;

  /// Null when the bank failed to load; [bankError] then says why.
  final QuestionBank? bank;

  final String? bankError;
  final Duration? bankLoadDuration;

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
    final AppScope? scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope.of() called outside the app shell');
    return scope!.state;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => oldWidget.state != state;
}
