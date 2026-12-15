import 'dart:convert';

import 'package:family_quiz/core/content/content_manifest.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:material_ui/material_ui.dart';

/// What the content check found.
@immutable
sealed class ContentCheck {
  const ContentCheck();
}

/// The bank the app is playing is the newest one published.
class ContentUpToDate extends ContentCheck {
  const ContentUpToDate({required this.current, required this.latest});

  final String current;
  final String latest;
}

/// A newer pack exists.
class ContentAvailable extends ContentCheck {
  const ContentAvailable({required this.current, required this.manifest});

  final String current;
  final ContentManifest manifest;
}

/// The check did not complete. Kept apart from [ContentUpToDate] for the same
/// reason the app update check does it: "cannot reach the content server" is
/// not "you are current".
class ContentCheckFailed extends ContentCheck {
  const ContentCheckFailed(this.reason, {this.detail});

  /// What the person reads.
  final String reason;

  /// The technical cause, for tests and logs, never shown.
  final String? detail;
}

/// Compares bank versions like `v451` by their trailing number.
///
/// Numeric, because `v451` and `v99` are the case that string comparison gets
/// backwards. A version with no number in it is not guessed at: it fails the
/// check rather than being read as newer or older than it is.
int? bankVersionNumber(String version) {
  final RegExpMatch? match = RegExp(r'(\d+)\s*$').firstMatch(version.trim());
  return match == null ? null : int.tryParse(match.group(1)!);
}

/// Asks the content site for the newest pack and decides whether it is newer
/// than the bank this app is playing.
class ContentChecker {
  const ContentChecker({
    required this.fetcher,
    required this.manifestUrl,
    required this.currentVersion,
  });

  final ContentFetcher fetcher;
  final Uri manifestUrl;

  /// The version of the bank currently loaded, from `bank.json` itself.
  final String currentVersion;

  Future<ContentCheck> check() async {
    final int? current = bankVersionNumber(currentVersion);
    if (current == null) {
      return ContentCheckFailed('نسخة البنك اللي شغالة مش مفهومة: $currentVersion');
    }
    final List<int> bytes;
    try {
      bytes = await fetcher.fetch(manifestUrl);
    } on Object catch (error) {
      return ContentCheckFailed('الشبكة قطعت', detail: '$error');
    }
    final ContentManifest manifest;
    try {
      manifest = ContentManifest.parse(utf8.decode(bytes), origin: manifestUrl.toString());
    } on Object catch (error) {
      return ContentCheckFailed('ملف المحتوى مش مفهوم', detail: '$error');
    }
    final int? latest = bankVersionNumber(manifest.version);
    if (latest == null) {
      return ContentCheckFailed('نسخة المحتوى المنشورة مش مفهومة: ${manifest.version}');
    }
    if (latest <= current) {
      // Equal or older: never a downgrade, and never a re-download of what is
      // already on the phone.
      return ContentUpToDate(current: currentVersion, latest: manifest.version);
    }
    return ContentAvailable(current: currentVersion, manifest: manifest);
  }
}
