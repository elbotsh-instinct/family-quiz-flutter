/// What every category is called on screen, in one table.
///
/// Nothing in a widget names a category. The bank keys the questions by the
/// name it stores (`BankCategory.name`), so that name is the *key* here and
/// never the label: the label is [QuizCategoryCopy.full] for cards and
/// [QuizCategoryCopy.short] for a grid tile, where «أمثال شعبية مصرية» cannot be
/// set legibly at 68 px.
///
/// When the naming lane changes a name, the value changes here and no widget is
/// touched. Four names are still waiting on the family's yes (جغرافيا، تاريخ،
/// كورة قدم، ألغاز); their values are today's names, so the screen never shows a
/// name the family has not agreed to.
library;

/// A group of categories: what the row header says, and what a grid section
/// header says when it needs to be shorter.
class QuizGroupCopy {
  const QuizGroupCopy({required this.key, required this.full, required this.short});

  /// Stable identifier. Never displayed.
  final String key;
  final String full;
  final String short;
}

/// One category: the bank's key, the label for a card, and the label for a tile.
class QuizCategoryCopy {
  const QuizCategoryCopy({
    required this.bankName,
    required this.full,
    required this.short,
    required this.group,
  });

  /// The name the bank stores. This is the key, and the name selection uses.
  final String bankName;

  /// The card label.
  final String full;

  /// The tile label. Distinct per category, never a truncated word.
  final String short;

  /// [QuizGroupCopy.key] of the group this category belongs to.
  final String group;
}

abstract final class QuizCategoryTable {
  // ---- groups, in the order a family reads them
  static const QuizGroupCopy world = QuizGroupCopy(key: 'world', full: 'الدنيا', short: 'الدنيا');
  static const QuizGroupCopy words = QuizGroupCopy(key: 'words', full: 'كلامنا', short: 'كلامنا');
  static const QuizGroupCopy brain = QuizGroupCopy(key: 'brain', full: 'شغّل مخك', short: 'المخ');
  static const QuizGroupCopy eye = QuizGroupCopy(key: 'eye', full: 'بعينك', short: 'العين');

  static const List<QuizGroupCopy> groups = <QuizGroupCopy>[world, words, brain, eye];

  /// 6 / 5 / 6 / 4. كورة قدم is here rather than in «بعينك» because it has no
  /// pictures at all, and every tile in «بعينك» is genuinely a picture.
  static const List<QuizCategoryCopy> categories = <QuizCategoryCopy>[
    // الدنيا
    QuizCategoryCopy(bankName: 'جغرافيا', full: 'جغرافيا', short: 'جغرافيا', group: 'world'),
    QuizCategoryCopy(bankName: 'تاريخ', full: 'تاريخ', short: 'تاريخ', group: 'world'),
    QuizCategoryCopy(bankName: 'فلك', full: 'نجوم وكواكب', short: 'فضاء', group: 'world'),
    QuizCategoryCopy(
      bankName: 'معلومات عامة',
      full: 'معلومات عامة',
      short: 'معلومات',
      group: 'world',
    ),
    // The bank's own name. A Latin label here put one foreign word in a row of
    // Arabic ones and read as a mistake, not as a choice.
    QuizCategoryCopy(bankName: 'طب', full: 'طب', short: 'طب', group: 'world'),
    QuizCategoryCopy(bankName: 'كورة قدم', full: 'كورة قدم', short: 'كورة', group: 'world'),

    // كلامنا
    QuizCategoryCopy(
      bankName: 'أمثال شعبية مصرية',
      full: 'حكاية مثل',
      short: 'حكاية',
      group: 'words',
    ),
    QuizCategoryCopy(bankName: 'أكمل المثل', full: 'كمّل المثل', short: 'كمّل', group: 'words'),
    QuizCategoryCopy(bankName: 'لغة عربية', full: 'عربي', short: 'عربي', group: 'words'),
    QuizCategoryCopy(bankName: 'لغة إنجليزية', full: 'إنجليزي', short: 'إنجليزي', group: 'words'),
    QuizCategoryCopy(bankName: 'دين', full: 'دين', short: 'دين', group: 'words'),

    // شغّل مخك
    QuizCategoryCopy(bankName: 'ألغاز', full: 'ألغاز', short: 'ألغاز', group: 'brain'),
    QuizCategoryCopy(bankName: 'الدخيل', full: 'مين مش زيهم؟', short: 'الغريب', group: 'brain'),
    QuizCategoryCopy(bankName: 'ترتيب', full: 'مين الأول؟', short: 'ترتيب', group: 'brain'),
    QuizCategoryCopy(bankName: 'رتب الحروف', full: 'حروف ملخبطة', short: 'حروف', group: 'brain'),
    QuizCategoryCopy(bankName: 'من أنا', full: 'من أنا', short: 'من أنا', group: 'brain'),
    // No slash between the two words: a slash in the middle of Arabic breaks the
    // run into two directions, and the tile came out with its letters unjoined
    // and the words swapped.
    QuizCategoryCopy(
      bankName: 'صح أم خطأ',
      full: 'صح ولا غلط',
      short: 'صح ولا غلط',
      group: 'brain',
    ),

    // بعينك
    QuizCategoryCopy(bankName: 'صور وكلمة', full: 'صورتين وكلمة', short: 'صورتين', group: 'eye'),
    QuizCategoryCopy(bankName: 'أعلام', full: 'أعلام', short: 'أعلام', group: 'eye'),
    QuizCategoryCopy(bankName: 'إيموجي', full: 'إيموجي', short: 'إيموجي', group: 'eye'),
    QuizCategoryCopy(
      bankName: 'معالم حول العالم',
      full: 'أماكن مشهورة',
      short: 'معالم',
      group: 'eye',
    ),
  ];

  static final Map<String, QuizCategoryCopy> _byBankName = <String, QuizCategoryCopy>{
    for (final QuizCategoryCopy category in categories) category.bankName: category,
  };

  static final Map<String, QuizGroupCopy> _byKey = <String, QuizGroupCopy>{
    for (final QuizGroupCopy group in groups) group.key: group,
  };

  /// The copy for a bank name. A category the bank adds and nobody files here
  /// still gets a label - its own name, in the trailing group - so a new
  /// category can never render blank.
  static QuizCategoryCopy of(String bankName) {
    return _byBankName[bankName] ??
        QuizCategoryCopy(bankName: bankName, full: bankName, short: bankName, group: 'more');
  }

  /// Every label back to the category it names: the tile labels first, then the
  /// card labels over them, because a full label is what the board and the
  /// question chip draw and it is the one that has to win a clash.
  static final Map<String, String> _byLabel = <String, String>{
    for (final QuizCategoryCopy category in categories) category.short: category.bankName,
    for (final QuizCategoryCopy category in categories) category.full: category.bankName,
  };

  /// The bank name behind a label, or null when the label is not in the table.
  ///
  /// Anything that keys off the bank's name - the board's icon table, most of
  /// all - is handed a label on screen, and the two are not the same string for
  /// eleven of the twenty-one categories.
  static String? bankNameForLabel(String label) => _byLabel[label];

  /// The label for a card, a board row or a question chip.
  ///
  /// The board and the question chip printed the bank's own key («كورة»،
  /// «معلومات»), while the setup cards printed [QuizCategoryCopy.full]
  /// («كورة قدم»، «معلومات عامة») - the same category under two names on two
  /// screens. Every screen goes through here now.
  static String labelFor(String bankName) => of(bankName).full;

  /// The label for a grid tile, where the full name cannot be set legibly.
  static String shortFor(String bankName) => of(bankName).short;

  static QuizGroupCopy groupOf(String key) {
    return _byKey[key] ?? const QuizGroupCopy(key: 'more', full: 'كمان', short: 'كمان');
  }

  /// The bank's own names, grouped for display, in the order a family reads
  /// them. Categories the bank has but this table does not know land in a
  /// trailing «كمان» group rather than disappearing.
  static List<MapEntry<QuizGroupCopy, List<String>>> group(List<String> bankNames) {
    final Set<String> present = bankNames.toSet();
    final List<MapEntry<QuizGroupCopy, List<String>>> rows =
        <MapEntry<QuizGroupCopy, List<String>>>[];
    final Set<String> filed = <String>{};

    for (final QuizGroupCopy group in groups) {
      final List<String> members = <String>[
        for (final QuizCategoryCopy category in categories)
          if (category.group == group.key && present.contains(category.bankName)) category.bankName,
      ];
      if (members.isNotEmpty) {
        rows.add(MapEntry<QuizGroupCopy, List<String>>(group, members));
        filed.addAll(members);
      }
    }

    final List<String> leftovers = <String>[
      for (final String name in bankNames)
        if (!filed.contains(name)) name,
    ];
    if (leftovers.isNotEmpty) {
      rows.add(MapEntry<QuizGroupCopy, List<String>>(groupOf('more'), leftovers));
    }
    return rows;
  }
}
