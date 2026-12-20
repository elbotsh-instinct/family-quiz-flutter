import 'dart:io';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_images.dart';
import 'package:family_quiz/core/bank/bank_loader.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:family_quiz/core/content/content_version.dart';
import 'package:family_quiz/core/content/incremental_store.dart';
import 'package:family_quiz/core/content/pack_bank_source.dart';
import 'package:family_quiz/core/modes/mode_registrations.dart';
import 'package:family_quiz/core/modes/mode_registry.dart';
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
/// A split bank that passed every gate, with the resolver its pictures need.
class _Activated {
  const _Activated({required this.bank, required this.images});

  final QuestionBank bank;
  final BankImages images;
}

abstract final class AppBootstrap {
  static Future<AppState> run({
    BankSource? source,
    QualityProfile? quality,
    BankImages? images,
    ActivePack? pack,
    ContentPackStore? store,
    // The split store's assembled bank, when it holds one. Activation is a read
    // at boot: nothing here writes, and a candidate that does not pass every
    // gate below leaves the app playing exactly what it plays today.
    AssembledBank? split,
  }) async {
    final ModeRegistry registry = buildModeRegistry();
    final QualityProfile profile = quality ?? resolveQualityProfile();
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
        QuestionBank bank = audit.bank;
        if (!audit.clean) {
          debugPrint(
            'content: ${audit.dropped} question(s) dropped, their pictures are in neither '
            'the pack nor the app',
          );
        }
        BankImages playingImages = resolver;
        String? contentVersion = active?.version;
        final AssembledBank? splitBank = split;
        if (splitBank != null) {
          final _Activated? activated = await _activateSplit(splitBank, playing: bank);
          if (activated != null) {
            bank = activated.bank;
            playingImages = activated.images;
            // The source is in the label on purpose: months from now a support
            // conversation has to tell "split v589" from "pack v547" from the
            // bundle without opening a folder.
            contentVersion = 'split ${splitBank.version}';
          }
        }
        watch.stop();
        for (final String warning in bank.warnings) {
          debugPrint('bank: $warning');
        }
        return AppState(
          registry: registry,
          bank: bank,
          images: playingImages,
          contentVersion: contentVersion,
          bankLoadDuration: watch.elapsed,
          quality: profile,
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
            quality: profile,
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

  /// Turns the split store's assembled bank into the bank the game plays, or
  /// returns null and leaves the game on what it already had.
  ///
  /// Three gates, all measurable, and each one exists because the alternative
  /// is a game quietly worse than the one that was already playing:
  ///
  ///  * it must be newer than what is playing, so a store holding older
  ///    categories can never downgrade the app;
  ///  * it must not hold fewer questions than what is playing, so a partial
  ///    publish stays partial on disk instead of becoming the game;
  ///  * it must load, and every picture its questions need must resolve, so a
  ///    bank cannot arrive missing the pictures it was written against.
  ///
  /// Nothing is deleted on the way out: a refused candidate leaves its files
  /// where they are, and the next launch tries again.
  static Future<_Activated?> _activateSplit(AssembledBank split, {required QuestionBank playing}) async {
    final ContentVersion? next = ContentVersion.tryParse(split.version);
    final ContentVersion? now = ContentVersion.tryParse(playing.version);
    if (next == null) {
      debugPrint('split: ${split.version} is not a version, not activating');
      return null;
    }
    if (now != null && next <= now) {
      debugPrint('split: ${split.version} is not newer than ${playing.version}, not activating');
      return null;
    }
    if (split.questions < playing.allQuestions.length) {
      debugPrint(
        'split: ${split.version} holds ${split.questions} questions against '
        '${playing.allQuestions.length}, not activating',
      );
      return null;
    }
    try {
      final BankImageResolver images = BankImageResolver(
        bundledRefs: await BankImageResolver.loadBundledRefs(),
        blobFiles: split.images,
      );
      final BankImageAudit audit = auditBankImages(
        await BankLoader.load(StringBankSource(split.json, label: 'split ${split.version}')),
        images,
      );
      if (!audit.clean) {
        debugPrint(
          'split: ${split.version} needs ${audit.dropped} picture(s) this phone does not have, '
          'not activating',
        );
        return null;
      }
      return _Activated(bank: audit.bank, images: images);
    } on Object catch (error) {
      debugPrint('split: ${split.version} did not load ($error), not activating');
      return null;
    }
  }
}
