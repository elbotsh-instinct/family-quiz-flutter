import 'package:flutter/services.dart' show rootBundle;

/// Where bank JSON comes from.
///
/// Implementations are tiny on purpose: the loader owns parsing, the source
/// owns bytes. `FileBankSource` (dart:io) lives in a separate file so this one
/// stays web-safe.
abstract interface class BankSource {
  /// Human-readable origin, shown in diagnostics and the home footer.
  String get label;

  Future<String> read();
}

/// The bank bundled into the app (Android assets, web assets, tests).
class AssetBankSource implements BankSource {
  const AssetBankSource([this.assetPath = defaultAssetPath]);

  static const String defaultAssetPath = 'assets/bank/bank.json';

  final String assetPath;

  @override
  String get label => assetPath;

  @override
  Future<String> read() => rootBundle.loadString(assetPath);
}

/// In-memory JSON, for tests and for banks fetched from elsewhere later.
class StringBankSource implements BankSource {
  const StringBankSource(this.json, {this.label = 'memory'});

  final String json;

  @override
  final String label;

  @override
  Future<String> read() async => json;
}
