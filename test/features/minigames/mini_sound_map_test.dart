import 'dart:io';

import 'package:family_quiz/core/audio/sound_service.dart';
import 'package:family_quiz/features/minigames/theme/mini_sound.dart';
import 'package:flutter_test/flutter_test.dart';

/// The map is the only place the games' vocabulary meets the audio files, so
/// everything that can go wrong there is checked here rather than by ear.
void main() {
  test('كل كيو في الخريطة، ومفيش اسم ضاع', () {
    for (final String cue in MiniCue.all) {
      expect(kMiniCueSound.containsKey(cue), isTrue, reason: 'اسم من غير خريطة: $cue');
    }
    expect(
      kMiniCueSound.keys.toSet(),
      MiniCue.all.toSet(),
      reason: 'خريطة فيها اسم مش في MiniCue.all',
    );
  });

  test('كل كيو ليه صوت بيشاور على ملف موجود', () {
    final List<String> missing = <String>[];
    for (final MapEntry<String, SoundCue?> entry in kMiniCueSound.entries) {
      final SoundCue? cue = entry.value;
      if (cue == null) {
        continue;
      }
      final String? asset = SoundService.cueAssets[cue];
      expect(asset, isNotNull, reason: '${entry.key}: ${cue.name} مش في cueAssets');
      if (!File(asset!).existsSync()) {
        missing.add('${entry.key} -> $asset');
      }
    }
    expect(missing, isEmpty, reason: 'كيوهات بتشاور على ملف مش موجود: $missing');
  });

  test('الصمت قرار مش سهو: بس اللي صوته لسه ما اتعملش', () {
    final Set<String> silent = kMiniCueSound.entries
        .where((MapEntry<String, SoundCue?> e) => e.value == null)
        .map((MapEntry<String, SoundCue?> e) => e.key)
        .toSet();
    expect(silent, <String>{
      MiniCue.roadBack, // horn on a wrong answer
      MiniCue.bidStop, // the wooden stop on «أوقف»
      MiniCue.chainSlot, // the slot slide
      MiniCue.busSheet, // the paper slide
      MiniCue.busSlap, // a palm flat on the table
    });
  });

  test('كل ملف افكت جاي من الأوديو وراه كيو', () {
    final Set<String> files = Directory('assets/audio')
        .listSync()
        .whereType<File>()
        .map((File f) => f.uri.pathSegments.last)
        .where((String name) => name.startsWith('ml_fx_') && name.endsWith('.wav'))
        .toSet();
    final Set<String> mapped = SoundService.cueAssets.values
        .where((String path) => path.contains('/ml_fx_'))
        .map((String path) => path.split('/').last)
        .toSet();
    expect(files, isNotEmpty, reason: 'مفيش ملفات افكت في assets/audio');
    expect(mapped, files, reason: 'ملف مش مربوط بكيو، أو كيو بيشاور على ملف مش موجود');
  });
}
