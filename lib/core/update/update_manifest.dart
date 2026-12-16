import 'dart:convert';

import 'package:family_quiz/core/net/secure_url.dart';
import 'package:family_quiz/core/update/abi_web.dart'
    if (dart.library.ffi) 'package:family_quiz/core/update/abi_native.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:material_ui/material_ui.dart';

/// One downloadable APK: where it is, what it must hash to, how big it is.
@immutable
class UpdateAsset {
  const UpdateAsset({required this.url, required this.sha256, required this.bytes});

  final Uri url;
  final String sha256;
  final int bytes;

  static UpdateAsset parse(Object? raw, {required String where}) {
    if (raw is! Map) {
      throw UpdateManifestException('$where is not an object');
    }
    final Object? url = raw['url'];
    if (url is! String) {
      throw UpdateManifestException('$where has no url');
    }
    final Uri parsed = Uri.parse(url);
    if (!parsed.hasScheme || parsed.host.isEmpty) {
      throw UpdateManifestException('$where url "$url" is not absolute');
    }
    if (!isSecureDownloadUrl(parsed)) {
      throw UpdateManifestException('$where url "$url" is not https');
    }
    final Object? sha = raw['sha256'];
    if (sha is! String || !RegExp(r'^[0-9a-f]{64}$').hasMatch(sha)) {
      throw UpdateManifestException('$where sha256 is not 64 hex characters');
    }
    final Object? bytes = raw['bytes'];
    if (bytes is! int || bytes <= 0) {
      throw UpdateManifestException('$where bytes is not a positive number');
    }
    return UpdateAsset(url: parsed, sha256: sha, bytes: bytes);
  }
}

/// What the app is offered, per architecture, plus the universal fallback.
///
/// ```json
/// {
///   "version": "0.2.1",
///   "build": 25,
///   "publishedAt": "2026-12-20T18:04:00Z",
///   "notes": "شاشة تحديثات جديدة، وإصلاح التحميل اللي كان بيقف",
///   "apks": {
///     "arm64-v8a":   {"url": "…", "sha256": "…", "bytes": 24991045},
///     "armeabi-v7a": {"url": "…", "sha256": "…", "bytes": 22724717},
///     "x86_64":      {"url": "…", "sha256": "…", "bytes": 26294117},
///     "universal":   {"url": "…", "sha256": "…", "bytes": 58045528}
///   }
/// }
/// ```
///
/// `build` is the Android `versionCode`, and it is not decoration: a name can go
/// up while the code goes down, and Android answers that pair with
/// INSTALL_FAILED_VERSION_DOWNGRADE after the whole APK has been downloaded. The
/// comparison is `(version, build)`, never the name alone.
@immutable
class UpdateManifest {
  const UpdateManifest({
    required this.version,
    required this.build,
    required this.apks,
    this.publishedAt,
    this.notes,
    this.hasBuild = true,
  });

  final AppVersion version;

  /// The Android `versionCode` this release was built with.
  final int build;

  final Map<String, UpdateAsset> apks;

  /// When the release was published, when the manifest says so.
  final DateTime? publishedAt;

  /// What is new, in the release's own words. Shown in the update panel.
  final String? notes;

  /// False when the manifest carried no `build` at all. Kept so a diagnostic can
  /// say why an offer was refused instead of guessing, and so a manifest written
  /// before this field existed still parses.
  final bool hasBuild;

  static const String universal = 'universal';

  /// The APK for [abi], falling back to the universal build rather than
  /// guessing: an APK for the wrong architecture installs and then fails.
  UpdateAsset? assetFor(String? abi) {
    if (abi != null) {
      final UpdateAsset? exact = apks[abi];
      if (exact != null) {
        return exact;
      }
    }
    return apks[universal];
  }

  /// Whether this manifest is a build the phone does not have yet.
  ///
  /// The build number is the authority, because it is what Android checks.
  ///
  /// Android refuses an APK whose `versionCode` is not greater than the installed
  /// one, whatever its name says: INSTALL_FAILED_VERSION_DOWNGRADE arrives after
  /// the whole download. So a manifest is an update when its build is greater,
  /// and a manifest whose build is older or equal is refused here, before a byte
  /// is fetched - even when its name is newer, which is the pair that cost a
  /// 24 MB download that could never install.
  ///
  /// A manifest with no `build` at all can only be compared by name. That is the
  /// old format; the release pipeline always writes a build now, and a name-only
  /// manifest is accepted only because refusing it outright would strand the
  /// first update after this change.
  bool isNewerThan({required AppVersion current, required int currentBuild}) {
    if (hasBuild) {
      return build > currentBuild;
    }
    return version.compareTo(current) > 0;
  }

  static UpdateManifest parse(String json, {String origin = 'update.json'}) {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException catch (error) {
      throw UpdateManifestException('$origin is not valid JSON: ${error.message}', origin: origin);
    }
    if (decoded is! Map<String, Object?>) {
      throw UpdateManifestException('$origin is not an object', origin: origin);
    }
    final Object? version = decoded['version'];
    if (version is! String) {
      throw UpdateManifestException('$origin has no version', origin: origin);
    }
    final AppVersion parsed;
    try {
      parsed = AppVersion.parse(version);
    } on FormatException {
      throw UpdateManifestException('$origin version "$version" is not X.Y.Z', origin: origin);
    }
    // A build that is present but unreadable is a broken manifest, not a zero:
    // silently reading "22a" as 0 would make the next real release look newer
    // than it is.
    final Object? build = decoded['build'];
    int buildNumber = 0;
    bool hasBuild = false;
    if (build != null) {
      if (build is! int || build < 0) {
        throw UpdateManifestException('$origin build is not a whole number', origin: origin);
      }
      buildNumber = build;
      hasBuild = true;
    }
    final Object? published = decoded['publishedAt'];
    DateTime? publishedAt;
    if (published is String) {
      publishedAt = DateTime.tryParse(published)?.toUtc();
    }
    final Object? notes = decoded['notes'];
    final String? trimmedNotes = notes is String && notes.trim().isNotEmpty
        ? notes.trim()
        : null;
    final Object? apks = decoded['apks'];
    if (apks is! Map<String, Object?>) {
      throw UpdateManifestException('$origin has no apks object', origin: origin);
    }
    if (apks.isEmpty) {
      throw UpdateManifestException('$origin lists no APKs', origin: origin);
    }
    return UpdateManifest(
      version: parsed,
      build: buildNumber,
      hasBuild: hasBuild,
      publishedAt: publishedAt,
      notes: trimmedNotes,
      apks: <String, UpdateAsset>{
        for (final MapEntry<String, Object?> entry in apks.entries)
          entry.key: UpdateAsset.parse(entry.value, where: '$origin apks.${entry.key}'),
      },
    );
  }
}

/// A manifest the app cannot trust.
class UpdateManifestException implements Exception {
  const UpdateManifestException(this.message, {this.origin});

  final String message;
  final String? origin;

  @override
  String toString() => 'UpdateManifestException(${origin ?? 'update'}): $message';
}

/// The ABI of the phone the app is running on, as the release names them.
///
/// The answer comes from `nativeAbiName`, which is compiled in twice: the real
/// `dart:ffi` one on a device, and a null one on the web, where `dart:ffi` does
/// not exist and there is no APK to install.
String? currentAbiName() => nativeAbiName();
