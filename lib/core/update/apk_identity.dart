import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// What Android says a package file is.
///
/// The SHA-256 in the manifest proves the bytes are the ones the release
/// described. It says nothing about who built them: a replaced release asset
/// with a fresh hash passes every check the app can do in Dart. This is the part
/// only the platform can answer - package id, versionCode, and the signing
/// certificate - and it is asked before the file is handed to the installer.
@immutable
class ApkIdentity {
  const ApkIdentity({
    required this.packageName,
    required this.versionCode,
    required this.signatureSha256,
    this.ownSignatureSha256,
  });

  /// The package id inside the APK, e.g. `com.elbotsh.family_quiz`.
  final String packageName;

  /// The APK's `versionCode`.
  final int versionCode;

  /// SHA-256 of the APK's signing certificate, lowercase hex.
  final String signatureSha256;

  /// SHA-256 of the certificate this app is installed with, when the platform
  /// could tell. Equal certificates are the only case Android will install over.
  final String? ownSignatureSha256;

  /// Whether this file is a build of this app, signed by the key that signed the
  /// copy on the phone.
  bool get isThisApp =>
      ownSignatureSha256 == null ? true : signatureSha256 == ownSignatureSha256;

  static ApkIdentity? fromChannel(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final Object? packageName = raw['packageName'];
    final Object? versionCode = raw['versionCode'];
    final Object? signature = raw['signatureSha256'];
    if (packageName is! String || versionCode is! int || signature is! String) {
      return null;
    }
    final Object? own = raw['ownSignatureSha256'];
    return ApkIdentity(
      packageName: packageName,
      versionCode: versionCode,
      signatureSha256: signature,
      ownSignatureSha256: own is String ? own : null,
    );
  }
}

/// Reads a package file's identity, and answers whether this app may install
/// packages at all.
///
/// An interface so a test can stand in for the platform, and so the controller
/// never talks to a channel directly.
abstract class ApkVerifier {
  /// Null when the file is not a readable Android package.
  Future<ApkIdentity?> inspect(File apk);

  /// Whether the "install unknown apps" allowance is on for this app.
  Future<bool> canInstall();
}

/// The real one: a method channel into MainActivity, which owns PackageManager.
class PlatformApkVerifier implements ApkVerifier {
  const PlatformApkVerifier({this.channel = const MethodChannel('family_quiz/installer')});

  final MethodChannel channel;

  @override
  Future<ApkIdentity?> inspect(File apk) async {
    try {
      final Object? answer = await channel.invokeMethod<Object?>('verify', <String, Object?>{
        'path': apk.path,
      });
      return ApkIdentity.fromChannel(answer);
    } on PlatformException catch (error) {
      debugPrint('update: could not read the package identity (${error.code})');
      return null;
    } on MissingPluginException {
      // A build without the native side (a test host, the web): there is no
      // identity to check, and refusing every install would be worse.
      return null;
    }
  }

  @override
  Future<bool> canInstall() async {
    try {
      return await channel.invokeMethod<bool>('canInstall') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return true;
    }
  }
}
