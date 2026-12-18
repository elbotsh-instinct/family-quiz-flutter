import 'dart:convert';

import 'package:family_quiz/core/content/content_manifest.dart';
import 'package:family_quiz/core/content/content_version.dart';
import 'package:family_quiz/core/net/secure_url.dart';
import 'package:material_ui/material_ui.dart';

/// The index of a split content publish: one entry per category, each with the
/// hash of the file that holds it.
///
/// Published beside the zip as `content-v2.json`:
///
/// ```json
/// {
///   "format": 2,
///   "version": "v547",
///   "imageBase": "img",
///   "categories": [
///     {"id": "c01", "name": "دين", "version": "v547",
///      "bytes": 89824, "sha256": "7169…", "url": "q/c01.json"}
///   ]
/// }
/// ```
///
/// The point of the split is that a client can tell, from this file alone, which
/// categories it already holds: a category whose `sha256` matches what is on the
/// phone is not fetched, and neither is a picture whose own hash is already in
/// the blob store. On 17 December two publishes moved 10.7 MB each to change
/// three categories and no pictures at all.
@immutable
class IncrementalManifest {
  const IncrementalManifest({
    required this.version,
    required this.categories,
    required this.imageBase,
  });

  /// The bank version this publish was built from, e.g. `v547`.
  final String version;

  /// In the bank's own order, which is the order the game draws them in.
  final List<IncrementalCategoryRef> categories;

  /// Directory the pictures live under, relative to this manifest's own url.
  final String imageBase;

  /// Parses an index. A file the app cannot describe is a file it must not act
  /// on, so every failure names what was wrong.
  static IncrementalManifest parse(String json, {required Uri origin}) {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException catch (error) {
      throw ContentManifestException(
        '$origin is not valid JSON: ${error.message}',
        origin: '$origin',
      );
    }
    if (decoded is! Map<String, Object?>) {
      throw ContentManifestException('$origin is not an object', origin: '$origin');
    }
    final Object? format = decoded['format'];
    if (format != 2) {
      // Refusing another format rather than guessing: this parser reads one
      // shape, and a v3 index read by v2 rules would be a quiet misread.
      throw ContentManifestException('$origin is not format 2: $format', origin: '$origin');
    }
    final Object? version = decoded['version'];
    if (version is! String || ContentVersion.tryParse(version) == null) {
      throw ContentManifestException('$origin has no usable version: $version', origin: '$origin');
    }
    final Object? rawCategories = decoded['categories'];
    if (rawCategories is! List || rawCategories.isEmpty) {
      throw ContentManifestException('$origin has no categories', origin: '$origin');
    }
    final List<IncrementalCategoryRef> categories = <IncrementalCategoryRef>[];
    final Set<String> seen = <String>{};
    for (final Object? raw in rawCategories) {
      if (raw is! Map<String, Object?>) {
        throw ContentManifestException(
          '$origin has a category that is not an object',
          origin: '$origin',
        );
      }
      final IncrementalCategoryRef entry = IncrementalCategoryRef.parse(raw, origin: origin);
      if (!seen.add(entry.id)) {
        throw ContentManifestException('$origin lists ${entry.id} twice', origin: '$origin');
      }
      categories.add(entry);
    }
    final Object? imageBase = decoded['imageBase'];
    return IncrementalManifest(
      version: version.trim(),
      categories: List<IncrementalCategoryRef>.unmodifiable(categories),
      imageBase: imageBase is String && imageBase.isNotEmpty ? imageBase : 'img',
    );
  }

  /// Where a picture with [sha256] and [ext] lives, resolved against the index.
  Uri imageUrl(Uri origin, String sha256, String ext) => origin.resolve('$imageBase/$sha256.$ext');

  @override
  String toString() => 'IncrementalManifest($version, ${categories.length} categories)';
}

/// One category in the index: what it is called, what it hashes to, where it is.
@immutable
class IncrementalCategoryRef {
  const IncrementalCategoryRef({
    required this.id,
    required this.name,
    required this.version,
    required this.bytes,
    required this.sha256,
    required this.url,
  });

  /// `c01`, `c02`… from the bank's order. The bank has no category ids of its
  /// own, so the publisher numbers them and carries the name alongside.
  final String id;

  final String name;
  final String version;
  final int bytes;
  final String sha256;
  final Uri url;

  static IncrementalCategoryRef parse(Map<String, Object?> raw, {required Uri origin}) {
    String text(String key) {
      final Object? value = raw[key];
      if (value is! String || value.trim().isEmpty) {
        throw ContentManifestException('$origin has a category with no $key', origin: '$origin');
      }
      return value.trim();
    }

    final String id = text('id');
    final Object? bytes = raw['bytes'];
    if (bytes is! int || bytes <= 0) {
      throw ContentManifestException('$origin $id has no usable bytes', origin: '$origin');
    }
    final Object? sha = raw['sha256'];
    if (sha is! String || !RegExp(r'^[0-9a-f]{64}$').hasMatch(sha)) {
      throw ContentManifestException(
        '$origin $id sha256 is not 64 hex characters',
        origin: '$origin',
      );
    }
    final Uri url = origin.resolve(text('url'));
    if (!isSecureDownloadUrl(url)) {
      throw ContentManifestException('$origin $id url is not https: $url', origin: '$origin');
    }
    return IncrementalCategoryRef(
      id: id,
      name: text('name'),
      version: text('version'),
      bytes: bytes,
      sha256: sha,
      url: url,
    );
  }

  @override
  String toString() => 'IncrementalCategoryRef($id $name $sha256)';
}

/// One category file: the questions, and the hash of every picture they need.
///
/// The questions are kept as decoded JSON, not as parsed question objects,
/// because the merge
/// is a JSON operation: the bank loader parses the merged result exactly as it
/// parses `bank.json` today, so the question format does not change and nothing
/// downstream can tell a split bank from a whole one.
@immutable
class IncrementalCategory {
  const IncrementalCategory({
    required this.id,
    required this.name,
    required this.version,
    required this.images,
    required this.body,
  });

  final String id;
  final String name;

  /// The publish that wrote this file, when it says so. The hash is the
  /// identity; the version is for saying what the phone holds.
  final String version;

  /// ref (`rb/snow_0`) to the picture's hash, extension and size.
  final Map<String, IncrementalImage> images;

  /// The three tiers, exactly as they will be written into the merged bank.
  final Map<String, List<Object?>> body;

  static IncrementalCategory parse(String json, {required Uri origin}) {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException catch (error) {
      throw ContentManifestException(
        '$origin is not valid JSON: ${error.message}',
        origin: '$origin',
      );
    }
    if (decoded is! Map<String, Object?>) {
      throw ContentManifestException('$origin is not an object', origin: '$origin');
    }
    // Captured by the closures below, so it is a new local rather than the
    // promoted variable: promotion does not survive capture.
    final Map<String, Object?> map = decoded;
    String text(String key) {
      final Object? value = map[key];
      if (value is! String || value.trim().isEmpty) {
        throw ContentManifestException('$origin has no $key', origin: '$origin');
      }
      return value.trim();
    }

    final Map<String, IncrementalImage> images = <String, IncrementalImage>{};
    final Object? rawImages = map['images'];
    if (rawImages is Map<String, Object?>) {
      for (final MapEntry<String, Object?> entry in rawImages.entries) {
        final Object? value = entry.value;
        if (value is! Map<String, Object?>) {
          throw ContentManifestException(
            '$origin image ${entry.key} is not an object',
            origin: '$origin',
          );
        }
        // A ref the publisher could not find on disk travels as `missing: true`
        // instead of being dropped, so the client can say how many questions it
        // had to leave out rather than silently showing fewer.
        if (value['missing'] == true) {
          images[entry.key] = const IncrementalImage.missing();
          continue;
        }
        images[entry.key] = IncrementalImage.parse(value, origin: '$origin image ${entry.key}');
      }
    }
    final Map<String, List<Object?>> body = <String, List<Object?>>{};
    for (final String tier in const <String>['easy', 'medium', 'hard']) {
      final Object? rows = map[tier];
      body[tier] = rows is List ? List<Object?>.from(rows) : <Object?>[];
    }
    final Object? fileVersion = map['version'];
    return IncrementalCategory(
      id: text('id'),
      name: text('name'),
      version: fileVersion is String ? fileVersion.trim() : '',
      images: Map<String, IncrementalImage>.unmodifiable(images),
      body: Map<String, List<Object?>>.unmodifiable(body),
    );
  }
}

/// A picture as the category file describes it: named by its own hash.
@immutable
class IncrementalImage {
  const IncrementalImage({required this.sha256, required this.ext, required this.bytes});

  const IncrementalImage.missing() : sha256 = '', ext = '', bytes = 0;

  final String sha256;
  final String ext;
  final int bytes;

  bool get isMissing => sha256.isEmpty;

  static IncrementalImage parse(Map<String, Object?> raw, {required String origin}) {
    final Object? sha = raw['sha256'];
    if (sha is! String || !RegExp(r'^[0-9a-f]{64}$').hasMatch(sha)) {
      throw ContentManifestException('$origin sha256 is not 64 hex characters', origin: origin);
    }
    final Object? ext = raw['ext'];
    if (ext is! String || !RegExp(r'^[a-z0-9]{1,5}$').hasMatch(ext)) {
      throw ContentManifestException('$origin has no usable extension', origin: origin);
    }
    final Object? bytes = raw['bytes'];
    if (bytes is! int || bytes <= 0) {
      throw ContentManifestException('$origin has no usable bytes', origin: origin);
    }
    return IncrementalImage(sha256: sha, ext: ext, bytes: bytes);
  }

  @override
  String toString() => 'IncrementalImage($sha256.$ext, $bytes bytes)';
}
