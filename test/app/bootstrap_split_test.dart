import 'dart:convert';
import 'dart:io';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/bootstrap.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/content/incremental_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_harness.dart';

/// Activation is the read that turns downloaded category files into the bank
/// the game plays, and it is allowed to fail: a half-activated bank that plays
/// some pictures and not others is worse than the old bank still playing.
///
/// These four cases are the failure path, written before the happy one. Each
/// builds a candidate that should be refused and asserts that the app plays
/// exactly what it played before, and that nothing was deleted on the way out.

const String _probeRef = 'rb/__blob_probe';

/// The bundled bank, with its version moved on and one picture question that
/// the bundle does not carry: that question is the probe for whether the split
/// store's own pictures are what the game would draw.
String _bankJson({required String version, bool dropCategories = false}) {
  final Map<String, Object?> bank =
      jsonDecode(File('assets/bank/bank.json').readAsStringSync()) as Map<String, Object?>;
  bank['version'] = version;
  final List<Object?> cats = bank['cats']! as List<Object?>;
  if (dropCategories) {
    bank['cats'] = cats.take(1).toList();
  } else {
    final Map<String, Object?> first = cats.first! as Map<String, Object?>;
    final List<Object?> easy = List<Object?>.from(first['easy']! as List<Object?>);
    easy.add(<String, Object?>{
      'id': 'probe-0001',
      'q': 'سؤال بصورة من المخزن الجديد',
      'a': 'جواب',
      'imgs': <String>[_probeRef],
    });
    first['easy'] = easy;
  }
  return jsonEncode(bank);
}

int _questionCount(String json) {
  final Map<String, Object?> bank = jsonDecode(json) as Map<String, Object?>;
  int total = 0;
  for (final Object? raw in bank['cats']! as List<Object?>) {
    final Map<String, Object?> cat = raw! as Map<String, Object?>;
    for (final String tier in const <String>['easy', 'medium', 'hard']) {
      total += (cat[tier] as List<Object?>? ?? const <Object?>[]).length;
    }
  }
  return total;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadTestImages();
  });

  late Directory root;
  late File blob;

  setUp(() {
    root = Directory.systemTemp.createTempSync('split-activation');
    blob = File('${root.path}/blob.webp')
      ..writeAsBytesSync(File('assets/bank/img/rb/soccer_0.webp').readAsBytesSync());
  });

  tearDown(() {
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  AssembledBank candidate({
    required String version,
    bool withBlob = true,
    bool dropCategories = false,
  }) {
    final String json = _bankJson(version: version, dropCategories: dropCategories);
    return AssembledBank(
      version: version,
      json: json,
      categories: dropCategories ? 1 : 21,
      questions: _questionCount(json),
      droppedForMissingPictures: 0,
      images: <String, File>{_probeRef: withBlob ? blob : File('${root.path}/gone.webp')},
    );
  }

  test('an older split bank cannot downgrade the game', () async {
    final AppState state = await AppBootstrap.run(split: candidate(version: 'v500'));

    expect(state.contentVersion, isNull, reason: 'the bundle is playing');
    expect(state.bank!.version, isNot('v500'));
  });

  test('a split bank with fewer questions than the one playing is refused', () async {
    final AppState state = await AppBootstrap.run(split: candidate(version: 'v600', dropCategories: true));

    expect(state.contentVersion, isNull);
    expect(state.bank!.allQuestions.length, greaterThan(_questionCount(_bankJson(version: 'v600', dropCategories: true))));
  });

  test('a split bank whose picture is gone is refused, not played with a hole', () async {
    final AppState state = await AppBootstrap.run(split: candidate(version: 'v600', withBlob: false));

    expect(state.contentVersion, isNull, reason: 'a bank missing a picture must not become the game');
    expect(state.bank!.allQuestions.length, greaterThan(0));
  });

  test('an unreadable split bank is refused and nothing is deleted', () async {
    final AssembledBank broken = AssembledBank(
      version: 'v600',
      json: '{"version":"v600","cats": [',
      categories: 1,
      questions: 5000,
      droppedForMissingPictures: 0,
      images: <String, File>{_probeRef: blob},
    );

    final AppState state = await AppBootstrap.run(split: broken);

    expect(state.contentVersion, isNull);
    expect(blob.existsSync(), isTrue, reason: 'a refused activation keeps the files for the next try');
  });

  test('a split bank that passes every gate plays, and says where it came from', () async {
    final AssembledBank split = candidate(version: 'v600');
    final AppState state = await AppBootstrap.run(split: split);

    expect(state.contentVersion, 'split v600');
    expect(state.bank!.version, 'v600');
    // The probe question is only in the game if the split store's own picture
    // answered for its ref: the bundle does not carry that ref at all.
    final bool hasProbe = state.bank!.allQuestions
        .expand((Question q) => q.images)
        .any((BankImage image) => image.path == _probeRef);
    expect(hasProbe, isTrue);
    final ImageProvider provider = state.images.provider(_probeRef);
    expect(provider, isA<FileImage>());
    expect((provider as FileImage).file.path, blob.path);
  });
}
