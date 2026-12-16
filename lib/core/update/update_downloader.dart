import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/net/secure_url.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:material_ui/material_ui.dart';

/// Opens a byte stream for [url]. The one thing a test has to fake.
typedef ApkStreamOpener = Stream<List<int>> Function(Uri url);

/// What a ranged request came back with.
///
/// `honoured` is whether the server sent 206 and the tail from the byte we
/// asked for. A server that ignores the range answers 200 with the whole file,
/// which is not an error: the download starts again from zero, and the caller
/// throws away the partial it was holding.
/// The first byte position in a `Content-Range: bytes <start>-<end>/<total>`
/// header, or null when it is missing or unreadable.
int? _rangeStart(String? value) {
  if (value == null) {
    return null;
  }
  final RegExpMatch? m = RegExp(r'bytes\s+(\d+)-').firstMatch(value);
  return m == null ? null : int.tryParse(m.group(1)!);
}

class ApkRangeResponse {
  const ApkRangeResponse({required this.honoured, required this.bytes});

  final bool honoured;
  final Stream<List<int>> bytes;
}

/// Asks for the file from byte [from]. Null on a downloader means resume is
/// not available, which is what a test with a plain stream gets.
typedef ApkRangeOpener = Future<ApkRangeResponse> Function(Uri url, int from);

/// One step of a download, in the order a person sees it.
@immutable
sealed class UpdateDownload {
  const UpdateDownload();

  /// Arabic line for the screen.
  String get message;
}

/// Bytes arriving. [total] is null when the server did not say how many.
class UpdateDownloadProgress extends UpdateDownload {
  const UpdateDownloadProgress({
    required this.received,
    required this.total,
    this.restarted = false,
  });

  final int received;
  final int? total;

  /// The server refused to continue from the bytes already on disk and is
  /// sending the whole file again. It is said out loud rather than hidden: a
  /// download that starts at zero with no explanation is the old behaviour, and
  /// the person pressing the button cannot tell the two apart.
  final bool restarted;

  double? get fraction => total == null || total == 0 ? null : received / total!;

  @override
  String get message => total == null
      ? 'بننزّل التحديث · ${_mb(received)} ميجا'
      : 'بننزّل التحديث · ${_mb(received)} من ${_mb(total!)} ميجا';
}

/// The last byte arrived and the file is being proven.
///
/// Its own state because a progress bar sitting at 100% while the hash is
/// checked reads as finished, and then nothing happens for a moment - which
/// looks like a hang. This is the line that fills that moment.
class UpdateDownloadVerifying extends UpdateDownload {
  const UpdateDownloadVerifying();

  @override
  String get message => 'بنتأكد من الملف…';
}

/// The file is on disk, whole, and its hash matches the manifest. Nothing has
/// been installed: that step needs the phone and a platform channel.
class UpdateReadyToInstall extends UpdateDownload {
  const UpdateReadyToInstall({required this.file, required this.version});

  final File file;
  final AppVersion version;

  @override
  String get message => 'التحديث $version جاهز للتركيب';
}

/// The download did not produce a file that can be installed.
///
/// [corrupt] separates "the file arrived wrong" from "we never got it": they
/// send a person to different places, and telling someone their network failed
/// when the file was corrupt wastes the one thing they have.
class UpdateDownloadFailed extends UpdateDownload {
  const UpdateDownloadFailed(this.reason, {this.corrupt = false});

  /// The technical cause, for tests and logs. It is often an English exception
  /// from dart:io and it is never shown: a person reading the row gets one of
  /// the two Arabic lines below, and both are true.
  final String reason;

  final bool corrupt;

  @override
  String get message => corrupt ? 'الملف اللي نزل مش سليم' : 'التحميل وقف في النص، جرّب تاني';
}

String _mb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

/// Downloads an APK, proves it, and stops at "ready to install".
///
/// The hash is computed as the bytes arrive, so a wrong file never stays on disk
/// where an installer could pick it up, and a corrupt transfer is retried once
/// before it is reported: one bad transfer on a phone is common, two is not.
class UpdateDownloader {
  const UpdateDownloader({
    required this.directory,
    required this.open,
    this.openFrom,
    this.attempts = 2,
  });

  /// Where the APK is written, resolved when a download starts: the app's own
  /// directory comes from a plugin and is not available at construction time.
  final Future<Directory> Function() directory;

  final ApkStreamOpener open;

  /// The ranged opener. When it is there, a download that was cut short
  /// continues where it stopped instead of starting over: a 71 MB file over a
  /// phone connection is the difference between an update that finishes and one
  /// that never does.
  final ApkRangeOpener? openFrom;

  /// One try plus one retry, for a corrupt transfer.
  final int attempts;

  /// The real opener: `dart:io`, no package, and it refuses a non-200.
  ///
  /// The updater is the one thing a person depends on: one download, then the
  /// app works online again. So it does not wait forever. [idleTimeout] is the
  /// longest silence between two chunks and [totalTimeout] the longest the whole
  /// body may take; a server that goes quiet or trickles is dropped, and the
  /// socket is closed with it rather than left open behind an abandoned future.
  ///
  /// Redirects are followed by hand, up to [maxRedirects], and every hop has to
  /// stay on https. `HttpClient` would follow them itself, including a hop that
  /// leaves TLS, which would let a plain http server hand over an APK.
  static ApkStreamOpener httpOpener({
    Duration connectTimeout = const Duration(seconds: 20),
    Duration idleTimeout = const Duration(seconds: 30),
    Duration totalTimeout = const Duration(minutes: 10),
    int maxRedirects = 5,
  }) {
    return (Uri url) {
      final StreamController<List<int>> controller = StreamController<List<int>>();
      final HttpClient client = HttpClient()..connectionTimeout = connectTimeout;
      final Timer deadline = Timer(totalTimeout, () {
        client.close(force: true);
        if (!controller.isClosed) {
          controller.addError(
            TimeoutException('التحديث خد وقت أطول من المسموح', totalTimeout),
          );
          unawaited(controller.close());
        }
      });
      unawaited(() async {
        try {
          Uri target = url;
          HttpClientResponse response;
          for (int hop = 0; ; hop += 1) {
            final HttpClientRequest request = await client.getUrl(target);
            request.followRedirects = false;
            response = await request.close();
            final int code = response.statusCode;
            if (code < 300 || code >= 400) {
              if (code != HttpStatus.ok) {
                throw HttpException('HTTP $code', uri: target);
              }
              break;
            }
            final String? location = response.headers.value(HttpHeaders.locationHeader);
            if (location == null) {
              throw HttpException('redirect without a location', uri: target);
            }
            if (hop >= maxRedirects) {
              throw HttpException('too many redirects', uri: target);
            }
            final Uri next = target.resolve(location);
            if (!isSecureDownloadUrl(next)) {
              throw HttpException('redirect leaves https: ${next.host}', uri: next);
            }
            target = next;
          }
          await for (final List<int> chunk in response.timeout(idleTimeout)) {
            controller.add(chunk);
          }
        } on Object catch (error, stack) {
          if (!controller.isClosed) {
            controller.addError(error, stack);
          }
        } finally {
          deadline.cancel();
          client.close(force: true);
          if (!controller.isClosed) {
            await controller.close();
          }
        }
      }());
      return controller.stream;
    };
  }

  /// The real ranged opener: same redirect and https rules as [httpOpener],
  /// plus `Range: bytes=<from>-`.
  ///
  /// It reports whether the server honoured the range, because that decides
  /// what the downloader does with the bytes already on disk: continue from
  /// them, or replace them. A server that answers 200 to a range request is not
  /// an error, it just means this one cannot resume.
  static ApkRangeOpener httpOpenerFrom({
    Duration connectTimeout = const Duration(seconds: 20),
    Duration idleTimeout = const Duration(seconds: 30),
    Duration totalTimeout = const Duration(minutes: 10),
    int maxRedirects = 5,
  }) {
    return (Uri url, int from) async {
      final HttpClient client = HttpClient()..connectionTimeout = connectTimeout;
      final List<Timer> timers = <Timer>[];
      void stop() {
        for (final Timer timer in timers) {
          timer.cancel();
        }
        client.close(force: true);
      }

      try {
        Uri target = url;
        HttpClientResponse response;
        bool honoured = false;
        for (int hop = 0; ; hop += 1) {
          final HttpClientRequest request = await client.getUrl(target);
          request.followRedirects = false;
          if (from > 0) {
            request.headers.set(HttpHeaders.rangeHeader, 'bytes=$from-');
          }
          response = await request.close();
          final int code = response.statusCode;
          if (code < 300 || code >= 400) {
            if (code == HttpStatus.partialContent) {
              // 206 alone is not proof the server resumed where we asked. The
              // Content-Range says where the body starts, and appending a body
              // that starts anywhere else is only caught later by the hash -
              // which then reports a corrupt download for what was really a
              // mismatched range.
              final String? range = response.headers.value(HttpHeaders.contentRangeHeader);
              final int? startsAt = _rangeStart(range);
              honoured = startsAt == from;
              break;
            }
            if (code == HttpStatus.ok) {
              honoured = false;
              break;
            }
            throw HttpException('HTTP $code', uri: target);
          }
          final String? location = response.headers.value(HttpHeaders.locationHeader);
          if (location == null) {
            throw HttpException('redirect without a location', uri: target);
          }
          if (hop >= maxRedirects) {
            throw HttpException('too many redirects', uri: target);
          }
          final Uri next = target.resolve(location);
          if (!isSecureDownloadUrl(next)) {
            throw HttpException('redirect leaves https: ${next.host}', uri: next);
          }
          target = next;
        }
        timers.add(Timer(totalTimeout, stop));
        final Stream<List<int>> body = response.timeout(idleTimeout).transform(
          StreamTransformer<List<int>, List<int>>.fromHandlers(
            handleData: (List<int> chunk, EventSink<List<int>> sink) => sink.add(chunk),
            handleError: (Object error, StackTrace stack, EventSink<List<int>> sink) {
              stop();
              sink.addError(error, stack);
            },
            handleDone: (EventSink<List<int>> sink) {
              stop();
              sink.close();
            },
          ),
        );
        return ApkRangeResponse(honoured: honoured, bytes: body);
      } on Object {
        stop();
        rethrow;
      }
    };
  }

  /// Deletes partial downloads that belong to a version the manifest no longer
  /// offers, and returns how many bytes it freed.
  ///
  /// A partial is named after the hash of the asset it was fetching, so a
  /// superseded version's partial can never be resumed and is only disk. It is
  /// called after a download is proven, never during one, and it always keeps
  /// [keep]'s own file.
  Future<int> cleanStale(UpdateAsset keep) async {
    final Directory folder = await directory();
    if (!folder.existsSync()) {
      return 0;
    }
    final String keepName = 'family-quiz-${keep.sha256.substring(0, 12)}.apk';
    int freed = 0;
    // Best effort, and never a reason to fail a download: the folder can be
    // gone by the time this runs, or a file can be held open by the installer.
    try {
      await for (final FileSystemEntity entity in folder.list(followLinks: false)) {
        if (entity is! File) {
          continue;
        }
        final String name = entity.uri.pathSegments.last;
        if (!name.startsWith('family-quiz-') || !name.endsWith('.apk') || name == keepName) {
          continue;
        }
        try {
          final int size = await entity.length();
          await entity.delete();
          freed += size;
        } on Object catch (error) {
          debugPrint('update: could not remove $name ($error)');
        }
      }
    } on Object catch (error) {
      debugPrint('update: could not look through ${folder.path} ($error)');
      return freed;
    }
    if (freed > 0) {
      debugPrint('update: freed ${_mb(freed)} MB of partial downloads');
    }
    return freed;
  }

  /// Runs the download. Emits progress, then exactly one terminal state.
  ///
  /// A transfer that stops partway leaves its bytes on disk, and the next
  /// attempt asks the server for the rest of them. Nothing here deletes a
  /// partial because the network dropped or the app went to the background: the
  /// bytes already on the phone are the work, and a 71 MB file over mobile data
  /// is not something to start again from zero. Only a file that is proven
  /// wrong - too long, the wrong length, or the wrong hash - is thrown away.
  Stream<UpdateDownload> download(UpdateAsset asset, {required AppVersion version}) async* {
    Object? lastError;
    bool lastWasCorrupt = false;

    for (int attempt = 1; attempt <= attempts; attempt++) {
      final Directory folder = await directory();
      final File target = File('${folder.path}/family-quiz-${asset.sha256.substring(0, 12)}.apk');
      IOSink? sink;
      bool proven = false;
      bool discard = false;
      try {
        await folder.create(recursive: true);
        int have = target.existsSync() ? await target.length() : 0;
        if (have > asset.bytes) {
          // Longer than the manifest says the file is: it cannot be a prefix of
          // it, so it is not a partial worth keeping.
          await target.delete();
          have = 0;
        }
        if (have == asset.bytes) {
          // The file is already the whole thing: the app was killed after the
          // last write and before the hash was checked. Asking for
          // `bytes=<length>-` is a request for zero bytes past the end, which
          // the server answers with 416 - and that used to end the update as a
          // failure with a complete APK sitting on the phone and no way out
          // except clearing app data. Hash what is here instead.
          yield const UpdateDownloadVerifying();
          final _Sha256Accumulator whole = _Sha256Accumulator();
          await for (final List<int> chunk in target.openRead()) {
            whole.add(chunk);
          }
          if (whole.close() == asset.sha256) {
            proven = true;
            yield UpdateReadyToInstall(file: target, version: version);
            return;
          }
          await target.delete();
          have = 0;
        }
        Stream<List<int>> bytes;
        bool append = false;
        final ApkRangeOpener? ranged = openFrom;
        if (have > 0 && ranged != null) {
          final ApkRangeResponse response = await ranged(asset.url, have);
          bytes = response.bytes;
          append = response.honoured;
          if (!append) {
            // The server ignored the range and is sending the whole file, so
            // the partial is written over rather than appended to. It stays on
            // disk until the new copy is complete, and is only replaced at the
            // moment the write starts.
            if (have > 0) {
              yield UpdateDownloadProgress(received: 0, total: asset.bytes, restarted: true);
            }
            have = 0;
          }
        } else {
          bytes = open(asset.url);
          have = 0;
        }
        final int total = asset.bytes;
        if (have > 0) {
          yield UpdateDownloadProgress(received: have, total: total);
        }
        sink = target.openWrite(mode: append ? FileMode.append : FileMode.write);
        final _Sha256Accumulator digest = _Sha256Accumulator();
        int received = 0;
        if (append) {
          // What is already on disk is part of the file, so it is part of the
          // hash. Read it once, in order, before the new bytes.
          await for (final List<int> chunk in target.openRead(0, have)) {
            digest.add(chunk);
          }
          received = have;
        }
        bool oversized = false;
        int sinceFlush = 0;
        await for (final List<int> chunk in bytes) {
          received += chunk.length;
          if (received > total) {
            // The manifest said how big this APK is. Reading past it is the
            // server handing over more than the update, so the stream is
            // dropped there instead of filling the phone first.
            oversized = true;
            break;
          }
          digest.add(chunk);
          sink.add(chunk);
          // Flushed every 4 MB so a kill loses at most that much rather than
          // everything since the stream started. A flush here empties the write
          // buffer; it does not fsync, so it costs a syscall and not a disk
          // round trip.
          sinceFlush += chunk.length;
          if (sinceFlush >= 4 * 1024 * 1024) {
            await sink.flush();
            sinceFlush = 0;
          }
          yield UpdateDownloadProgress(received: received, total: total);
        }
        if (oversized) {
          lastError = 'الحجم عدّى المتوقع: أكتر من $total بايت';
          lastWasCorrupt = true;
          discard = true;
          continue;
        }
        await sink.flush();
        await sink.close();
        sink = null;
        yield const UpdateDownloadVerifying();

        if (received != asset.bytes) {
          lastError = 'الحجم مش مطابق: $received بدل ${asset.bytes}';
          lastWasCorrupt = true;
          continue;
        }
        final String got = digest.close();
        if (got != asset.sha256) {
          lastError = 'البصمة مش مطابقة';
          lastWasCorrupt = true;
          discard = true;
          continue;
        }
        proven = true;
        yield UpdateReadyToInstall(file: target, version: version);
        return;
      } on Object catch (error) {
        lastError = error;
        lastWasCorrupt = false;
      } finally {
        if (sink != null) {
          await sink.close();
        }
        // A file that was proven wrong never survives its attempt, so nothing
        // can mistake it for a downloaded update. Anything else stays: it is a
        // partial, and the next attempt continues from it.
        if (!proven && discard && target.existsSync()) {
          await target.delete();
        }
      }
    }
    yield UpdateDownloadFailed('$lastError', corrupt: lastWasCorrupt);
  }
}

/// Feeds bytes into a SHA-256 as they arrive and hands back lowercase hex.
class _Sha256Accumulator {
  _Sha256Accumulator() {
    _sink = sha256.startChunkedConversion(_Output(this));
  }

  late final ByteConversionSink _sink;
  String? _hex;

  void add(List<int> chunk) => _sink.add(chunk);

  String close() {
    _sink.close();
    return _hex!;
  }
}

/// The [Sink] a hash writes its final digest into.
class _Output implements Sink<Digest> {
  _Output(this._accumulator);

  final _Sha256Accumulator _accumulator;

  @override
  void add(Digest digest) {
    _accumulator._hex = digest.toString();
  }

  @override
  void close() {}
}
