import 'dart:math';

import 'package:flutter/foundation.dart';

/// One word the computer can set, with the category the player is shown before
/// the round starts.
///
/// The category is not decoration. A hangman round with no subject is a guessing
/// game against the alphabet; with one, the player has a place to think from,
/// which is the difference between a puzzle and a lottery.
@immutable
class HangmanWordEntry {
  const HangmanWordEntry(this.word, this.category);

  final String word;
  final String category;
}

/// The computer's words, written for this mode.
///
/// Rules the list keeps, so a round is always playable on a phone:
/// - three to eight letters, because the line has to stay readable and the
///   drawing has to stay winnable in eight wrong guesses;
/// - everyday Arabic an Egyptian family says out loud, not dictionary words;
/// - no word that needs a letter the strip does not carry;
/// - no proper nouns, and no word whose spelling is disputed.
///
/// The list is deliberately a few words deep per category rather than a
/// dictionary: the mode is a notebook game, and a thin but correct list beats a
/// long one with a wrong spelling in it.
const List<HangmanWordEntry> kHangmanWords = <HangmanWordEntry>[
  // ---- حيوانات
  HangmanWordEntry('تمساح', 'حيوانات'),
  HangmanWordEntry('زرافة', 'حيوانات'),
  HangmanWordEntry('غزالة', 'حيوانات'),
  HangmanWordEntry('أرنب', 'حيوانات'),
  HangmanWordEntry('بطريق', 'حيوانات'),
  HangmanWordEntry('دلفين', 'حيوانات'),
  HangmanWordEntry('نعامة', 'حيوانات'),
  HangmanWordEntry('ضفدع', 'حيوانات'),
  HangmanWordEntry('سنجاب', 'حيوانات'),
  HangmanWordEntry('خفاش', 'حيوانات'),
  HangmanWordEntry('ثعبان', 'حيوانات'),
  HangmanWordEntry('حصان', 'حيوانات'),
  HangmanWordEntry('سلحفاة', 'حيوانات'),
  HangmanWordEntry('فراشة', 'حيوانات'),
  HangmanWordEntry('نحلة', 'حيوانات'),
  HangmanWordEntry('عقرب', 'حيوانات'),

  // ---- أكل
  HangmanWordEntry('ملوخية', 'أكل'),
  HangmanWordEntry('كشري', 'أكل'),
  HangmanWordEntry('فطير', 'أكل'),
  HangmanWordEntry('بامية', 'أكل'),
  HangmanWordEntry('شكشوكة', 'أكل'),
  HangmanWordEntry('كنافة', 'أكل'),
  HangmanWordEntry('بسبوسة', 'أكل'),
  HangmanWordEntry('فراولة', 'أكل'),
  HangmanWordEntry('بطيخ', 'أكل'),
  HangmanWordEntry('مانجا', 'أكل'),
  HangmanWordEntry('مكرونة', 'أكل'),
  HangmanWordEntry('سلطة', 'أكل'),
  HangmanWordEntry('شوربة', 'أكل'),
  HangmanWordEntry('طعمية', 'أكل'),
  HangmanWordEntry('محشي', 'أكل'),
  HangmanWordEntry('حلاوة', 'أكل'),

  // ---- أماكن
  HangmanWordEntry('مطبخ', 'أماكن'),
  HangmanWordEntry('مدرسة', 'أماكن'),
  HangmanWordEntry('مستشفى', 'أماكن'),
  HangmanWordEntry('ملعب', 'أماكن'),
  HangmanWordEntry('مسجد', 'أماكن'),
  HangmanWordEntry('شاطئ', 'أماكن'),
  HangmanWordEntry('صحراء', 'أماكن'),
  HangmanWordEntry('جزيرة', 'أماكن'),
  HangmanWordEntry('ميناء', 'أماكن'),
  HangmanWordEntry('حديقة', 'أماكن'),
  HangmanWordEntry('مكتبة', 'أماكن'),
  HangmanWordEntry('مطار', 'أماكن'),
  HangmanWordEntry('محطة', 'أماكن'),
  HangmanWordEntry('قرية', 'أماكن'),
  HangmanWordEntry('مدينة', 'أماكن'),
  HangmanWordEntry('سوق', 'أماكن'),

  // ---- رياضة
  HangmanWordEntry('سباحة', 'رياضة'),
  HangmanWordEntry('ملاكمة', 'رياضة'),
  HangmanWordEntry('مصارعة', 'رياضة'),
  HangmanWordEntry('جمباز', 'رياضة'),
  HangmanWordEntry('سباق', 'رياضة'),
  HangmanWordEntry('كرة', 'رياضة'),
  HangmanWordEntry('تنس', 'رياضة'),
  HangmanWordEntry('هدف', 'رياضة'),
  HangmanWordEntry('حكم', 'رياضة'),
  HangmanWordEntry('تدريب', 'رياضة'),
  HangmanWordEntry('بطولة', 'رياضة'),
  HangmanWordEntry('ميدالية', 'رياضة'),

  // ---- مهن
  HangmanWordEntry('طبيب', 'مهن'),
  HangmanWordEntry('مهندس', 'مهن'),
  HangmanWordEntry('معلم', 'مهن'),
  HangmanWordEntry('نجار', 'مهن'),
  HangmanWordEntry('خباز', 'مهن'),
  HangmanWordEntry('صيدلي', 'مهن'),
  HangmanWordEntry('طيار', 'مهن'),
  HangmanWordEntry('سائق', 'مهن'),
  HangmanWordEntry('حلاق', 'مهن'),
  HangmanWordEntry('صياد', 'مهن'),
  HangmanWordEntry('ممرضة', 'مهن'),
  HangmanWordEntry('محاسب', 'مهن'),
  HangmanWordEntry('مذيع', 'مهن'),
  HangmanWordEntry('خياط', 'مهن'),

  // ---- طبيعة
  HangmanWordEntry('شمس', 'طبيعة'),
  HangmanWordEntry('قمر', 'طبيعة'),
  HangmanWordEntry('نجمة', 'طبيعة'),
  HangmanWordEntry('بحر', 'طبيعة'),
  HangmanWordEntry('نهر', 'طبيعة'),
  HangmanWordEntry('جبل', 'طبيعة'),
  HangmanWordEntry('غيمة', 'طبيعة'),
  HangmanWordEntry('مطر', 'طبيعة'),
  HangmanWordEntry('رمل', 'طبيعة'),
  HangmanWordEntry('شجرة', 'طبيعة'),
  HangmanWordEntry('وردة', 'طبيعة'),
  HangmanWordEntry('عاصفة', 'طبيعة'),
  HangmanWordEntry('بركان', 'طبيعة'),
  HangmanWordEntry('خريف', 'طبيعة'),
  HangmanWordEntry('غروب', 'طبيعة'),
  HangmanWordEntry('فجر', 'طبيعة'),

  // ---- حاجات البيت
  HangmanWordEntry('تلاجة', 'حاجات البيت'),
  HangmanWordEntry('غسالة', 'حاجات البيت'),
  HangmanWordEntry('مكنسة', 'حاجات البيت'),
  HangmanWordEntry('مراية', 'حاجات البيت'),
  HangmanWordEntry('سجادة', 'حاجات البيت'),
  HangmanWordEntry('كرسي', 'حاجات البيت'),
  HangmanWordEntry('سفرة', 'حاجات البيت'),
  HangmanWordEntry('شباك', 'حاجات البيت'),
  HangmanWordEntry('سرير', 'حاجات البيت'),
  HangmanWordEntry('مخدة', 'حاجات البيت'),
  HangmanWordEntry('ملعقة', 'حاجات البيت'),
  HangmanWordEntry('شوكة', 'حاجات البيت'),
  HangmanWordEntry('طبق', 'حاجات البيت'),
  HangmanWordEntry('كوباية', 'حاجات البيت'),
  HangmanWordEntry('ساعة', 'حاجات البيت'),
  HangmanWordEntry('مفتاح', 'حاجات البيت'),
  HangmanWordEntry('مروحة', 'حاجات البيت'),

  // ---- جسم الإنسان
  HangmanWordEntry('عين', 'جسم الإنسان'),
  HangmanWordEntry('كتف', 'جسم الإنسان'),
  HangmanWordEntry('كوع', 'جسم الإنسان'),
  HangmanWordEntry('ركبة', 'جسم الإنسان'),
  HangmanWordEntry('أصابع', 'جسم الإنسان'),
  HangmanWordEntry('سنان', 'جسم الإنسان'),
  HangmanWordEntry('لسان', 'جسم الإنسان'),
  HangmanWordEntry('كبد', 'جسم الإنسان'),
  HangmanWordEntry('رئة', 'جسم الإنسان'),
  HangmanWordEntry('معدة', 'جسم الإنسان'),
  HangmanWordEntry('قلب', 'جسم الإنسان'),
  HangmanWordEntry('ضرس', 'جسم الإنسان'),
  HangmanWordEntry('كعب', 'جسم الإنسان'),
  HangmanWordEntry('ذراع', 'جسم الإنسان'),
];

/// Draws a word the session has not used yet.
///
/// [used] is the session's memory of words already played, so a family does not
/// get «تمساح» twice in one night while a hundred other words sit unplayed. When
/// the list runs out the draw starts over rather than failing: a family that
/// plays a hundred rounds gets a second pass, not an error.
HangmanWordEntry drawHangmanWord({required Random random, required Set<String> used}) {
  final List<HangmanWordEntry> fresh = kHangmanWords
      .where((HangmanWordEntry entry) => !used.contains(entry.word))
      .toList(growable: false);
  final List<HangmanWordEntry> pool = fresh.isEmpty ? kHangmanWords : fresh;
  if (fresh.isEmpty) {
    used.clear();
  }
  final HangmanWordEntry picked = pool[random.nextInt(pool.length)];
  used.add(picked.word);
  return picked;
}

/// Every category the computer can set, in the order the list introduces them.
List<String> get hangmanCategories {
  final List<String> out = <String>[];
  for (final HangmanWordEntry entry in kHangmanWords) {
    if (!out.contains(entry.category)) {
      out.add(entry.category);
    }
  }
  return out;
}
