import 'package:flutter/foundation.dart';

import '../core/bank/bank_loader.dart';
import '../core/bank/bank_models.dart';
import '../core/bank/bank_source.dart';
import '../core/modes/mode_registrations.dart';
import '../core/modes/mode_registry.dart';
import 'app_scope.dart';

/// Boot sequence: register modes, load the bank, report what happened.
///
/// Loading is awaited before the first frame so no mode can open against an
/// empty bank. It takes ~40 ms for the 5k-question file, which is cheaper than
/// every screen needing a loading state.
abstract final class AppBootstrap {
  static Future<AppState> run({BankSource? source}) async {
    final ModeRegistry registry = buildModeRegistry();
    final Stopwatch watch = Stopwatch()..start();
    try {
      final QuestionBank bank = await BankLoader.load(source ?? const AssetBankSource());
      watch.stop();
      for (final String warning in bank.warnings) {
        debugPrint('bank: $warning');
      }
      return AppState(registry: registry, bank: bank, bankLoadDuration: watch.elapsed);
    } on Object catch (error, stack) {
      watch.stop();
      debugPrint('bank load failed: $error\n$stack');
      return AppState(
        registry: registry,
        bank: null,
        bankError: error.toString(),
        bankLoadDuration: watch.elapsed,
      );
    }
  }
}
