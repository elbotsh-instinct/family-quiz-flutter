import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/features/quiz/quiz_category_copy.dart';
import 'package:material_ui/material_ui.dart';

/// How one bank category looks on the board: its icon and its accent.
@immutable
class QuizCategoryStyle {
  const QuizCategoryStyle({required this.icon, required this.accent});

  final IconData icon;
  final Color accent;

  /// Accents come from the shared token palette only (no raw hex, no
  /// `Colors.*`), so the board reads as the same game as every other screen.
  /// The four families' colours, in the order the families are declared.
  ///
  /// A family reads as one thing: inside «الدنيا» every drawing is the same
  /// colour, and what says "picked" is the ring, the border and the check - not
  /// the hue. The intro deals its cards in these same four, so the family a
  /// player saw land on the cards is the family they pick here.
  static const Map<String, Color> _families = <String, Color>{
    'world': AppColors.brass,
    'words': AppColors.teal,
    'brain': AppColors.clay,
    'eye': AppColors.sapphire,
  };

  /// The family's colour, by family key; falls back to brass for a category the
  /// copy table does not place.
  static Color familyAccent(String group) => _families[group] ?? AppColors.brass;

  static const Map<String, IconData> _icons = <String, IconData>{
    'دين': Icons.mosque_rounded,
    'جغرافيا': Icons.public_rounded,
    'تاريخ': Icons.account_balance_rounded,
    'كورة قدم': Icons.sports_soccer_rounded,
    'ألغاز': Icons.psychology_rounded,
    'معلومات عامة': Icons.lightbulb_rounded,
    'من أنا': Icons.person_search_rounded,
    'أمثال شعبية مصرية': Icons.format_quote_rounded,
    'ترتيب': Icons.sort_rounded,
    'صح أم خطأ': Icons.rule_rounded,
    'أكمل المثل': Icons.text_fields_rounded,
    'الدخيل': Icons.remove_circle_outline_rounded,
    'إيموجي': Icons.emoji_emotions_rounded,
    'رتب الحروف': Icons.sort_by_alpha_rounded,
    'صور وكلمة': Icons.image_rounded,
    'أعلام': Icons.flag_rounded,
    'معالم حول العالم': Icons.location_city_rounded,
    'فلك': Icons.rocket_launch_rounded,
    'لغة عربية': Icons.translate_rounded,
    'لغة إنجليزية': Icons.abc_rounded,
    'طب': Icons.medical_services_rounded,
  };

  /// The board's own colour for every category: brass.
  ///
  /// A per-category hue was a rainbow - ten colours, none of them meaning
  /// anything - and it read as a cheap game. Colour on this board has one job:
  /// saying what state a cell is in. The icon still tells the categories apart,
  /// and the name tells them apart better.
  static QuizCategoryStyle of(String category) {
    // The board draws a label, not the bank's key: «فلك» is drawn as
    // «نجوم وكواكب» and «صح أم خطأ» as «صح ولا غلط». Resolving the label back to
    // its category first is what stops a renamed category from quietly losing
    // its drawing to the fallback, which is what happened to eleven of the
    // twenty-one.
    final IconData icon =
        _icons[category] ??
        _icons[QuizCategoryTable.bankNameForLabel(category)] ??
        Icons.category_rounded;
    return QuizCategoryStyle(icon: icon, accent: AppColors.brass);
  }


}
