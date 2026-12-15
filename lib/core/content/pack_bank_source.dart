import 'dart:io';

import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';

/// The bank from the installed content pack, or the copy inside the app.
///
/// The bundled copy is not a silent fallback: [label] says which one answered,
/// and the home footer shows that label's origin, so "downloaded v450" and
/// "bundled v449" can never be mistaken for each other.
class PackBankSource implements BankSource {
  const PackBankSource({required this.pack, this.bundled = const AssetBankSource()});

  /// The active pack, or null when the app is running on the bundle.
  final ActivePack? pack;

  final BankSource bundled;

  @override
  String get label {
    final ActivePack? active = pack;
    return active == null
        ? '${bundled.label} (bundled)'
        : '${active.bankFile.path} (pack ${active.version})';
  }

  @override
  Future<String> read() async {
    final ActivePack? active = pack;
    if (active == null) {
      return bundled.read();
    }
    final File file = active.bankFile;
    if (!file.existsSync()) {
      throw ContentPackException('المحتوى المنزّل ناقص: ${file.path} مش موجود');
    }
    return file.readAsString();
  }
}
