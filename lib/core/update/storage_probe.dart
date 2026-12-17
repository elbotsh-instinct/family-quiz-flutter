import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// How much room the phone has left where the update will be written.
///
/// The downloader can stop before it fills a disk, but only if someone can tell
/// it how much room there is. `dart:io` has no `statvfs`, so the number comes
/// from Android - and until this existed the check was a seam a test filled in
/// and the app never did, which is the same as not having it.
abstract class StorageProbe {
  /// Free bytes, or null when the platform cannot say. Null means "do not
  /// block": a phone that will not answer is not a reason to refuse an update.
  Future<int?> freeBytes();
}

/// The real one: a method channel into MainActivity, which asks `StatFs` about
/// the app's own files directory.
class PlatformStorageProbe implements StorageProbe {
  const PlatformStorageProbe({this.channel = const MethodChannel('family_quiz/installer')});

  final MethodChannel channel;

  @override
  Future<int?> freeBytes() async {
    try {
      final int? answer = await channel.invokeMethod<int>('freeBytes');
      if (answer == null || answer < 0) {
        return null;
      }
      return answer;
    } on PlatformException catch (error) {
      debugPrint('update: could not read the free space (${error.code})');
      return null;
    } on MissingPluginException {
      // A test host or the web build: there is no disk to ask about, and the
      // download runs without the check rather than failing for the wrong
      // reason.
      return null;
    }
  }
}
