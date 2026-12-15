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

/// The store the downloaded content lives in, or null when this platform has no
/// application support directory. Never downloads.
Future<ContentPackStore?> openContentStore() async {
  try {
    final Directory root = await getApplicationSupportDirectory();
    return ContentPackStore(
      root: Directory('${root.path}/content'),
      fetcher: const HttpClientContentFetcher(),
    );
  } on Object catch (error) {
    debugPrint('content: no store ($error), playing the bundle');
    return null;
  }
}

/// Finds the content pack already on disk, if any. Never downloads: the pack is
/// optional in every path, and an app that cannot reach the content repo plays
/// the bundled game.
Future<ActivePack?> findInstalledPack(ContentPackStore? store) async {
  try {
    return await store?.active();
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
    ContentPackStore? store,
  }) async {
    final ModeRegistry registry = buildModeRegistry();
    final QualityProfile quality = QualityProfile(
      await resolveQualityProbe(probe: qualityProbe).resolve(),
    );
    // Always through PackBankSource, so the label says which source answered
    // even when a caller injected one: "bundled" and "pack vN" must never be
    // confused in a support conversation.
    final BankSource bundled = source ?? const AssetBankSource();
    ActivePack? active = pack;
    final Stopwatch watch = Stopwatch()..start();
    while (true) {
      final BankImages resolver =
          images ??
          BankImageResolver(
            bundledRefs: await BankImageResolver.loadBundledRefs(),
            packImageRoot: active?.imageDirectory,
          );
      try {
        final BankImageAudit audit = auditBankImages(
          await BankLoader.load(PackBankSource(pack: active, bundled: bundled)),
          resolver,
        );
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
          contentVersion: active?.version,
          bankLoadDuration: watch.elapsed,
          quality: quality,
        );
      } on Object catch (error, stack) {
        if (active == null) {
          watch.stop();
          debugPrint('bank load failed: $error\n$stack');
          return AppState(
            registry: registry,
            bank: null,
            images: resolver,
            bankError: error.toString(),
            bankLoadDuration: watch.elapsed,
            quality: quality,
          );
        }
        // The pack that installed cleanly cannot be read now. One bad pack must
        // not cost the game, so the pointer is dropped and the bundle plays.
        debugPrint('content: pack ${active.version} unreadable ($error), dropping it');
        try {
          await store?.discardActive();
        } on Object catch (dropError) {
          debugPrint('content: could not clear the pack pointer ($dropError)');
        }
        active = null;
      }
    }
  }
}
