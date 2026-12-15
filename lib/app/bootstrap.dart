import 'dart:io';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_images.dart';
import 'package:family_quiz/core/bank/bank_loader.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:family_quiz/core/content/pack_bank_source.dart';
import 'package:family_quiz/core/modes/mode_registrations.dart';
import 'package:family_quiz/core/modes/mode_registry.dart';
import 'package:family_quiz/core/performance/quality_probe.dart';
import 'package:family_quiz/core/performance/quality_tier.dart';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Finds the content pack already on disk, if any. Never downloads: the pack is
/// optional in every path, and an app that cannot reach the content repo plays
/// the bundled game.
Future<ActivePack?> findInstalledPack() async {
  try {
    final Directory root = await getApplicationSupportDirectory();
    return await ContentPackStore(
      root: Directory('${root.path}/content'),
      fetcher: const HttpClientContentFetcher(),
    ).active();
  } on Object catch (error) {
    debugPrint('content: no pack read ($error), playing the bundle');
    return null;
  }
}

/// Boot sequence: register modes, load the bank, report what happened.
///
/// Loading is awaited before the first frame so no mode can open against an
/// empty bank. It takes ~40 ms for the 5k-question file, which is cheaper than
/// every screen needing a loading state.
abstract final class AppBootstrap {
  static Future<AppState> run({
    BankSource? source,
    QualityProbe? qualityProbe,
    BankImages? images,
    ActivePack? pack,
  }) async {
    final ModeRegistry registry = buildModeRegistry();
    final QualityProfile quality = QualityProfile(
      await resolveQualityProbe(probe: qualityProbe).resolve(),
    );
    final BankImages resolver =
        images ??
        BankImageResolver(
          bundledRefs: await BankImageResolver.loadBundledRefs(),
          packImageRoot: pack?.imageDirectory,
        );
    // Always through PackBankSource, so the label says which source answered
    // even when a caller injected one: "bundled" and "pack vN" must never be
    // confused in a support conversation.
    final BankSource bankSource = PackBankSource(
      pack: source == null ? pack : null,
      bundled: source ?? const AssetBankSource(),
    );
    final Stopwatch watch = Stopwatch()..start();
    try {
      final BankImageAudit audit = auditBankImages(await BankLoader.load(bankSource), resolver);
      final QuestionBank bank = audit.bank;
      if (!audit.clean) {
        debugPrint(
          'content: ${audit.dropped} question(s) dropped, their pictures are in neither '
          'the pack nor the app',
        );
      }
      watch.stop();
      for (final String warning in bank.warnings) {
        debugPrint('bank: $warning');
      }
      return AppState(
        registry: registry,
        bank: bank,
        images: resolver,
        contentVersion: pack?.version,
        bankLoadDuration: watch.elapsed,
        quality: quality,
      );
    } on Object catch (error, stack) {
      watch.stop();
      debugPrint('bank load failed: $error\n$stack');
      return AppState(
        registry: registry,
        bank: null,
        images: resolver,
        contentVersion: pack?.version,
        bankError: error.toString(),
        bankLoadDuration: watch.elapsed,
        quality: quality,
      );
    }
  }
}
