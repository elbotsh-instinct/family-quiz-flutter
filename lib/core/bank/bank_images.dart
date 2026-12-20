import 'dart:io';

import 'package:family_quiz/core/bank/bank_image_assets.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:flutter/services.dart' show AssetManifest, rootBundle;
import 'package:material_ui/material_ui.dart';

/// Where a question's picture comes from.
///
/// Two sources, in this order: a downloaded content pack, then the copy inside
/// the app. A question whose picture is in neither is not shown at all — a
/// question with a gap where its picture should be is worse than a question the
/// family never sees.
abstract interface class BankImages {
  /// True when [ref] can be drawn from one of the two sources.
  bool has(String ref);

  /// The picture for [ref]. Only call when [has] is true.
  ImageProvider provider(String ref);
}

/// Resolves a bank ref against a content pack and the bundled assets.
class BankImageResolver implements BankImages {
  BankImageResolver({required this.bundledRefs, this.packImageRoot, this.blobFiles});

  /// Refs the app ships, as they appear in `bank.json` (`fl/ae`, not a path).
  final Set<String> bundledRefs;

  /// The `img/` directory of the active pack, or null when the app is running
  /// on the bundle alone.
  final Directory? packImageRoot;

  /// Pictures from the split content store, keyed by the ref the bank uses.
  ///
  /// The files are named by their hash, so this map is the only thing that
  /// knows which file answers for `rb/soccer_0`. It comes from the category
  /// files the store downloaded, and it wins over the pack and the bundle: a
  /// split bank's own pictures are the ones its questions were written against.
  final Map<String, File>? blobFiles;

  /// Reads the refs the app ships, so a missing picture is a lookup rather than
  /// an exception on the first frame that draws it.
  static Future<Set<String>> loadBundledRefs({AssetBundle? bundle}) async {
    final AssetBundle from = bundle ?? rootBundle;
    final AssetManifest manifest = await AssetManifest.loadFromAssetBundle(from);
    const String prefix = '${BankImageAssets.root}/';
    const String suffix = '.webp';
    return <String>{
      for (final String asset in manifest.listAssets())
        if (asset.startsWith(prefix) && asset.endsWith(suffix))
          asset.substring(prefix.length, asset.length - suffix.length),
    };
  }

  /// The refs the pack holds, read from the directory once.
  ///
  /// [has] is asked from `build`, and a `File.existsSync` per question per
  /// rebuild is a disk call in the frame path. A pack's contents are fixed once
  /// it is installed, so one listing is the whole truth for the life of this
  /// resolver; the listing is taken on the first question that needs it, not at
  /// construction, so building the resolver stays cheap.
  Set<String>? _packRefs;

  Set<String> get _refs {
    final Set<String>? known = _packRefs;
    if (known != null) {
      return known;
    }
    final Directory? root = packImageRoot;
    final Set<String> scanned = <String>{};
    if (root != null && root.existsSync()) {
      for (final FileSystemEntity entity in root.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.webp')) {
          continue;
        }
        final String path = entity.path;
        final int cut = path.lastIndexOf('.webp');
        scanned.add(path.substring(root.path.length + 1, cut));
      }
    }
    return _packRefs = scanned;
  }

  File? _packFile(String ref) {
    final Directory? root = packImageRoot;
    if (root == null || !_refs.contains(ref)) {
      return null;
    }
    return File('${root.path}/$ref.webp');
  }

  File? _blobFile(String ref) {
    final File? file = blobFiles?[ref];
    if (file == null) {
      return null;
    }
    // A map entry whose file is gone is not a picture: the store verifies on
    // write, but a file can be deleted between launches, and a resolver that
    // answered yes would put a broken image on a question instead of dropping
    // the question it cannot draw.
    return file.existsSync() ? file : null;
  }

  @override
  bool has(String ref) =>
      _blobFile(ref) != null || _packFile(ref) != null || bundledRefs.contains(ref);

  @override
  ImageProvider provider(String ref) {
    final File? blob = _blobFile(ref);
    if (blob != null) {
      return FileImage(blob);
    }
    final File? packed = _packFile(ref);
    if (packed != null) {
      return FileImage(packed);
    }
    return AssetImage(BankImageAssets.pathForRef(ref));
  }
}

/// Drops every question that has a picture the app cannot draw.
///
/// Returns the same bank when nothing is missing, so the common case costs one
/// pass over the questions and no rebuild. [dropped] counts the questions that
/// went, which the caller reports in diagnostics rather than on screen.
class BankImageAudit {
  const BankImageAudit({required this.bank, required this.dropped});

  final QuestionBank bank;
  final int dropped;

  bool get clean => dropped == 0;
}

BankImageAudit auditBankImages(QuestionBank bank, BankImages images) {
  bool drawable(Question question) {
    for (final BankImage image in question.images) {
      if (!images.has(image.path)) {
        return false;
      }
    }
    return true;
  }

  final List<Question> kept = <Question>[
    for (final Question question in bank.allQuestions)
      if (drawable(question)) question,
  ];
  final int dropped = bank.allQuestions.length - kept.length;
  if (dropped == 0) {
    return BankImageAudit(bank: bank, dropped: 0);
  }
  final List<BankCategory> categories = <BankCategory>[
    for (final BankCategory category in bank.categories)
      BankCategory(
        name: category.name,
        byTier: <Tier, List<Question>>{
          for (final Tier tier in Tier.values)
            tier: <Question>[
              for (final Question question in category.questionsIn(tier))
                if (drawable(question)) question,
            ],
        },
      ),
  ];
  return BankImageAudit(
    bank: QuestionBank(
      version: bank.version,
      categories: categories,
      allQuestions: kept,
      warnings: bank.warnings,
      origin: bank.origin,
    ),
    dropped: dropped,
  );
}
