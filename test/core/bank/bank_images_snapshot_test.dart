import 'dart:io';

import 'package:family_quiz/core/bank/bank_images.dart';
import 'package:flutter_test/flutter_test.dart';

/// A pack's contents are fixed once it is installed, and [BankImages.has] is
/// asked from `build`. Reading the directory per question per rebuild is a disk
/// call in the frame path; the resolver takes one listing and answers from it.
void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('bank-images');
  });

  tearDown(() async {
    if (temp.existsSync()) {
      await temp.delete(recursive: true);
    }
  });

  test('the pack is read once, and a file that arrives later is not seen', () async {
    File('${temp.path}/fl/ae.webp')
      ..createSync(recursive: true)
      ..writeAsBytesSync(<int>[1, 2, 3]);
    final BankImageResolver resolver = BankImageResolver(
      bundledRefs: const <String>{},
      packImageRoot: temp,
    );

    expect(resolver.has('fl/ae'), isTrue);

    File('${temp.path}/fl/late.webp')
      ..createSync(recursive: true)
      ..writeAsBytesSync(<int>[4, 5, 6]);

    expect(
      resolver.has('fl/late'),
      isFalse,
      reason: 'the listing was taken once, so nothing stats the disk per question',
    );
    expect(resolver.has('fl/ae'), isTrue);
  });

  test('a ref the pack does not hold falls through to the bundle', () async {
    final BankImageResolver resolver = BankImageResolver(
      bundledRefs: const <String>{'lm/sphinx'},
      packImageRoot: temp,
    );

    expect(resolver.has('lm/sphinx'), isTrue);
    expect(resolver.has('lm/nowhere'), isFalse);
  });
}
