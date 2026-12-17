import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/bank/bank_loader.dart';
import 'package:family_quiz/core/content/content_manifest.dart';
import 'package:family_quiz/core/net/secure_url.dart';
import 'package:material_ui/material_ui.dart';

/// The most a pack may unpack to, whatever the download weighed.
const int kMaxUnpackedContentBytes = 256 * 1024 * 1024;

/// How many times its own size a pack may unpack to. Images barely compress, so
/// a real pack sits near one; a zip bomb sits in the thousands.
const int kMaxUnpackRatio = 20;

/// Fetches bytes for a pack. An interface so tests never touch the network.
abstract interface class ContentFetcher {
  /// Whole body of [url]. [onProgress] reports bytes received against the
  /// expected total when the server sends one.
  ///
  /// [maxBytes] is the size the manifest promised. The body is abandoned the
  /// moment it passes that number, so a server cannot hand over more than the
  /// download was ever meant to weigh.
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  });
}

/// The real fetcher: `dart:io`, no package, and it gives up rather than wait
/// forever.
///
/// Three limits, because a phone on a bad network is the normal case and not an
/// error: [connectTimeout] to reach the server, [idleTimeout] between two
/// chunks, and [totalTimeout] for the whole body. A server that goes quiet or
/// trickles is dropped instead of holding the download open until the app is
/// killed.
///
/// Redirects are followed by hand, up to [maxRedirects], and each hop has to
/// stay on https. `HttpClient` would follow them by itself, including a hop
/// that leaves TLS, so following by hand is the only way the url rule means
/// anything: the manifest is https, and the pack it points at has to be too.
class HttpClientContentFetcher implements ContentFetcher {
  const HttpClientContentFetcher({
    this.connectTimeout = const Duration(seconds: 20),
    this.idleTimeout = const Duration(seconds: 30),
    this.totalTimeout = const Duration(minutes: 10),
    this.maxRedirects = 5,
  });

  final Duration connectTimeout;
  final Duration idleTimeout;
  final Duration totalTimeout;
  final int maxRedirects;

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async {
    final HttpClient client = HttpClient()..connectionTimeout = connectTimeout;
    try {
      return await _download(client, url, onProgress: onProgress, maxBytes: maxBytes).timeout(
        totalTimeout,
        onTimeout: () {
          // Closing the client is what actually stops the transfer; the future
          // alone would leave the socket open.
          client.close(force: true);
          throw const ContentPackException('التحميل خد وقت أطول من المسموح، وقفناه');
        },
      );
    } on SocketException catch (error) {
      throw ContentPackException('مش قادرين نوصل للسيرفر: ${error.message}', cause: error);
    } on TimeoutException catch (error) {
      throw ContentPackException('السيرفر وقف يبعت، وقفنا التحميل', cause: error);
    } finally {
      client.close(force: true);
    }
  }

  Future<Uint8List> _download(
    HttpClient client,
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async {
    Uri target = url;
    HttpClientResponse response;
    for (int hop = 0; ; hop += 1) {
      final HttpClientRequest request = await client.getUrl(target);
      request.followRedirects = false;
      response = await request.close();
      final int code = response.statusCode;
      if (code < 300 || code >= 400) {
        if (code != HttpStatus.ok) {
          throw ContentPackException('تحميل المحتوى رجع $code من ${target.host}', status: code);
        }
        break;
      }
      final String? location = response.headers.value(HttpHeaders.locationHeader);
      if (location == null) {
        throw ContentPackException('تحويل من غير عنوان من ${target.host}');
      }
      if (hop >= maxRedirects) {
        throw const ContentPackException('تحويلات أكتر من المسموح، وقفنا التحميل');
      }
      final Uri next = target.resolve(location);
      if (!isSecureDownloadUrl(next)) {
        throw ContentPackException('التحويل بيخرج من https إلى ${next.scheme}://${next.host}');
      }
      target = next;
    }

    final int? total = response.contentLength > 0 ? response.contentLength : null;
    final BytesBuilder builder = BytesBuilder(copy: false);
    await for (final List<int> chunk in response.timeout(idleTimeout)) {
      builder.add(chunk);
      if (maxBytes != null && builder.length > maxBytes) {
        throw const ContentPackException('المحتوى أكبر من المتوقع، وقفنا التحميل');
      }
      onProgress?.call(builder.length, total);
    }
    return builder.takeBytes();
  }
}

/// A pack that was downloaded, verified and unpacked.
@immutable
class ActivePack {
  const ActivePack({required this.version, required this.directory});

  final String version;
  final Directory directory;

  File get bankFile => File('${directory.path}/bank.json');
  Directory get imageDirectory => Directory('${directory.path}/img');

  @override
  String toString() => 'ActivePack($version at ${directory.path})';
}

/// A pack that could not be installed, or a pack the app could not read.
class ContentPackException implements Exception {
  const ContentPackException(this.message, {this.status, this.cause});

  final String message;

  /// The HTTP status the server answered with, when the failure was a status.
  ///
  /// The update checker needs it: 404 means "no release published yet", which is
  /// a different thing from a network that is not there, and telling someone
  /// their connection is broken when the release is simply absent sends them to
  /// fix the wrong thing.
  final int? status;

  /// The exception underneath, when there was one.
  final Object? cause;

  @override
  String toString() => 'ContentPackException($message)';
}

/// Where downloaded content lives, and the only place that decides which pack
/// is in use.
///
/// Layout under [root]:
///
/// ```
/// active.json          {"version":"v450","archiveSha256":"9f2c…"}
/// v450/bank.json       the pack itself, complete or absent
/// v450/img/fl/ae.webp
/// v450.unpacking/      a half-unpacked pack, never read
/// v450.old/            the copy a reinstall of v450 set aside, never read
/// ```
///
/// `active.json` is written to a temporary file and renamed into place, so a
/// crash mid-write leaves the previous pointer, never half of one. Installing a
/// new pack replaces the pointer only after the new directory is complete. The
/// directory the running session started on is left alone until the next boot,
/// because the app is still reading pictures out of it; the boot that finds a
/// newer pack prunes everything else.
class ContentPackStore {
  ContentPackStore({required this.root, required this.fetcher});

  final Directory root;
  final ContentFetcher fetcher;

  static const String activeFileName = 'active.json';

  File get _activeFile => File('${root.path}/$activeFileName');

  /// The pack in use, or null when the app is running on the bundled copy.
  ///
  /// A pointer to a directory that is gone or incomplete is cleared here rather
  /// than trusted, so a deleted pack falls back to the bundle instead of
  /// crashing the first screen.
  Future<ActivePack?> active() async {
    if (!_activeFile.existsSync()) {
      return null;
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(await _activeFile.readAsString());
    } on Object {
      await _clearPointer();
      return null;
    }
    if (decoded is! Map<String, Object?>) {
      await _clearPointer();
      return null;
    }
    final Object? version = decoded['version'];
    if (version is! String || version.isEmpty) {
      await _clearPointer();
      return null;
    }
    final Directory directory = Directory('${root.path}/$version');
    final ActivePack pack = ActivePack(version: version, directory: directory);
    if (!pack.bankFile.existsSync() || !pack.imageDirectory.existsSync()) {
      await _clearPointer();
      return null;
    }
    // Boot is the one moment nothing reads another pack, so the ones this
    // session will not use are cleared here.
    try {
      await _prune(keep: version);
    } on Object catch (error) {
      debugPrint('content: could not clear old packs ($error)');
    }
    return pack;
  }

  /// Downloads, verifies and installs [manifest]'s pack, then points the app at
  /// it. Throws [ContentPackException] and leaves the previous pack in place if
  /// anything about the download is wrong.
  Future<ActivePack> install(
    ContentManifest manifest, {
    void Function(int received, int? total)? onProgress,
  }) async {
    await root.create(recursive: true);
    final Directory staging = Directory('${root.path}/${manifest.version}.unpacking');
    if (staging.existsSync()) {
      await staging.delete(recursive: true);
    }

    final Uint8List bytes = await fetcher.fetch(
      manifest.archive.url,
      onProgress: onProgress,
      maxBytes: manifest.archive.bytes,
    );
    if (bytes.length != manifest.archive.bytes) {
      throw ContentPackException(
        'المحتوى نزل ${bytes.length} بايت والمفروض ${manifest.archive.bytes}',
      );
    }
    final String digest = sha256.convert(bytes).toString();
    if (digest != manifest.archive.sha256) {
      throw ContentPackException(
        'بصمة المحتوى مش مطابقة: المتوقع ${manifest.archive.sha256.substring(0, 12)}… '
        'واللي وصل ${digest.substring(0, 12)}…',
      );
    }

    // Verified before anything is written where the app could read it.
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } on Object catch (error) {
      throw ContentPackException('الملف مش zip صالح: $error');
    }
    // A zip says how big its files are before any of them are written, and a
    // small zip can claim a huge unpacking: four mebibytes of zeros weighs a
    // few kilobytes compressed. The total is checked against both the archive's
    // own size and a ceiling before a byte reaches the disk.
    int unpacked = 0;
    for (final ArchiveFile file in archive) {
      if (!file.isFile) {
        continue;
      }
      unpacked += file.size;
      if (unpacked > bytes.length * kMaxUnpackRatio || unpacked > kMaxUnpackedContentBytes) {
        throw const ContentPackException('المحتوى أكبر من المتوقع، مش هنفكّه');
      }
    }
    await staging.create(recursive: true);
    for (final ArchiveFile file in archive) {
      if (!file.isFile) {
        continue;
      }
      final File target = _entryTarget(staging, file.name);
      await target.parent.create(recursive: true);
      await target.writeAsBytes(file.content as List<int>);
    }

    // The bank inside the pack has to be the bank the manifest named. A pack
    // that says v490 on the outside and carries v452 inside would install and
    // then disagree with its own footer, so it is refused here, before anything
    // moves where the app can read it.
    final File stagedBank = File('${staging.path}/bank.json');
    if (!stagedBank.existsSync()) {
      await staging.delete(recursive: true);
      throw const ContentPackException('المحتوى مفيش فيه bank.json');
    }
    final String inside;
    try {
      final Object? decoded = jsonDecode(await stagedBank.readAsString());
      final Object? version = decoded is Map<String, Object?> ? decoded['version'] : null;
      inside = version is String ? version.trim() : '';
    } on Object catch (error) {
      await staging.delete(recursive: true);
      throw ContentPackException('bank.json جوه المحتوى مش مفهوم: $error');
    }
    if (inside != manifest.version) {
      await staging.delete(recursive: true);
      throw ContentPackException(
        'البنك جوه المحتوى نسخته $inside والمنيفست بيقول ${manifest.version}',
      );
    }
    // The version is not proof the bank is readable. A pack that parses on the
    // release machine and not here would leave the app with no bank at all
    // after it was made active, so it is parsed once, here, while the old pack
    // is still the one in use.
    try {
      BankLoader.parse(await stagedBank.readAsString(), origin: 'pack ${manifest.version}');
    } on Object catch (error) {
      await staging.delete(recursive: true);
      throw ContentPackException('البنك جوه المحتوى مش مقروء: $error');
    }

    final Directory destination = Directory('${root.path}/${manifest.version}');
    if (destination.existsSync()) {
      // The running session may still be reading pictures out of this exact
      // path, so it is moved aside rather than deleted. The next boot clears it.
      final Directory aside = Directory('${destination.path}.old');
      if (aside.existsSync()) {
        await aside.delete(recursive: true);
      }
      await destination.rename(aside.path);
    }
    await staging.rename(destination.path);

    final ActivePack pack = ActivePack(version: manifest.version, directory: destination);

    // Renamed into place, so the pointer is always one whole file.
    final File pointerTemp = File('${_activeFile.path}.tmp');
    await pointerTemp.writeAsString(
      jsonEncode(<String, Object?>{'version': manifest.version, 'archiveSha256': digest}),
      flush: true,
    );
    await pointerTemp.rename(_activeFile.path);
    return pack;
  }

  /// Deletes every pack except [keep], plus any leftover temporary pointer.
  ///
  /// Called at boot, after the active pack has been resolved: that is the first
  /// moment in the process where nothing is reading another pack's files. An
  /// install during the session leaves the previous directory alone on purpose.
  Future<void> _prune({required String keep}) async {
    if (!root.existsSync()) {
      return;
    }
    for (final FileSystemEntity entity in root.listSync()) {
      final String name = entity.uri.pathSegments.lastWhere((String s) => s.isNotEmpty);
      if (entity is Directory && name == keep) {
        continue;
      }
      if (entity is Directory) {
        await entity.delete(recursive: true);
      } else if (name.endsWith('.tmp')) {
        await entity.delete();
      }
    }
  }

  /// Drops the pointer to the active pack without touching the pack itself, so
  /// the app goes back to the bundle. Used when a pack that installed cleanly
  /// turns out to be unreadable at boot.
  Future<void> discardActive() => _clearPointer();

  Future<void> _clearPointer() async {
    if (_activeFile.existsSync()) {
      await _activeFile.delete();
    }
  }
  /// The file a zip entry names inside [root], or an exception when the name
  /// would land anywhere else.
  ///
  /// An entry name is text the pack's author chose, so it is treated as a path
  /// that has to stay inside the staging directory rather than as a string that
  /// must not contain a particular pair of characters: `a..b.webp` is a name a
  /// pack may legitimately use, and `..\..\x` is not, whatever separator the
  /// reader happens to run on.
  File _entryTarget(Directory root, String name) {
    final bool absolute = name.startsWith('/') || name.startsWith(r'\');
    final bool windowsDrive = RegExp(r'^[A-Za-z]:').hasMatch(name);
    final bool windowsSeparator = name.contains(r'\');
    final List<String> segments = name.split('/');
    final bool climbs = segments.any((String part) => part == '..' || part == '.');
    if (name.isEmpty || absolute || windowsDrive || windowsSeparator || climbs) {
      throw ContentPackException('مسار مرفوض جوه المحتوى: $name');
    }
    final String prefix = root.path.endsWith('/') ? root.path : '${root.path}/';
    final File target = File('$prefix$name');
    if (!target.path.startsWith(prefix)) {
      throw ContentPackException('مسار مرفوض جوه المحتوى: $name');
    }
    return target;
  }

}
