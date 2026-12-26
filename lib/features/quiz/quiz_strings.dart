import 'package:family_quiz/core/l10n/numbers.dart';

/// كل نصوص طور «كويز العيلة».
///
/// Copy is taken from the live HTML build (`src/js/00e-strings.js` in
/// `elbotsh-instinct/family-quiz-bank`) word for word, so the family reads the
/// same sentences they already know. Mode copy lives here, never in
/// `lib/core/l10n/app_strings.dart` (that file belongs to the shell).
abstract final class QuizStrings {
  // ---- setup
  static const String setupTitle = 'الليلة نلعب إيه؟';

  /// A saved night the bank can no longer open. It is shown where the night was
  /// offered, not after a tap: the family is told why the card is not a night
  /// they can continue, and offered the only thing left to do.
  static const String resumeGoneTitle = 'السهرة المحفوظة مش هينفع نكملها';
  static const String resumeGoneBody = 'أسئلتها اتغيّرت في النسخة الجديدة.';
  static const String resumeGoneAction = 'ابدأ سهرة جديدة';
  static const String resumeGoneToast = 'السهرة المحفوظة مش هينفع نكملها. ابدأ سهرة جديدة.';
  static const String categoriesTitle = 'التصنيفات';

  /// Arabic counted noun for «تصنيف»: singular, dual, the 3-10 plural, then the
  /// 11+ accusative singular. One counter shows 1, 2, 7 and 21 in the same night,
  /// and «1 تصنيفات» is the kind of thing everyone at the table notices.
  ///
  /// **The numerals rule (his, 15 Dec 2026):** Arabic-Indic digits in the app's
  /// own chrome - counters, points, the timer, prices. The question text itself
  /// is never touched: the bank carries Western digits inside its sentences
  /// («1854», «1859») and rewriting them would damage the question.
  ///
  /// The note this replaces said the opposite - that the counters stayed
  /// Western so a screen would not mix two systems beside a question. It was
  /// wrong about which way the mixing hurt, and it is kept here so the next
  /// agent does not flip the rule back a third time.
  static String categories(int count) {
    final String n = arabicDigits('$count');
    return switch (count) {
      0 => 'بدون تصنيفات',
      1 => 'تصنيف واحد',
      2 => 'تصنيفين',
      >= 3 && <= 10 => '$n تصنيفات',
      _ => '$n تصنيفاً',
    };
  }

  /// The same rule for «سؤال». «٣٠ سؤال» was on the setup line, and the
  /// counted noun is the kind of thing everyone at the table notices.
  static String questions(int count) {
    final String n = arabicDigits('$count');
    return switch (count) {
      1 => 'سؤال واحد',
      2 => 'سؤالين',
      >= 3 && <= 10 => '$n أسئلة',
      _ => '$n سؤالاً',
    };
  }

  /// The same rule for «صف», because the intro counts rows beside categories.
  static String rows(int count) {
    final String n = arabicDigits('$count');
    return switch (count) {
      1 => 'صف واحد',
      2 => 'صفين',
      >= 3 && <= 10 => '$n صفوف',
      _ => '$n صفاً',
    };
  }

  static const String categoriesHint = 'اسحب كل عيلة واختار منها';
  static const String difficultyTitle = 'الصعوبة';
  static const String teamsTitle = 'الفرق';
  static const String teamNameLabel = 'اسم الفريق';
  static const String addPlayer = '+ لاعب';
  static const String removePlayer = 'شيل اللاعب';
  static const String movePlayer = 'انقل للفريق التاني';
  static const String start = 'ابدأ المسابقة';
  static const String challengeTitle = 'التحدي';
  static const String challengeBody =
      'لو الفريق جاوب غلط، الفريق التاني يجاوب نفس السؤال ويكسب نص النقط.';
  static const String needCategory = 'اختار تصنيف واحد على الأقل';
  static const String needPlayer = 'كل فريق لازم يكون معاه لاعب واحد على الأقل';
  static const String needRows = 'اختار صف واحد على الأقل';

  /// Difficulty names for the board rows (3 rows keeps the game's own words).
  static const List<String> tierShort = <String>['سهل', 'وسط', 'صعب'];

  // ---- board
  static const String turnOn = 'الدور على';

  /// The board's one line: the team, and nothing else. «يختار سؤال» was doing
  /// the grid's job and wrapping a word onto a second line at 320, which cost
  /// a whole row of height on the smallest phone.
  static const String turnShort = 'دور';
  static const String picks = 'يختار سؤال';
  static const String remaining = 'متبقي';
  static const String pickAlt = 'اختار سؤال بديل من نفس الكاتيجوري';
  static const String yourTurn = 'دورك';
  static const String currentPlayer = 'اللاعب الحالي:';
  static const String answered = 'أجاب';
  static const String onFire = 'على نار!';
  static const String inARow = 'ورا بعض';
  static const String lastThree = 'آخر ٣ أسئلة!';
  static const String undo = 'تراجع';
  static const String undone = 'تم التراجع';
  static const String nothingToUndo = 'مفيش حاجة للتراجع';
  static const String setup = 'التجهيز';

  // ---- question card
  static const String whoPrefix = 'من أنا؟';
  static const String answers = 'جاوب:';
  static const String answerOf = 'إجابة';
  static const String wrong = 'غلط';
  static const String nextClueSuffix = ' (معلومة تالية)';
  static const String revealAnswer = 'اظهر الإجابة';
  static const String answerPrefix = 'الإجابة: ';
  static const String pointsIfNow = 'النقط لو جاوب دلوقتي:';
  static const String timeUp = 'خلص الوقت!';
  static const String readChoices = 'اقرأ الاختيارات للفريق';
  static const String giveHint = 'ادّي تلميح شفوي';
  static const String choicesSuffix = ' اختيارات';
  static const String hintSuffix = ' تلميح -٥';
  static const String pointWord = 'نقطة';
  static const String points = 'نقاط';
  // Noun forms, not imperatives: at 11.5 px the shadda in «وقّف / كمّل / رجّع»
  // is not drawn, so the command read as past tense — «وقف الوقت» says the time
  // stopped, which is the opposite of what the button does. «إيقاف الوقت» has no
  // diacritic that can change its meaning.
  static const String restartTimer = 'إرجاع الوقت';

  /// Under the ring, because a clock a player cannot name is a clock they argue
  /// about: «مين اللي عليه الوقت؟» is the same question as «فيه كام ساعة هنا؟».
  static const String questionClock = 'وقت السؤال';
  static const String pauseTimer = 'إيقاف الوقت';
  static const String resumeTimer = 'إكمال الوقت';
  static const String pictureAlt = 'صورة السؤال';

  /// «صورة 1», «صورة 2» in a chain. The live build never reads the bank's alt
  /// text for a picture: for flags, places and word pictures it is the answer.
  static const String picturePrefix = 'صورة ';
  static const String chainPlus = '+';
  static const String challengeBadge = 'تحدي';

  /// The stake on the steal panel: a value with a caption, not a sentence.
  static const String challengeStake = 'نص النقط';

  /// The half of the challenge rule the board's own note buries at the end of a
  /// paragraph: a team that takes the challenge and misses it loses nothing.
  /// The explanation says it on the frame where the half crosses over.
  static const String challengeSafe = 'الغلط مش بيخسر حاجة';

  // ---- the explanation
  /// The two teams as the game names them before anyone types a name
  /// (`quiz_game.dart` builds the same two). The explanation needs a name on
  /// each plate, and the family's own names are not known before the game
  /// starts.
  static const String teamOne = 'الفريق الأول';
  static const String teamTwo = 'الفريق الثاني';
  static const String challengeNote =
      'الفريق التاني ممكن يجاوب نفس السؤال ويكسب نص النقط. لو غلط مش بيخسر حاجة. الإجابة لسه مخفية.';
  static const String challengeTeam = 'تحدي';
  static const String noChallenge = 'من غير تحدي';

  // ---- lifelines
  static const String lfChoices = 'اختيارات';
  static const String lfChange = 'غيّر السؤال';
  static const String lfHint = 'تلميح';
  static const String lfUsed = 'اتستخدم';
  static const String lfRunning = 'شغال';
  static const String lfChoicesSub = 'النقط تنزل للنص';
  static const String lfHintSub = '-٥ نقاط';
  static const String lfChangeSub = 'سؤال بديل';
  /// Said on the card itself while the options are still behind the lifeline.
  /// A player who expects four choices and sees none has no way to know they
  /// are one button away, and the card said nothing at all.
  static const String choicesBehindLifeline = 'الاختيارات من زرار «اختيارات»';
  static const String choicesSpent = 'الاختيارات خلصت';
  static const String lfChoiceDesc =
      'بتظهر 4 اختيارات للسؤال، بس النقط بتتنصّف. كل فريق معاه مرتين. مش شغالة في «من أنا».';
  static const String lfChangeDesc =
      'بيتبدل السؤال الحالي بسؤال تاني من نفس التصنيف. كل فريق معاه مرة واحدة.';
  static const String lfHintDesc =
      'بيظهر تلميح للسؤال وبيتخصم 5 نقاط من نقطته. كل فريق معاه مرة واحدة. مش شغال في «من أنا».';
  static const String useChoicesTitle = 'استخدام الاختيارات';
  static const String useChoicesMsg = 'الاختيارات هتظهر، والنقط بتقل للنص.';
  static const String useHintTitle = 'استخدام التلميح';
  static const String useHintMsg = 'التلميح هيظهر، وبيتخصم 5 نقاط.';
  static const String useChangeTitle = 'تغيير السؤال';
  static const String useChangeMsg =
      'هنستبدل السؤال بسؤال تاني من نفس التصنيف، والغيّر بيتصرف. متأكد؟';
  // Said on the question itself, before «صح» is pressed: a question whose worth
  // is already zero still takes the cell's ✓, so the score stands still. Saying
  // it afterwards is the same as saying it to a wall.
  static const String zeroPointsNote = 'السؤال ده محسوب ٠ نقطة — الوسائل اتصرّفت';
  static const String confirmUse = 'تمام، استخدمها';
  // Leaving a round is not something a back gesture should do silently: the
  // board, the scores and the questions already asked are state inside this
  // mode, and a pop takes all of it.
  static const String leaveTitle = 'تسيب الكويز؟';
  static const String leaveMsg = 'هترجع للرئيسية، والجولة اللي بدأت مش هتتحسب.';
  static const String leaveConfirm = 'أيوه، اخرج';
  static const String leaveStay = 'لأ، كمّل';
  static const String cancel = 'إلغاء';
  static const String ok = 'تمام';
  static const String noHint = 'مفيش تلميح على السؤال ده';
  static const String toastChoices = 'الاختيارات اتفتحت (النقط ×½) · الوقت رجع 60';
  static const String toastHint = 'التلميح اتفتح (-5 نقاط) · الوقت رجع 60';
  static const String toastChanged = 'اتغير السؤال · الوقت رجع 60';

  // ---- result
  static const String winner = 'الفايز';
  static const String tie = 'تعادل!';
  static const String tieNote =
      'سؤال فاصل: اسأل سؤال واحد للفريقين، وأسرع فريق يجاوب صح يكسب. اضغط على الفريق اللي جاوب صح الأول:';
  static const String afterTiebreak = '(بعد السؤال الفاصل) ';

  /// The way back from a mis-tapped tie-break team. Undo takes the deciding
  /// point with it, so the tie card comes back at the score it had.
  static const String undoTiebreak = 'تراجع عن نقطة الترجيح';
  static const String playAgain = 'العب تاني';
  static const String backToSetup = 'رجوع للتجهيز';
  static const String bestCategory = 'أقوى كاتيجوري:';
  static const String bestPlayer = 'أفضل لاعب:';
  static const String fastestAnswer = 'أسرع إجابة:';
  static const String seconds = 'ثانية';

  // ---- helpers
  static String turnOnTeam(String team) => '$turnOn $team';

  static String rightPoints(int points) => 'صح +${arabicDigits('$points')}';

  static String challengeTeamName(String team) => '$challengeTeam $team';

  static String progress(int index, int total) =>
      'سؤال ${arabicDigits('$index')} من ${arabicDigits('$total')}';

  static String clueLabel(int n) => 'معلومة ${arabicDigits('$n')}';

  static String tierLabel(int rowIndex) =>
      rowIndex >= 0 && rowIndex < tierShort.length
      ? tierShort[rowIndex]
      : 'مستوى ${arabicDigits('${rowIndex + 1}')}';

  /// Arabic-Indic digits, and the counted noun that agrees with the number:
  /// 3 to 10 take the plural «نقاط», everything else the singular «نقطة». The
  /// old rule pluralised only 10, so a halved 10 read «٥ نقطة».
  static String pointsLabel(int points) {
    final String noun = points >= 3 && points <= 10 ? QuizStrings.points : pointWord;
    return '${arabicDigits('$points')} $noun';
  }

  /// The spoken explanation of the mode, recorded verbatim into
  /// `assets/audio/explain_quiz.wav` and playable before the mode is entered.
  ///
  /// Modern Standard Arabic, unlike the rest of this file: the screens speak the
  /// family's dialect, but this is a host introducing the game to a table, and a
  /// host speaks MSA. Editing it is a re-record, not an edit.
  static const String explainer =
      'لوحة تصنيفات وثلاثة صفوف: سهل بعشرة، ومتوسط بعشرين، وصعب بثلاثين. '
      'الفريقان يتناوبان، والخطأ يفتح للخصم فرصة بنصف النقاط. '
      'والاختيارات وسيلة مساعدة تنصّف نقاط السؤال.';
}
