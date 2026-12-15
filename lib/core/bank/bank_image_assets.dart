import 'package:family_quiz/core/bank/bank_models.dart';

/// Where a bank image lives inside the app.
///
/// `bank.json` stores refs without an extension (`fl/ae`, `lm/sphinx`,
/// `rb/soccer_0`). The bundle stores every one of them as WebP under
/// `assets/bank/img/`, so the rule is one line and no mode has to guess:
///
/// ```dart
/// Image.asset(bankImageAssetPath(question.images.first))
/// ```
///
/// The source files on the site are mixed (SVG flags, JPG landmarks, WebP
/// rebus pictures); they were rasterised and normalised to WebP so Flutter can
/// draw all of them without an SVG package.
abstract final class BankImageAssets {
  static const String root = 'assets/bank/img';

  static String pathForRef(String ref) => '$root/$ref.webp';

  static String path(BankImage image) => pathForRef(image.path);

  /// True when [ref] already carries a file extension, which the bank does not
  /// do today — kept so a future bank that does is not silently double-suffixed.
  static bool hasExtension(String ref) {
    final int slash = ref.lastIndexOf('/');
    final int dot = ref.lastIndexOf('.');
    return dot > slash;
  }
}
