/// Every Arabic word حبل المشنقة says, in one place.
///
/// The mode owns its copy: the shell's `AppStrings` is for the frame (back, the
/// mode's name), and a mode that put its own lines there would be editing a
/// shared file for a private reason.
abstract final class HangmanStrings {
  static const String modeTitle = 'حبل المشنقة';
  static const String modeSubtitle = 'ورقة وقلم… خمّن الكلمة قبل الرسمة ما تكمّل';
  static const String modeDescription =
      'صفحة في كراسة، وقلم رصاص بيرسم. خمّن حروف الكلمة حرف حرف: كل حرف غلط '
      'بيزود خط في الرسمة، وثمانية غلطات والرسمة بتاخد وشها. تلعب مع اللي قاعد '
      'جنبك، أو مع الكمبيوتر.';

  // ---- the menu
  static const String menuTitle = 'هتلعب مع مين؟';
  static const String menuTwoPlayers = 'واحد ضد واحد';
  static const String menuTwoPlayersLine = 'واحد يكتب الكلمة، والتاني يخمّن';
  static const String menuComputer = 'ضد الكمبيوتر';
  static const String menuComputerLine = 'الكلمة من عندنا، والتصنيف باين قبل ما تبدأ';
  static const String menuHintLine = 'ثمانية غلطات… وبعدها الرسمة بتاخد وشها';

  // ---- the setter's page
  static const String setTitle = 'اكتب الكلمة';
  static const String setLine = 'اكتب الكلمة اللي عايز تخلي حد يخمنها. محدش هيشوفها غيرك.';
  static const String setFieldLabel = 'الكلمة';
  static const String setFieldHint = 'مثال: ملوخية';
  static const String setConfirm = 'تمام… خبّيها';
  static const String setErrorEmpty = 'اكتب كلمة الأول';
  static const String setErrorShort = 'الكلمة قصيرة أوي… حرفين على الأقل';
  static const String setErrorLong = 'الكلمة طويلة… خليها ١٢ حرف بالكتير';
  static const String setErrorLetters = 'حروف عربي بس، من غير أرقام أو رموز';
  static const String setSpacesNote = 'ينفع تكتب كلمتين ورا بعض بمسافة';

  // ---- the handover
  static const String handoverTitle = 'سلّم الموبايل';
  static const String handoverLine = 'الكلمة اتكتبت ومش باينة. ادّي الموبايل للي هيخمّن.';
  static const String handoverWarning = 'متقلبش الصفحة على اللي كتبها';
  static const String handoverStart = 'أنا اللي هوخمّن… يلا';

  // ---- the round
  static const String turnGuesser = 'دورك تخمّن';
  static const String categoryLabel = 'التصنيف';
  static const String guessesLeft = 'غلطات فاضلة';
  static const String wrongMargin = 'الحروف الغلط';
  static const String hintLetters = 'دوس على الحرف';
  static const String hintDone = 'خلصت الحروف';
  static const String abandon = 'سيب الجولة';

  // ---- the end of a round
  static const String winTitle = 'الكلمة ظبطت';
  static const String loseTitle = 'خسرت… الرسمة كملت';
  static const String theWordWas = 'الكلمة كانت';
  static const String playAgain = 'جولة تانية';
  static const String backToMenu = 'غيّر الطور';
  static const String winMark = 'صح';
  static const String loseMark = 'خسارة';

  // ---- small print
  static const String foldNote =
      'الألف بأشكالها (ا أ إ آ) بتتحسب حرف واحد، والتاء المربوطة والهاء كمان.';
}
