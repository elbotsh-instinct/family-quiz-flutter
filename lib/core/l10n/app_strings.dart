/// Every Arabic string the shared shell shows lives here.
///
/// Mode-specific copy belongs to the mode's own folder (see README ownership
/// map) — three agents editing one strings file is how copy conflicts happen.
abstract final class AppStrings {
  static const String appTitle = 'ليلة الألعاب';
  static const String appSubtitle = 'ألعاب العيلة';
  static const String chooseMode = 'اختر الطور';
  static const String homeTagline = 'سهرة أسئلة وتحديات على طبلية واحدة';
  static const String back = 'رجوع';
  static const String comingSoon = 'قريبًا';
  static const String bankLabel = 'بنك الأسئلة';
  static const String settings = 'الإعدادات';
  static const String questionsLabel = 'سؤال';
  static const String categoriesLabel = 'تصنيف';
  static const String loadFailedTitle = 'مش قادرين نحمّل بنك الأسئلة';
  static const String loadFailedBody = 'جرّب تقفل اللعبة وتفتحها تاني.';
  static const String modePlaceholderNote = 'الشاشة دي هتتبني في المرحلة الجاية.';

  /// Spoken label for a bank picture that is not there, so a screen with a gap
  /// still says something to a screen reader.
  static const String pictureMissing = 'الصورة مش موجودة';
}
