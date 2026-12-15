import 'dart:convert';
import 'package:family_quiz/core/content/content_version.dart';
import 'package:family_quiz/core/net/secure_url.dart';

/// A content pack the app can download: one zip holding `bank.json` and the
/// `img/` tree, plus the numbers needed to prove it arrived intact.
///
/// The manifest is a small JSON file published beside the releases:
///
/// ```json
/// {
///   "version": "v450",
///   "archive": {
///     "url": "https://…/content-v450.zip",
///     "sha256": "9f2c…",
///     "bytes": 6012345
///   }
/// }
/// ```
///
/// `version` is the bank's own version string (`bank.json` carries `v501`
/// today), so the pack, the bank and the footer all say the same thing.
/// What a version may look like lives in one place: [ContentVersion].

class ContentManifest {
  const ContentManifest({required this.version, required this.archive});

  final String version;
  final ContentArchive archive;

  /// Parses a manifest. Every failure names what was wrong: a pack the app
  /// cannot describe is a pack it must not install.
  static ContentManifest parse(String json, {String origin = 'content.json'}) {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException catch (error) {
      throw ContentManifestException('$origin is not valid JSON: ${error.message}', origin: origin);
    }
    if (decoded is! Map<String, Object?>) {
      throw ContentManifestException('$origin is not an object', origin: origin);
    }
    final Object? version = decoded['version'];
    if (version is! String || version.trim().isEmpty) {
      throw ContentManifestException('$origin has no version', origin: origin);
    }
    // The version becomes a directory name under the app's support folder, and
    // that folder is deleted recursively, so it has to be a plain v<digits>.
    if (ContentVersion.tryParse(version) == null) {
      throw ContentManifestException(
        '$origin has a version that is not v<digits> or v<digits><letter>: ${version.trim()}',
        origin: origin,
      );
    }
    final Object? archive = decoded['archive'];
    if (archive is! Map<String, Object?>) {
      throw ContentManifestException('$origin has no archive object', origin: origin);
    }
    return ContentManifest(
      version: version.trim(),
      archive: ContentArchive.parse(archive, origin: origin),
    );
  }

  @override
  String toString() => 'ContentManifest($version, ${archive.bytes} bytes)';
}

/// Where the pack is and what it must hash to.
class ContentArchive {
  const ContentArchive({required this.url, required this.sha256, required this.bytes});

  final Uri url;

  /// Lowercase hex of the zip's SHA-256. Checked before anything is unpacked.
  final String sha256;

  final int bytes;

  static ContentArchive parse(Map<String, Object?> raw, {required String origin}) {
    final Object? url = raw['url'];
    if (url is! String || Uri.tryParse(url) == null) {
      throw ContentManifestException('$origin has no usable archive url', origin: origin);
    }
    final Uri parsed = Uri.parse(url);
    if (!parsed.hasScheme || parsed.host.isEmpty) {
      throw ContentManifestException('$origin archive url "$url" is not absolute', origin: origin);
    }
    if (!isSecureDownloadUrl(parsed)) {
      throw ContentManifestException('$origin archive url "$url" is not https', origin: origin);
    }
    final Object? sha = raw['sha256'];
    if (sha is! String || !RegExp(r'^[0-9a-f]{64}$').hasMatch(sha)) {
      throw ContentManifestException(
        '$origin archive sha256 is not 64 hex characters',
        origin: origin,
      );
    }
    final Object? bytes = raw['bytes'];
    if (bytes is! int || bytes <= 0) {
      throw ContentManifestException(
        '$origin archive bytes is not a positive number',
        origin: origin,
      );
    }
    return ContentArchive(url: parsed, sha256: sha, bytes: bytes);
  }

  @override
  String toString() => '$url ($bytes bytes, sha256 ${sha256.substring(0, 12)}…)';
}

/// A manifest the app cannot trust.
class ContentManifestException implements Exception {
  const ContentManifestException(this.message, {this.origin});

  final String message;
  final String? origin;

  @override
  String toString() => 'ContentManifestException(${origin ?? 'manifest'}): $message';
}
