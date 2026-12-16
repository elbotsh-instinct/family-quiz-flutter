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
///   "version": "0.1.3",
///   "apks": {
///     "arm64-v8a":   {"url": "…", "sha256": "…", "bytes": 24991045},
///     "armeabi-v7a": {"url": "…", "sha256": "…", "bytes": 22724717},
///     "x86_64":      {"url": "…", "sha256": "…", "bytes": 26294117},
///     "universal":   {"url": "…", "sha256": "…", "bytes": 58045528}
///   }
/// }
/// ```
@immutable
class UpdateManifest {
  const UpdateManifest({required this.version, required this.apks, this.build});

  final AppVersion version;
  final Map<String, UpdateAsset> apks;

  /// The APK's versionCode, when the manifest carries one.
  ///
  /// Android orders installs by versionCode and refuses a lower one with "App
  /// not installed", the same message it uses for a signature clash. The updater
  /// used to order by version name alone, so it offered 0.2.0+22 over an
  /// installed 0.1.22+23 - a real update the phone would never accept. The
  /// manifest carries the number now so both orderings can be asked.
  final int? build;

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
    final Object? build = decoded['build'];
    final int? buildNumber = build is int && build >= 0 ? build : null;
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
