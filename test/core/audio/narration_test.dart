import 'dart:io';
import 'dart:typed_data';

import 'package:family_quiz/core/audio/narration.dart';
import 'package:family_quiz/features/millionaire/millionaire_mode.dart';
import 'package:family_quiz/features/minigames/mini_game.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';
import 'package:flutter_test/flutter_test.dart';

/// What a WAV file says about itself.
class _Wav {
  _Wav({
    required this.format,
    required this.channels,
    required this.sampleRate,
    required this.bits,
    required this.seconds,
  });

  final int format;
  final int channels;
  final int sampleRate;
  final int bits;
  final double seconds;
}

/// Reads the header rather than the audio: a clip that is silent, truncated or
/// half a second long still has a plausible file size, and only the header and
/// the data chunk say how long it really runs.
///
/// Throws when the file is not a RIFF/WAVE file with a fmt and a data chunk.
_Wav _readWav(File file) {
  final Uint8List bytes = file.readAsBytesSync();
  final ByteData data = ByteData.sublistView(bytes);
  String tag(int at) => String.fromCharCodes(bytes.sublist(at, at + 4));

  expect(tag(0), 'RIFF', reason: '${file.path} مش RIFF');
  expect(tag(8), 'WAVE', reason: '${file.path} مش WAVE');

  int? format;
  int? channels;
  int? sampleRate;
  int? bits;
  int? byteRate;
  int? dataSize;

  int at = 12;
  while (at + 8 <= bytes.length) {
    final String id = tag(at);
    final int size = data.getUint32(at + 4, Endian.little);
    final int body = at + 8;
    if (id == 'fmt ') {
      format = data.getUint16(body, Endian.little);
      channels = data.getUint16(body + 2, Endian.little);
      sampleRate = data.getUint32(body + 4, Endian.little);
      byteRate = data.getUint32(body + 8, Endian.little);
      bits = data.getUint16(body + 14, Endian.little);
    } else if (id == 'data') {
      dataSize = size;
    }
    // Chunks are word aligned: an odd size carries one byte of padding.
    at = body + size + (size.isOdd ? 1 : 0);
  }

  expect(format, isNotNull, reason: '${file.path} مفيهوش fmt');
  expect(dataSize, isNotNull, reason: '${file.path} مفيهوش data');
  expect(byteRate, isNotNull);
  return _Wav(
    format: format!,
    channels: channels!,
    sampleRate: sampleRate!,
    bits: bits!,
    seconds: dataSize! / byteRate!,
  );
}

/// The explanations, proved by the files rather than by ear.
///
/// A voiceover can fail three ways that no screenshot shows: the wrong clip for
/// the game, a clip that plays while the app is muted, and a clip that is empty
/// or absurdly long so the sequence it paces is wrong. The second is a widget
/// test in `test/features/minigames/mini_narration_test.dart`; the first and the
/// third are here.
void main() {
  test('كل لعبة وطور ليه تسجيل، ومفيش ملف بيشاور على حاجة مش موجودة', () {
    for (final MiniGame game in kMiniGames) {
      expect(Narration.clipFor(game.id), isNotNull, reason: 'لعبة من غير تسجيل: ${game.id}');
    }
    for (final String mode in <String>['quiz', 'millionaire']) {
      expect(Narration.clipFor(mode), isNotNull, reason: 'طور من غير تسجيل: $mode');
    }
    expect(Narration.clipFor('nope'), isNull);

    // No two explanations share a file, so one game's voice cannot play over
    // another game's pictures.
    expect(
      Narration.clips.values.toSet().length,
      Narration.clips.length,
      reason: 'ملف واحد مستخدم لأكتر من شرح',
    );
    for (final MapEntry<String, String> clip in Narration.clips.entries) {
      expect(clip.value, 'assets/audio/explain_${clip.key}.wav');
    }
  });

  test('كل ملف تسجيل موجود، WAV سليم، وطوله معقول', () {
    for (final MapEntry<String, String> clip in Narration.clips.entries) {
      final File file = File(clip.value);
      expect(file.existsSync(), isTrue, reason: 'التسجيل مش موجود: ${clip.value}');
      final _Wav wav = _readWav(file);
      expect(wav.format, 1, reason: '${clip.key}: مش PCM');
      expect(wav.bits, 16, reason: '${clip.key}: مش ١٦ بيت');
      expect(wav.channels, 1, reason: '${clip.key}: مش مونو');
      expect(
        <int>[24000, 44100],
        contains(wav.sampleRate),
        reason: '${clip.key}: ${wav.sampleRate} هرتز، والمتفق عليه ٢٤ أو ٤٤٫١',
      );
      // Three sentences cannot be said in under three seconds, and anything past
      // forty is two takes glued together or the wrong file.
      expect(
        wav.seconds,
        inInclusiveRange(3.0, 40.0),
        reason: '${clip.key}: ${wav.seconds.toStringAsFixed(2)} ثانية',
      );
    }
  });

  test('الطورين ليهم سكربت مسموع، بنفس طول باقي الشروح', () {
    final Map<String, String?> scripts = <String, String?>{
      'quiz': const QuizMode().explainerScript,
      'millionaire': const MillionaireMode().explainerScript,
    };
    for (final MapEntry<String, String?> entry in scripts.entries) {
      expect(entry.value, isNotNull, reason: 'طور من غير سكربت: ${entry.key}');
      final int words = entry.value!.trim().split(RegExp(r'\s+')).length;
      expect(
        words,
        inInclusiveRange(15, 30),
        reason: '${entry.key}: $words كلمة، والمطلوب جملتين تلاتة قصيرة',
      );
    }
  });
}
