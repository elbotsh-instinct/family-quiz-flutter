import 'dart:convert';
import 'dart:io';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/bootstrap.dart';
import 'package:family_quiz/core/bank/bank_images.dart';
import 'package:family_quiz/core/bank/bank_loader.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:family_quiz/core/performance/quality_probe.dart';
import 'package:family_quiz/core/performance/quality_tier.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// One question with a picture, one without, in a bank the loader accepts.
String bankJson({
  required String version,
  String withImage = 'fl/ae',
  String missingImage = 'zz/gone',
}) {
  return jsonEncode(<String, Object?>{
    'version': version,
    'cats': <Object?>[
      <String, Object?>{
        'name': 'دين',
        'easy': <Object?>[
          <String, Object?>{
            'q': 'سؤال بصورة موجودة',
            'ch': <String>['أ', 'ب'],
            'a': 'أ',
            'imgs': <String>[withImage],
            'id': 'c01-0001',
          },
          <String, Object?>{
            'q': 'سؤال بصورة ناقصة',
            'ch': <String>['أ', 'ب'],
            'a': 'أ',
            'imgs': <String>[missingImage],
            'id': 'c01-0002',
          },
          <String, Object?>{
            'q': 'سؤال من غير صورة',
            'ch': <String>['أ', 'ب'],
            'a': 'أ',
            'id': 'c01-0003',
          },
        ],
        'medium': <Object?>[],
        'hard': <Object?>[],
      },
    ],
  });
}

void main() {
  // The bundled refs come from the asset manifest, which needs a binding.
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('bank-images');
  });

  tearDown(() async {
    if (temp.existsSync()) {
      await temp.delete(recursive: true);
    }
  });

  group('the resolver', () {
    test('a pack picture wins over the bundled one', () async {
      final Directory img = Directory('${temp.path}/img/fl')..createSync(recursive: true);
      File('${img.path}/ae.webp').writeAsBytesSync(<int>[1, 2, 3]);

      final BankImageResolver resolver = BankImageResolver(
        bundledRefs: const <String>{'fl/ae'},
        packImageRoot: Directory('${temp.path}/img'),
      );

      expect(resolver.has('fl/ae'), isTrue);
      expect(resolver.provider('fl/ae'), isA<FileImage>(), reason: 'the pack answers first');
    });

    test('without a pack the bundled copy answers', () {
      final BankImageResolver resolver = BankImageResolver(bundledRefs: const <String>{'fl/ae'});
      expect(resolver.has('fl/ae'), isTrue);
      expect(resolver.provider('fl/ae'), isA<AssetImage>());
    });

    test('a ref in neither source is not drawable', () {
      final BankImageResolver resolver = BankImageResolver(bundledRefs: const <String>{'fl/ae'});
      expect(resolver.has('zz/gone'), isFalse);
    });
  });

  group('the audit', () {
    test('drops the question whose picture is in neither source', () {
      final QuestionBank bank = _parse(bankJson(version: 'v1'));
      final BankImageAudit audit = auditBankImages(
        bank,
        BankImageResolver(bundledRefs: const <String>{'fl/ae'}),
      );

      expect(audit.dropped, 1);
      expect(audit.clean, isFalse);
      expect(audit.bank.totalQuestions, 2);
      expect(audit.bank.byId('c01-0002'), isNull, reason: 'the gap question is gone');
      expect(audit.bank.byId('c01-0001'), isNotNull);
      expect(audit.bank.byId('c01-0003'), isNotNull, reason: 'a question with no picture is fine');
      // The category is rebuilt, not left pointing at the dropped question.
      expect(audit.bank.category('دين')!.questionsIn(Tier.easy).length, 2);
    });

    test('a bank with every picture available is returned untouched', () {
      final QuestionBank bank = _parse(bankJson(version: 'v1'));
      final BankImageAudit audit = auditBankImages(
        bank,
        BankImageResolver(bundledRefs: const <String>{'fl/ae', 'zz/gone'}),
      );

      expect(audit.dropped, 0);
      expect(audit.clean, isTrue);
      expect(identical(audit.bank, bank), isTrue, reason: 'no needless rebuild');
    });
  });

  group('boot', () {
    test('drops the questions it cannot draw before any mode sees the bank', () async {
      final AppState state = await AppBootstrap.run(
        source: StringBankSource(bankJson(version: 'v9'), label: 'test-bank'),
        images: BankImageResolver(bundledRefs: const <String>{'fl/ae'}),
        qualityProbe: const StubQualityProbe(QualityTier.low),
      );

      expect(state.bank!.totalQuestions, 2);
      expect(state.bank!.byId('c01-0002'), isNull);
      expect(state.images, isA<BankImageResolver>());
    });

    test('a pack on disk is what the app plays, and it says so', () async {
      final Directory packDir = Directory('${temp.path}/content/v9')..createSync(recursive: true);
      Directory('${packDir.path}/img/fl').createSync(recursive: true);
      File('${packDir.path}/img/fl/ae.webp').writeAsBytesSync(<int>[1, 2, 3]);
      File('${packDir.path}/bank.json').writeAsStringSync(bankJson(version: 'v9'));
      final ActivePack pack = ActivePack(version: 'v9', directory: packDir);

      final AppState state = await AppBootstrap.run(
        pack: pack,
        qualityProbe: const StubQualityProbe(QualityTier.low),
      );

      expect(state.contentVersion, 'v9');
      expect(state.bank!.version, 'v9');
      expect(
        state.bank!.origin,
        contains('pack v9'),
        reason: 'the label says which source answered',
      );
      // The pack has fl/ae and not zz/gone, so the same question goes.
      expect(state.bank!.totalQuestions, 2);
    });

    test('no pack means the bundle, and the label says bundled', () async {
      final AppState state = await AppBootstrap.run(
        source: StringBankSource(bankJson(version: 'v449'), label: 'assets/bank/bank.json'),
        images: BankImageResolver(bundledRefs: const <String>{'fl/ae'}),
        qualityProbe: const StubQualityProbe(QualityTier.low),
      );
      expect(state.contentVersion, isNull);
      expect(state.bankError, isNull, reason: 'boot must not swallow a failure');
      expect(state.bank, isNotNull);
      expect(
        state.bank!.origin,
        contains('bundled'),
        reason: 'the label says which source answered',
      );
    });
  });
}

QuestionBank _parse(String json) {
  // Through the real loader, so the shape here is the shape the app parses.
  return BankLoader.parse(json, origin: 'test-bank');
}
