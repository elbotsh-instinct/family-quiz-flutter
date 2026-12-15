import 'dart:convert';

/// A small, hand-made question bank the goldens draw from.
///
/// The goldens used to render whatever the real bank held, so every content
/// change - and the bank is a project that keeps expanding - moved their pixels
/// and failed them for a reason that had nothing to do with layout. A golden
/// that reads the live bank is testing the bank. This one reads a fixed set:
/// seven categories across the four families, nine questions each (three per
/// tier, which is what the board's seven rows need before a category is
/// dropped for being too thin), with one
/// single-picture question and one two-picture chain so those two screens have
/// something to draw.
///
/// The image refs are real refs from `assets/bank/img`, because the loader drops
/// a question whose pictures resolve to nothing, which would silently empty the
/// picture goldens.
String pinnedBankJson() {
  // Nine, not seven: the game pre-selects the first seven, and the picture and
  // chain tests toggle their category on rather than off. A bank with exactly
  // seven would have every category already selected, so the toggle would
  // deselect it and the screen under test would never open.
  const List<String> categories = <String>[
    'جغرافيا',
    'تاريخ',
    'دين',
    'ألغاز',
    'من أنا',
    'إيموجي',
    'كورة قدم',
    'أعلام',
    'صور وكلمة',
  ];
  const List<String> tiers = <String>['easy', 'medium', 'hard'];
  const List<String> choices = <String>[
    'الاختيار الأول',
    'الاختيار الثاني',
    'الاختيار الثالث',
    'الاختيار الرابع',
  ];

  final List<Map<String, Object?>> cats = <Map<String, Object?>>[];
  for (int c = 0; c < categories.length; c++) {
    final String name = categories[c];
    final Map<String, Object?> cat = <String, Object?>{'name': name};
    for (int t = 0; t < tiers.length; t++) {
      final List<Map<String, Object?>> rows = <Map<String, Object?>>[];
      for (int n = 0; n < 3; n++) {
        final int index = t * 3 + n;
        final String id = 'p${c + 1}-${index + 1}';
        final Map<String, Object?> row = <String, Object?>{
          'q': 'سؤال تجريبي رقم ${index + 1} في $name، طويل بما يكفي ليلتف على سطرين.',
          'ch': choices,
          'a': choices[index % choices.length],
          'hint': 'تلميح قصير للسؤال التجريبي',
          'id': id,
        };
        // Every question in these two categories carries its pictures, not one
        // chosen question: the deck draws in a seeded order, so a single
        // picture question would make the golden depend on which draw came up.
        if (name == 'أعلام') {
          row['imgs'] = <String>['fl/ae'];
          row['ialt'] = <String>['علم'];
        }
        if (name == 'صور وكلمة') {
          row['imgs'] = <String>['rb/soccer_0', 'rb/foot_1'];
          row['ialt'] = <String>['كرة', 'قدم'];
          row['ops'] = <String>['+'];
        }
        rows.add(row);
      }
      cat[tiers[t]] = rows;
    }
    cats.add(cat);
  }

  return jsonEncode(<String, Object?>{'version': 'pinned-goldens', 'cats': cats});
}
