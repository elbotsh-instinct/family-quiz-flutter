import 'dart:io';

import 'package:family_quiz/core/bank/bank_source.dart';

/// Reads bank JSON from disk. Not available on web — import this file only from
/// tests, tooling, or desktop builds.
class FileBankSource implements BankSource {
  const FileBankSource(this.path);

  final String path;

  @override
  String get label => path;

  @override
  Future<String> read() => File(path).readAsString();
}
