import 'dart:io';

import 'package:family_quiz/core/bank/bank_image_assets.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_harness.dart';

/// Every image the bank references must exist in the bundle: a picture question
/// that draws an empty slot is a bug, not a cosmetic detail. The bundle also has
/// a size budget so the site's full-size originals cannot slip into the APK.
void main() {
  late QuestionBank bank;

  setUpAll(() {
    bank = loadRealBank();
  });

  test('every image ref in the bank resolves to a bundled file', () {
    final List<String> missing = <String>[];
    final Set<String> refs = <String>{};
    for (final Question question in bank.allQuestions) {
      for (final BankImage image in question.images) {
        refs.add(image.path);
        final String path = BankImageAssets.path(image);
        if (!File(path).existsSync()) {
          missing.add('${question.id} -> $path');
        }
      }
    }
    expect(refs, isNotEmpty, reason: 'the bank has picture questions');
    expect(missing, isEmpty, reason: 'missing assets: ${missing.take(10).join(', ')}');
  });

  test('the image bundle stays inside its size budget', () {
    // Guards against someone dropping the site's originals (8 MB of JPGs and
    // SVG flags) straight into the APK. Extra images are fine; bloat is not.
    int bytes = 0;
    for (final FileSystemEntity entity in Directory(
      BankImageAssets.root,
    ).listSync(recursive: true)) {
      if (entity is File) {
        bytes += entity.lengthSync();
      }
    }
    const int budget = 6 * 1024 * 1024;
    expect(bytes, lessThan(budget), reason: 'bundled images are ${bytes ~/ 1024} KB');
  });

  test('the path rule is the documented one', () {
    expect(BankImageAssets.pathForRef('fl/ae'), 'assets/bank/img/fl/ae.webp');
    expect(
      BankImageAssets.path(const BankImage(path: 'rb/soccer_0')),
      'assets/bank/img/rb/soccer_0.webp',
    );
  });
}
