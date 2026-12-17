import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/net/secure_url.dart';
import 'package:family_quiz/core/update/download_control.dart';
import 'package:family_quiz/core/update/retry_policy.dart';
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
  const ApkRangeResponse({
    required this.honoured,
    required this.bytes,
    this.unsatisfiable = false,
  });

  final bool honoured;
  final Stream<List<int>> bytes;

  /// The server answered 416: it cannot give the rest of this file from that
  /// byte. The bytes on disk are not a prefix of what the server holds now, so
  /// the only way forward is to throw them away and ask for the whole file.
  final bool unsatisfiable;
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
    this.bytesPerSecond,
    this.eta,
  });

  final int received;
  final int? total;

  /// Average over the last couple of seconds, when there is enough of a window
  /// to say. Null rather than a guess.
  final int? bytesPerSecond;

  /// Time left at [bytesPerSecond], when both it and [total] are known.
  final Duration? eta;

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
  const UpdateDownloadFailed(
    this.reason, {
    this.corrupt = false,
    this.noSpace = false,
    this.received = 0,
    this.total = 0,
  });

  /// The technical cause, for tests and logs. It is often an English exception
  /// from dart:io and it is never shown: a person reading the row gets one of
  /// the two Arabic lines below, and both are true.
  final String reason;

  final bool corrupt;

  /// The phone ran out of room. Retrying without freeing space cannot work, so
  /// the row says what is actually wrong instead of blaming the network.
  final bool noSpace;

  /// The bytes still on the phone when the transfer died, and the size of the
  /// file. Zero when nothing was kept. The row names them: "it stopped" with no
  /// number, when the bytes are right there, leaves a person believing they
  /// lost the download and only finding out otherwise after they tap retry.
  final int received;
  final int total;

  @override
  String get message => noSpace
      ? 'محتاجين مساحة إضافية عشان نكمّل التحديث'
      : corrupt
      ? 'الملف اللي نزل مش سليم'
      : received > 0 && total > 0
      ? 'التحميل وقف عند ${_mb(received)} من ${_mb(total)} ميجا'
      : 'التحميل وقف في النص، جرّب تاني';
}

/// The person paused. The bytes are on disk and the next start continues from
/// them, so this is not a failure and must not be phrased as one.
class UpdateDownloadPaused extends UpdateDownload {
  const UpdateDownloadPaused({required this.received, required this.total});

  final int received;
  final int total;

  @override
  String get message => 'التحميل واقف · ${_mb(received)} من ${_mb(total)} ميجا';
}

/// The person cancelled. The partial stays: it is the work already paid for,
/// and starting again from zero is the thing this whole file exists to avoid.
class UpdateDownloadCancelled extends UpdateDownload {
  const UpdateDownloadCancelled({required this.received, required this.total});

  final int received;
  final int total;

  @override
  String get message => 'التحميل اتلغى · اللي نزل محفوظ';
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
    this.policy = const RetryPolicy(),
    this.sleep = _sleep,
  });

  /// How long to wait between attempts. Injected so a test does not spend the
  /// real delay proving that a delay happens.
  final Future<void> Function(Duration) sleep;

  static Future<void> _sleep(Duration duration) => Future<void>.delayed(duration);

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

  /// The waits between those tries.
  final RetryPolicy policy;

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
            if (code == HttpStatus.requestedRangeNotSatisfiable) {
              // 416 is an answer, not a wall: the server is telling us the byte
              // we asked from is not one it can continue from.
              stop();
              return const ApkRangeResponse(
                honoured: false,
                unsatisfiable: true,
                bytes: Stream<List<int>>.empty(),
              );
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

  /// How many bytes of [asset] are already on disk, or 0 when there is none.
  ///
  /// The name of the partial is the hash of the asset, so a launch that has never
  /// seen this release can still find the bytes a previous session left - which
  /// is what makes "continue after the app was closed" possible without keeping
  /// the file open.
  Future<int> partialBytes(UpdateAsset asset) async {
    final Directory folder = await directory();
    final File target = File('${folder.path}/family-quiz-${asset.sha256.substring(0, 12)}.apk');
    if (!target.existsSync()) {
      return 0;
    }
    try {
      final int size = await target.length();
      return size > asset.bytes ? 0 : size;
    } on Object {
      return 0;
    }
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
  ///
  /// [control] is the person's hand on the transfer: pause keeps the bytes and
  /// stops reading, cancel closes the socket on the spot. [freeBytes] is the
  /// room left on the phone, so a download that cannot fit says so before it
  /// fills the disk instead of failing at the last byte.
  Stream<UpdateDownload> download(
    UpdateAsset asset, {
    required AppVersion version,
    DownloadControl? control,
    Future<int?> Function(Directory folder)? freeBytes,
  }) async* {
    final DownloadControl hand = control ?? DownloadControl();
    Object? lastError;
    bool lastWasCorrupt = false;
    bool lastWasSpace = false;

    for (int attempt = 1; attempt <= attempts; attempt++) {
      if (hand.isCancelled) {
        yield UpdateDownloadCancelled(received: 0, total: asset.bytes);
        return;
      }
      if (attempt > 1) {
        final Duration wait = policy.delayBefore(attempt);
        if (wait > Duration.zero) {
          await sleep(wait);
        }
        if (hand.isCancelled) {
          yield UpdateDownloadCancelled(received: 0, total: asset.bytes);
          return;
        }
      }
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
        if (freeBytes != null && have < asset.bytes) {
          final int? free = await freeBytes(folder);
          const int margin = 8 * 1024 * 1024;
          if (free != null && free < (asset.bytes - have) + margin) {
            // Waiting does not create room, so this is the one failure that is
            // not retried: the row asks for space instead of for patience.
            lastError = 'مساحة مش كافية: $free بايت فاضلة والمحتاج ${asset.bytes - have}';
            lastWasSpace = true;
            break;
          }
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
        // The row is told what the phone already holds before the server is
        // asked anything. Asking takes a redirect and a set of headers, and on
        // mobile data that is a second or two of the row reading zero while the
        // bytes are right there on disk - which is indistinguishable from a
        // download starting over, and is what he reported.
        if (have > 0) {
          yield UpdateDownloadProgress(received: have, total: asset.bytes);
        }
        if (have > 0 && ranged != null) {
          final ApkRangeResponse response = await ranged(asset.url, have);
          if (response.unsatisfiable) {
            // 416: the server cannot continue from the byte we hold, because the
            // file it has is not the file we were sent. Starting again in this
            // same attempt is the only way out; the old behaviour asked for the
            // same impossible range on every retry and never recovered.
            if (target.existsSync()) {
              await target.delete();
            }
            have = 0;
            bytes = open(asset.url);
            append = false;
            yield UpdateDownloadProgress(received: 0, total: asset.bytes, restarted: true);
          } else {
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
          }
        } else {
          bytes = open(asset.url);
          have = 0;
        }
        final int total = asset.bytes;
        sink = target.openWrite(mode: append ? FileMode.append : FileMode.write);
        final _Sha256Accumulator digest = _Sha256Accumulator();
        final _SpeedMeter meter = _SpeedMeter(now: clock.now());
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
        bool stoppedByPerson = false;
        final StreamIterator<List<int>> chunks = StreamIterator<List<int>>(bytes);
        try {
        while (true) {
          // Waiting on the socket and waiting on the person at the same time:
          // a cancel has to land now, not at the next chunk, which on a phone
          // that has lost signal is the chunk that never comes.
          final bool advanced = await Future.any<bool>(<Future<bool>>[
            chunks.moveNext(),
            hand.cancelled.then((_) => false),
          ]);
          if (!advanced) {
            stoppedByPerson = hand.isCancelled;
            break;
          }
          final List<int> chunk = chunks.current;
          if (hand.isCancelled) {
            await sink.flush();
            yield UpdateDownloadCancelled(received: received, total: total);
            return;
          }
          if (hand.isPaused) {
            await sink.flush();
            yield UpdateDownloadPaused(received: received, total: total);
            await hand.waitIfPaused();
            if (hand.isCancelled) {
              yield UpdateDownloadCancelled(received: received, total: total);
              return;
            }
            yield UpdateDownloadProgress(received: received, total: total);
          }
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
          meter.add(chunk.length);
          yield UpdateDownloadProgress(
            received: received,
            total: total,
            bytesPerSecond: meter.bytesPerSecond,
            eta: meter.etaFor(total - received),
          );
        }
        } finally {
          await chunks.cancel();
        }
        if (stoppedByPerson) {
          await sink.flush();
          yield UpdateDownloadCancelled(received: received, total: total);
          return;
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
    // What the transfer kept, so the row names it instead of only saying it
    // stopped. Read from the file, not from a counter: the bytes that matter
    // are the ones on the phone.
    final int kept = await partialBytes(asset);
    yield UpdateDownloadFailed(
      '$lastError',
      corrupt: lastWasCorrupt,
      noSpace: lastWasSpace,
      received: kept,
      total: asset.bytes,
    );
  }
}

/// Average speed over a short window, and the time left at that speed.
///
/// A window rather than the whole transfer: the first ten seconds of a download
/// are not the tenth minute of it, and an average that never forgets makes a
/// stalled transfer look fast.
class _SpeedMeter {
  _SpeedMeter({required DateTime now}) : _windowStart = now;

  DateTime _windowStart;
  int _windowBytes = 0;
  int? _bytesPerSecond;

  void add(int bytes) {
    _windowBytes += bytes;
    final DateTime now = clock.now();
    final int elapsed = now.difference(_windowStart).inMilliseconds;
    if (elapsed >= 700) {
      _bytesPerSecond = (_windowBytes * 1000 / elapsed).round();
      _windowBytes = 0;
      _windowStart = now;
    }
  }

  int? get bytesPerSecond => _bytesPerSecond;

  Duration? etaFor(int remaining) {
    final int? rate = _bytesPerSecond;
    if (rate == null || rate <= 0 || remaining <= 0) {
      return null;
    }
    final int seconds = (remaining / rate).ceil();
    // A rate measured over a fraction of a second can predict a year; anything
    // past an hour is noise and is not shown.
    return seconds > 3600 ? null : Duration(seconds: seconds);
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
