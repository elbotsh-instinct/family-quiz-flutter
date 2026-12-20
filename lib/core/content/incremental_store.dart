import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:family_quiz/core/content/content_version.dart';
import 'package:family_quiz/core/content/incremental_manifest.dart';
import 'package:material_ui/material_ui.dart';

/// What one run of the incremental updater did.
///
/// Every number here is measured, not estimated: [bytesFetched] is the sum of
/// the bodies the server actually sent, and it is the number that says whether
/// the split works. On 17 December the whole-pack path spent 10.7 MB to move
/// three categories.
@immutable
class IncrementalRun {
  const IncrementalRun({
    required this.version,
    required this.fetchedCategories,
    required this.unchangedCategories,
    required this.fetchedImages,
    required this.bytesFetched,
    required this.requests,
    required this.failures,
    required this.failedImages,
    required this.missingPictures,
  });

  /// The version the app may claim: the oldest category it holds. A mix of
  /// versions is normal after a partial failure, and the honest answer is the
  /// oldest of them, never the newest one on offer.
  final String? version;

  final List<String> fetchedCategories;
  final int unchangedCategories;
  final int fetchedImages;
  final int bytesFetched;

  /// Every url asked for, in order. The tests assert on this instead of on a
  /// count of "downloads", because a request that was made and refused still
  /// happened.
  final List<Uri> requests;

  /// Category id to why it did not land. A failure here never blocks the rest.
  final Map<String, String> failures;

  /// Picture ref to why it did not arrive. A picture is not the category: the
  /// questions that need it are left out and everything else still lands.
  final Map<String, String> failedImages;

  /// Pictures the publisher itself could not find, so the questions that need
  /// them are left out of the bank.
  final int missingPictures;

  bool get changed => fetchedCategories.isNotEmpty || fetchedImages > 0;

  @override
  String toString() =>
      'IncrementalRun($version, fetched ${fetchedCategories.length} categories and '
      '$fetchedImages pictures, $bytesFetched bytes, ${failures.length} failed)';
}

/// The bank assembled from the categories on disk, ready for the same parser the
/// bundled `bank.json` goes through.
@immutable
class AssembledBank {
  const AssembledBank({
    required this.version,
    required this.json,
    required this.categories,
    required this.questions,
    required this.droppedForMissingPictures,
    required this.images,
  });

  final String version;
  final String json;
  final int categories;
  final int questions;

  /// Where each picture the bank refers to actually lives on disk, keyed by the
  /// ref the bank uses (`rb/soccer_0`).
  ///
  /// Derived, never maintained: the publisher writes this mapping inside every
  /// category file, from the same bank it split, in the same run, and the store
  /// is parsing those files to build this. A picture that was renamed is a new
  /// ref in a new category file, so the map cannot drift away from the bank the
  /// way a hand-kept index would.
  final Map<String, File> images;

  /// Questions left out because a picture they need is not on the phone. The
  /// game already refuses to draw a question whose picture is missing; this is
  /// the same rule applied before the bank is built, so a half-downloaded
  /// category costs a few questions rather than a broken round.
  final int droppedForMissingPictures;
}

/// Content delivered as the pieces that changed, instead of the whole pack.
///
/// The layout on disk is the contract:
///
/// ```
/// <root>/state.json      what is held: category id -> version and hash
/// <root>/q/<id>.json     the category files, written only after their hash matched
/// <root>/blobs/<sha>.<ext>  every picture, named by its own hash
/// ```
///
/// Nothing here knows about the app's screens: it fetches, proves and records.
/// Activation - swapping the running bank - is a separate decision and belongs
/// to the phase that owns it.
class IncrementalContentStore {
  IncrementalContentStore({required this.root, required this.fetcher, required this.manifestUrl});

  final Directory root;
  final ContentFetcher fetcher;

  /// The index this store follows. `content-v2.json`, published beside the zip
  /// that older builds still read.
  final Uri manifestUrl;

  File get _stateFile => File('${root.path}/state.json');

  Directory get _categoriesDir => Directory('${root.path}/q');

  Directory get _blobsDir => Directory('${root.path}/blobs');

  File _categoryFile(String id) => File('${_categoriesDir.path}/$id.json');

  File _blobFile(String sha256, String ext) => File('${_blobsDir.path}/$sha256.$ext');

  /// Fetches the index and lands whatever changed.
  ///
  /// One category failing does not stop the others: each is fetched, verified
  /// and recorded on its own, and a category that fails keeps the version it
  /// already had. That is what makes a partial publish a partial update rather
  /// than a broken one.
  Future<IncrementalRun> update() async {
    final Uint8List manifestBytes = await _fetch(manifestUrl);
    final IncrementalManifest manifest = IncrementalManifest.parse(
      utf8.decode(manifestBytes),
      origin: manifestUrl,
    );
    final _State state = await _readState();
    final List<String> fetched = <String>[];
    final Map<String, String> failures = <String, String>{};
    final Map<String, String> failedImages = <String, String>{};
    final List<Uri> requests = <Uri>[];
    int unchanged = 0;
    int imagesFetched = 0;
    // The index counts as downloaded bytes: it is fetched on every check, and
    // leaving it out would make the measured cost look smaller than it is.
    int bytes = manifestBytes.length;
    int missingPictures = 0;
    final Set<String> attempted = <String>{};

    await _categoriesDir.create(recursive: true);
    await _blobsDir.create(recursive: true);

    for (final IncrementalCategoryRef ref in manifest.categories) {
      final _Held? held = state.categories[ref.id];
      if (held != null && held.sha256 == ref.sha256 && _categoryFile(ref.id).existsSync()) {
        // The bytes are what this publish ships for this category, so the phone
        // is on this publish's version for it even though nothing was fetched.
        state.categories[ref.id] = _Held(version: ref.version, sha256: ref.sha256);
        unchanged += 1;
        continue;
      }
      try {
        requests.add(ref.url);
        final Uint8List raw = await _fetch(ref.url, maxBytes: ref.bytes);
        bytes += raw.length;
        final String digest = sha256.convert(raw).toString();
        if (digest != ref.sha256) {
          throw ContentPackException('${ref.id} arrived as $digest, the index says ${ref.sha256}');
        }
        final IncrementalCategory category = IncrementalCategory.parse(
          utf8.decode(raw),
          origin: ref.url,
        );
        if (category.id != ref.id) {
          // A file that answers for another category would silently replace the
          // wrong questions, so it is refused rather than written.
          throw ContentPackException('${ref.url} holds ${category.id}, not ${ref.id}');
        }
        for (final MapEntry<String, IncrementalImage> entry in category.images.entries) {
          final IncrementalImage image = entry.value;
          if (image.isMissing) {
            missingPictures += 1;
            continue;
          }
          attempted.add(image.sha256);
          final File blob = _blobFile(image.sha256, image.ext);
          if (blob.existsSync() && blob.lengthSync() == image.bytes) {
            state.pending.remove(image.sha256);
            continue;
          }
          // A picture that does not arrive is not the category's failure. The
          // questions that need it are left out of the bank and everything else
          // in the category still lands, which is the difference between a few
          // missing questions and a missing category.
          try {
            final Uri url = manifest.imageUrl(manifestUrl, image.sha256, image.ext);
            requests.add(url);
            final Uint8List picture = await _fetch(url, maxBytes: image.bytes);
            bytes += picture.length;
            if (sha256.convert(picture).toString() != image.sha256) {
              throw ContentPackException('picture ${entry.key} arrived wrong');
            }
            await _write(blob, picture);
            state.pending.remove(image.sha256);
            imagesFetched += 1;
          } on Object catch (error) {
            failedImages[entry.key] = '$error';
            state.pending[image.sha256] = _PendingImage(ext: image.ext, bytes: image.bytes);
          }
        }
        await _write(_categoryFile(ref.id), raw);
        state.categories[ref.id] = _Held(version: ref.version, sha256: ref.sha256);
        fetched.add(ref.id);
      } on Object catch (error) {
        // The old copy stays: a category that failed keeps what it had, so the
        // game keeps playing the questions it already knows.
        failures[ref.id] = '$error';
      }
    }

    // Pictures that failed on an earlier run are retried even when their
    // category is unchanged, because the category is not re-fetched: without
    // this, one bad picture on a bad night would stay missing forever.
    for (final MapEntry<String, _PendingImage> entry in state.pending.entries.toList()) {
      if (attempted.contains(entry.key)) {
        // Tried already in this run, in the loop above; a second attempt in the
        // same run would only report the same failure twice.
        continue;
      }
      final File blob = _blobFile(entry.key, entry.value.ext);
      if (blob.existsSync() && blob.lengthSync() == entry.value.bytes) {
        state.pending.remove(entry.key);
        continue;
      }
      try {
        final Uri url = manifest.imageUrl(manifestUrl, entry.key, entry.value.ext);
        requests.add(url);
        final Uint8List picture = await _fetch(url, maxBytes: entry.value.bytes);
        bytes += picture.length;
        if (sha256.convert(picture).toString() != entry.key) {
          throw ContentPackException('picture ${entry.key} arrived wrong');
        }
        await _write(blob, picture);
        state.pending.remove(entry.key);
        imagesFetched += 1;
      } on Object catch (error) {
        failedImages[entry.key] = '$error';
      }
    }

    state.order = <String>[
      for (final IncrementalCategoryRef ref in manifest.categories)
        if (state.categories.containsKey(ref.id) && _categoryFile(ref.id).existsSync()) ref.id,
    ];
    await _writeState(state);

    return IncrementalRun(
      version: _oldestVersion(state),
      fetchedCategories: List<String>.unmodifiable(fetched),
      unchangedCategories: unchanged,
      fetchedImages: imagesFetched,
      bytesFetched: bytes,
      requests: List<Uri>.unmodifiable(requests),
      failures: Map<String, String>.unmodifiable(failures),
      failedImages: Map<String, String>.unmodifiable(failedImages),
      missingPictures: missingPictures,
    );
  }

  /// The bank as the app should play it now, or null when nothing is held.
  ///
  /// The result is the same JSON shape `bank.json` has, so it goes through
  /// the bank loader untouched: the question format did not change, and that
  /// is what lets the bundled bank, the zip pack and this path agree.
  Future<AssembledBank?> assembled() async {
    final _State state = await _readState();
    if (state.order.isEmpty) {
      return null;
    }
    final List<Map<String, Object?>> cats = <Map<String, Object?>>[];
    final Map<String, File> pictures = <String, File>{};
    int dropped = 0;
    for (final String id in state.order) {
      final File file = _categoryFile(id);
      if (!file.existsSync()) {
        continue;
      }
      final IncrementalCategory category = IncrementalCategory.parse(
        await file.readAsString(),
        origin: Uri.file(file.path),
      );
      final Map<String, List<Object?>> tiers = <String, List<Object?>>{};
      for (final String tier in const <String>['easy', 'medium', 'hard']) {
        final List<Object?> kept = <Object?>[];
        for (final Object? row in category.body[tier] ?? const <Object?>[]) {
          if (row is Map<String, Object?> && _picturesPresent(row, category.images)) {
            kept.add(row);
          } else {
            dropped += 1;
          }
        }
        tiers[tier] = kept;
      }
      for (final MapEntry<String, IncrementalImage> entry in category.images.entries) {
        final IncrementalImage image = entry.value;
        if (!image.isMissing) {
          pictures[entry.key] = _blobFile(image.sha256, image.ext);
        }
      }
      cats.add(<String, Object?>{'name': category.name, ...tiers});
    }
    if (cats.isEmpty) {
      return null;
    }
    final String version = _oldestVersion(state) ?? 'v0';
    final String json = jsonEncode(<String, Object?>{'version': version, 'cats': cats});
    return AssembledBank(
      version: version,
      json: json,
      categories: cats.length,
      questions: cats.fold<int>(
        0,
        (int sum, Map<String, Object?> cat) =>
            sum +
            (cat['easy'] as List<Object?>).length +
            (cat['medium'] as List<Object?>).length +
            (cat['hard'] as List<Object?>).length,
      ),
      droppedForMissingPictures: dropped,
      images: Map<String, File>.unmodifiable(pictures),
    );
  }

  /// The version the app may claim. A mix after a partial failure is normal, and
  /// the oldest is the only one that is true for every category on the phone.
  String? _oldestVersion(_State state) {
    ContentVersion? oldest;
    for (final String id in state.order) {
      final _Held? held = state.categories[id];
      if (held == null) {
        continue;
      }
      final ContentVersion? parsed = ContentVersion.tryParse(held.version);
      if (parsed == null) {
        continue;
      }
      if (oldest == null || parsed < oldest) {
        oldest = parsed;
      }
    }
    return oldest?.wire;
  }

  bool _picturesPresent(Map<String, Object?> question, Map<String, IncrementalImage> images) {
    for (final String ref in _refsOf(question)) {
      final IncrementalImage? image = images[ref];
      if (image == null || image.isMissing) {
        return false;
      }
      final File blob = _blobFile(image.sha256, image.ext);
      if (!blob.existsSync() || blob.lengthSync() != image.bytes) {
        return false;
      }
    }
    return true;
  }

  Iterable<String> _refsOf(Map<String, Object?> question) sync* {
    for (final String key in const <String>['imgs', 'img']) {
      final Object? value = question[key];
      if (value is String) {
        yield value;
      } else if (value is List) {
        for (final Object? item in value) {
          if (item is String) {
            yield item;
          }
        }
      }
    }
  }

  Future<Uint8List> _fetch(Uri url, {int? maxBytes}) async {
    return fetcher.fetch(url, maxBytes: maxBytes);
  }

  Future<_State> _readState() async {
    final File file = _stateFile;
    if (!file.existsSync()) {
      return _State();
    }
    try {
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, Object?>) {
        return _State();
      }
      return _State.fromJson(decoded);
    } on Object {
      // A state file that cannot be read is not a reason to refuse to work: the
      // worst case is re-fetching what is already on disk, which the blob store
      // turns into zero picture downloads.
      return _State();
    }
  }

  Future<void> _writeState(_State state) async {
    await _write(_stateFile, utf8.encode(jsonEncode(state.toJson())));
  }

  /// Writes a file whole or not at all: a phone killed mid-write must never
  /// leave a half category behind that the next launch would trust.
  Future<void> _write(File file, List<int> bytes) async {
    await file.parent.create(recursive: true);
    final File temp = File('${file.path}.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(file.path);
  }
}

/// What is on disk, as the updater remembers it.
class _State {
  _State();

  factory _State.fromJson(Map<String, Object?> raw) {
    final _State state = _State();
    final Object? categories = raw['categories'];
    if (categories is Map<String, Object?>) {
      for (final MapEntry<String, Object?> entry in categories.entries) {
        final Object? value = entry.value;
        if (value is Map<String, Object?>) {
          final Object? version = value['version'];
          final Object? sha = value['sha256'];
          if (version is String && sha is String) {
            state.categories[entry.key] = _Held(version: version, sha256: sha);
          }
        }
      }
    }
    final Object? pending = raw['pending'];
    if (pending is Map<String, Object?>) {
      for (final MapEntry<String, Object?> entry in pending.entries) {
        final Object? value = entry.value;
        if (value is Map<String, Object?>) {
          final Object? ext = value['ext'];
          final Object? bytes = value['bytes'];
          if (ext is String && bytes is int) {
            state.pending[entry.key] = _PendingImage(ext: ext, bytes: bytes);
          }
        }
      }
    }
    final Object? order = raw['order'];
    if (order is List) {
      state.order = <String>[
        for (final Object? item in order)
          if (item is String && state.categories.containsKey(item)) item,
      ];
    }
    return state;
  }

  final Map<String, _Held> categories = <String, _Held>{};
  List<String> order = <String>[];

  /// Pictures that were needed and did not arrive, by hash. They are retried on
  /// the next run without re-fetching the category they belong to.
  final Map<String, _PendingImage> pending = <String, _PendingImage>{};

  Map<String, Object?> toJson() => <String, Object?>{
    'categories': <String, Object?>{
      for (final MapEntry<String, _Held> entry in categories.entries)
        entry.key: <String, Object?>{'version': entry.value.version, 'sha256': entry.value.sha256},
    },
    'order': order,
    'pending': <String, Object?>{
      for (final MapEntry<String, _PendingImage> entry in pending.entries)
        entry.key: <String, Object?>{'ext': entry.value.ext, 'bytes': entry.value.bytes},
    },
  };
}

@immutable
class _PendingImage {
  const _PendingImage({required this.ext, required this.bytes});

  final String ext;
  final int bytes;
}

@immutable
class _Held {
  const _Held({required this.version, required this.sha256});

  final String version;
  final String sha256;
}
