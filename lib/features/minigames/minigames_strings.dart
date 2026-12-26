/// كل نصوص «مينيجيمز».
const List<String> kArabicIndicDigits = <String>['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

/// [value] with every Latin digit turned into its Arabic-Indic one. Anything
/// that is not a digit is left alone, so names, «·» and «+» pass through.
String arNum(Object value) {
  final StringBuffer out = StringBuffer();
  for (final int unit in '$value'.codeUnits) {
    out.write(
      unit >= 0x30 && unit <= 0x39 ? kArabicIndicDigits[unit - 0x30] : String.fromCharCode(unit),
    );
  }
  return out.toString();
}

/// What the glass shows.
///
/// A question, an answer, a name or a topic can arrive from the bank with a
/// Western digit in it. The fix belongs here, at the display layer, not in the
/// bank: the same bank feeds other things, and editing content to fix
/// presentation is how content rots. [arNum] leaves everything that is not a
/// digit alone, so a word, «·» or a space passes through untouched.
String miniDisplay(String raw) => arNum(raw);

abstract final class MinigamesStrings {
  // ---- the mode card
  static const String modeTitle = 'مينيجيمز';
  static const String modeSubtitle = 'ألعاب سريعة بين الفريقين';
  static const String modeDescription = 'ثماني ألعاب صغيرة، كل واحدة في شاشة واحدة.';

  // ---- the menu
  static const String menuNote = 'ألعاب سريعة على نفس التابلت. مفيش تأثير على نقط المسابقة.';
  static const String groupDuel = 'ألعاب بين لاعبين (دويلو)';
  static const String groupTeams = 'ألعاب الفرق';
  static const String comingSoon = 'قريبًا';
  static const String playersTwo = 'لاعبين';
  static const String playersTwoTeams = 'فريقين';
  static const String backToMenu = 'القائمة';

  // ---- the menu's own actions
  static String menuMinutes(int minutes) => minutes == 1 ? 'دقيقة' : '${arNum(minutes)} دقايق';
  static const String randomGame = 'لعبة عشوائية';
  static const String evening = 'سهرة كاملة';
  static const String eveningHint = 'تلات جولات ورا بعض، والنقاط بتتجمع على اللاعبين.';
  static const String eveningStart = 'ابدأ السهرة';
  static String eveningRound(int at, int total) => 'الجولة ${arNum(at)} من ${arNum(total)}';
  static const String eveningWhoWon = 'مين كسب الجولة؟';
  static String eveningScore(String one, int wone, String two, int wtwo) =>
      '${arNum(one)} ${arNum(wone)} · ${arNum(two)} ${arNum(wtwo)}';
  static String eveningWinner(String name, int wins) =>
      '${arNum(name)} كسب السهرة بـ${arNum(wins)}';
  static const String eveningDraw = 'السهرة خلصت تعادل';
  static const String roundDraw = 'تعادل';
  static const String eveningDone = 'خلصت السهرة';
  static const String noBank = 'مفيش بنك أسئلة محمّل، فمفيش لعبة.';

  static const String roadName = 'الطريق';
  static const String roadDesc = 'صح تتحرك خطوات، غلط ترجع، وأول واحد يوصل آخر الطريق يكسب';
  static const String tfName = 'صح أو غلط بالسرعة';
  static const String tfDesc = '١٠ جمل، أول إجابة صح تكسب، الغلط يخصم';
  static const String buzzName = 'سؤال السرعة';
  static const String buzzDesc = 'أول واحد يدوس يجاوب الأول';
  static const String bidName = 'المزايدة';
  static const String bidDesc = 'اذكر كام ... ؟ زايدوا على بعض ومين يقدر ينفذ';
  static const String maraName = 'الذكر بالدور';
  static const String maraDesc = 'حاجة حاجة بالدور، اللي يكرر أو يتأخر يخسر';
  static const String chainName = 'أطول سلسلة';
  static const String chainDesc =
      'كل كلمة تبدأ بالحرف اللي على الشاشة، والحرف بيطلع واحد في كل دور';
  static const String whoName = 'مين أنا؟';
  static const String whoDesc = 'فريق يشرح الكلمة من غير ما ينطقها، ٦٠ ثانية';
  static const String busName = 'أتوبيس كومبليت';
  static const String busDesc = 'حرف عشوائي و٧ خانات، أول فريق يخلّص يوقّف';

  // ---- صح أو غلط بالسرعة
  static String tfRules(int total) =>
      '${arNum(total)} جمل. أول إجابة صح = +١. إجابة غلط = -١ وبتتحبس الجملة.';
  static const String tfStart = 'ابدأ';
  static const String tfCorrectTap = 'صح';
  static const String tfWrongTap = 'غلط';
  static const String answerCorrect = 'صح';
  static const String answerWrong = 'غلط';
  static String tfCounter(int n, int total) => 'جملة ${arNum(n)} من ${arNum(total)}';
  static String tfAnswerLine(String player, String answer) =>
      '${arNum(player)} جاوب صح · الإجابة: ${arNum(answer)}';
  static String tfBothWrong(String answer) => 'الاتنين غلط · الإجابة: ${arNum(answer)}';
  static String tfWinner(String name) => '${arNum(name)} كسب';
  static String tfScoreLine(int a, int b) => '${arNum(a)} : ${arNum(b)}';
  static const String tfDraw = 'تعادل';

  /// Why the round ended the way it did: the margin and how many statements it
  /// took. A finish screen that only says who won leaves the reader guessing.
  static String tfDrawWhy(int total) => 'تعادل بعد ${arNum(total)} جملة';
  static String tfWinWhy(String winner, int winScore, String loser, int loseScore, int total) =>
      '${arNum(winner)} ${arNum(winScore)} مقابل ${arNum(loser)} ${arNum(loseScore)} من ${arNum(total)} جملة';

  // ---- سؤال السرعة
  static String buzzRules(int target) => 'الأول لـ ${arNum(target)} نقاط';
  static const String buzzRulesHint =
      'لما يظهر السؤال، دوس على زرارك بسرعة. لو دست قبل ما يظهر بتتحبس الجملة دي.';
  static const String buzzGetReady = 'استعدوا';
  static const String buzzTapFast = 'دوس بسرعة!';
  static String buzzAnswering(String player, bool steal) =>
      '${arNum(player)} بيجاوب${steal ? ' (فرصة تانية)' : ''}';
  static const String buzzArmedHint = 'اللي يعرف يدوس';
  static const String buzzLocked = 'اتحبست';
  static const String buzzLockedWhy = 'دست قبل السؤال';
  static const String buzzStart = 'ابدأ';
  static const String buzzTap = 'دوس!';
  static const String buzzReveal = 'اظهر الإجابة';
  static const String buzzBothEarly = 'الاتنين اتسرعوا، سؤال جديد';
  static const String buzzCorrect = 'صح';
  static const String buzzWrong = 'غلط';
  static String buzzWinner(String name) => '${arNum(name)} كسب';
  static String buzzScore(int a, int b) => '${arNum(a)} : ${arNum(b)}';

  // ---- المزايدة
  static String bidSetup(String topic, int seconds) =>
      'اذكر كام ${arNum(topic)} في ${arNum(seconds)} ثانية؟';
  static String bidTurn(String player) => 'دور ${arNum(player)} يزوّد أو يوقف';
  static const String bidChangeTopic = 'غيّر الموضوع';
  static String bidPlayLine(String bidder, int count, String topic) =>
      '${arNum(bidder)} يذكر ${arNum(count)} ${arNum(topic)}';
  static const String bidJudgeHint = 'الحكم يسمع ويعدّ، وفي الآخر يدوس نجح أو فشل';
  static const String bidSuccess = 'نجح';
  static const String bidFail = 'فشل';
  static String bidRaise(int n) => '+${arNum(n)}';
  static const String bidStop = 'أوقف';
  static String bidResultWin(String player, int count) =>
      '${arNum(player)} ذكر ${arNum(count)} وكسب';
  static String bidResultLose(String player, int count, String other) =>
      '${arNum(player)} معرفش يذكر ${arNum(count)}، النقطة لـ ${arNum(other)}';
  static const String bidCount = 'المطلوب';
  static const String bidTopicLabel = 'المزايدة على';
  static const String bidSeconds = 'ثانية';
  static const String secondsLabel = 'ثانية';

  // ---- الذكر بالدور / أطول سلسلة
  static const String maraPromptLabel = 'الموضوع';
  static const String chainPromptLabel = 'الحرف المطلوب';
  static String chainTurnHint(String player, int seconds) =>
      '${arNum(player)} يبدأ. كل دور ${arNum(seconds)} ثواني.';
  static String chainTurnState(String player, int count) =>
      '${arNum(player)} دوره · اتقال ${arNum(count)}';
  static const String chainSay = 'قلت';

  /// Short enough to sit in a button on a 320dp phone. The rules line above the
  /// round says a repeat counts as wrong, so the button does not have to.
  static const String chainBad = 'غلط';
  static const String chainNewLetter = 'حرف تاني';
  static const String bidStart = 'ابدأ';
  static String chainTimeout(String player) => '${arNum(player)} خلّص وقته';
  static String chainFactSeconds(int seconds) => '${arNum(seconds)} ثواني لكل دور';
  static const String chainFactAlternate = 'الحرف بيطلع واحد كل دور';
  static const String maraFactAlternate = 'الموضوع بيفضل زي ما هو';
  static const String chainFactLose = 'اللي يكرّر أو يغلط يخسر';
  static const String chainReadyLabel = 'قبل ما تبدأوا';

  /// The rules are one tap away on the play screen: a family that knows the
  /// game should not have to dismiss them before every round.
  static const String turnRulesButton = 'القواعد';
  static const String chainSaid = 'اللي اتقال';

  /// The alphabet the chain climbs, drawn as a ladder with the letter on the
  /// table at its head. The category game has no ladder: it counts turns.
  static const String chainLadderLabel = 'السلّم';
  static String maraTurnLabel(int turn) => 'دور ${arNum(turn)}';
  static const String turnWaiting = 'مستني دوره';
  static const String turnSaidWords = 'كلمة قالها';

  /// The waiting player's own share of the round, so the half that is not on
  static String turnSaidShare(int said, int total) => 'قال ${arNum(said)} من ${arNum(total)}';

  /// A player's own count as words, because a bare Arabic-Indic digit in a
  /// corner is a shape without a subject: «٥» alone reads as a ring, and the
  /// first thing anyone asked about the screen was whether it said «0».
  static String turnWords(int count) {
    if (count == 0) {
      return '${arNum(count)} كلمة';
    }
    if (count == 1) {
      return 'كلمة واحدة';
    }
    if (count == 2) {
      return 'كلمتين';
    }
    if (count <= 10) {
      return '${arNum(count)} كلمات';
    }
    return '${arNum(count)} كلمة';
  }

  static const String chainUndo = 'رجّع';
  static const String bidNoRaises = 'لسه محدش زوّد';

  /// Said under the list when the plate could not hold every raise: the round
  /// keeps them, the plate shows what fits.
  static String bidOlderRaises(int count) => '+${arNum(count)} مزايدة قبل كده';

  /// The screen the round opens on, before the first raise: the two players
  /// read what they are bidding on and how the round ends, then start.
  static const String bidReadyLabel = 'قبل ما تبدأ';
  static String bidRules(int seconds, int ceiling) =>
      'موضوع ورقم. كل واحد بيزوّد على التاني: +١ أو +٢ أو +٥، وبعدها الدور يروح '
      'للتاني. اللي يقف بيحط التاني قدام الرقم، والتاني عنده ${arNum(seconds)} ثانية ينفّذه. '
      'والسقف ${arNum(ceiling)} نقطة: عنده المزايدة بتقف.';
  static const String bidWaiting = 'مستني دوره';
  static String bidCeiling(int ceiling) => 'السقف ${arNum(ceiling)} نقطة';
  static const String bidChecklistLabel = 'الشيك ليست';

  /// The judge ticks each name as it is said, so the count decides the verdict
  /// instead of the judge's memory.
  static const String bidChecklistHint = 'دوس على اللي اتقال';

  /// The count is drawn as two numbers in a row by the screen, not as one
  /// string: two numbers and «من» in one string get reordered by bidi, and the
  /// small number ends up on the wrong side from one screen to the next.
  static const String bidChecklistOf = 'من';
  static const String bidRaiseChain = 'المزايدات';
  static const String turnOpens = 'يبدأ';
  static String bidRaiseLine(String name, int amount) => '${arNum(name)} +${arNum(amount)}';
  static String chainRepeatLose(String player, int count) =>
      '${arNum(player)} كرّر أو غلط بعد ${arNum(count)} إجابات';

  // ---- الألعاب بين الفرق
  static const String teamOne = 'الفريق الأول';
  static const String teamTwo = 'الفريق التاني';
  static const String teamLabelOne = 'اسم الفريق الأول';
  static const String teamLabelTwo = 'اسم الفريق التاني';

  // ---- مين أنا؟
  static String whoTurn(String team) => 'دور ${arNum(team)}';
  static const String whoHandoffLabel = 'قبل ما تبدأ';
  static const String whoHandoffLine =
      'سلّم التابلت للي هيوصف، وخلي الباقي يبص بعيد. الكلمة تظهر لما تدوس «جاهز».';
  static const String whoReady = 'جاهز';
  static const String whoHandOver = 'يلا نبدأ';
  static String whoRules(int seconds) =>
      'واحد منكم يمسك التابلت ويبص للشاشة بس، والباقي يشرحوا بالكلام أو '
      'بالتمثيل من غير ما ينطقوا الكلمة. ${arNum(seconds)} ثانية.';
  static const String whoGotIt = 'جابها';
  static const String whoGotItRule = 'الفريق خمّن الكلمة: نقطة وورقة جديدة';
  static const String whoSkip = 'عدّي';
  static const String whoSkipRule = 'محدش عرفها: ورقة جديدة من غير نقطة';
  static const String whoOneWord = 'كلمة صح';
  static String whoTimeUp(String team) => 'خلص وقت ${arNum(team)}';
  static String whoScoreLine(String team, int score) => '${arNum(team)} ${arNum(score)}';
  static const String whoNextTeam = 'دور الفريق التاني';
  static const String whoFinish = 'النتيجة';

  // ---- أتوبيس كومبليت
  static const String busReadyLabel = 'قبل ما تبدأوا';

  /// Points at the rules plate on the ready card. The scoring lives in there, so
  /// the card says where it is rather than leaving a team to press start without
  /// knowing a shared answer is worth half.
  static const String busRulesPointer = 'النقط وقواعد اللعب هناك';

  /// The pointer does not name the plate. The button drawn beside it is already
  /// «القواعد», and quoting the name inside the sentence made the row read
  /// «... في «القواعد»  القواعد» - the same word twice, on every ready card in
  /// the game, at the size every family reads first.
  ///
  /// The generic form, for a game whose paragraph carries rules rather than a
  /// scoreline.
  static const String rulesPointer = 'قواعد اللعب هناك';
  static String busRules(List<String> categories) =>
      'هيظهر حرف. كل فريق يكتب على ورقة: ${categories.join('، ')} بالحرف ده. '
      'أول فريق يخلّص يدوس «وقّف». بعدها الفريقين يحكموا: ١٠ للإجابة اللي معاكم '
      'لوحدكم، ٥ للمتشابهة. والعدّاد اختياري.';
  static String busTimerToggle(int seconds) => 'عدّاد ${arNum(seconds)} ثانية';
  static const String busNewLetter = 'حرف تاني';
  static const String busStopConfirm = 'متأكد؟';
  static String busBothWriting(String letter) => 'الحرف ${arNum(letter)} · الفريقين بيكتبوا';
  static const String busTimerOn = 'شغال';
  static const String busOff = 'مقفول';
  static const String busReveal = 'اطلع الحرف';
  static const String busLetterLabel = 'الحرف';
  static const String busStop = 'وقّف';
  static const String busScoreHint = 'دوسوا على الخانة: ١٠ ثم ٥ ثم ٠';
  static const String busTotal = 'المجموع';
  static const String busDone = 'خلصنا';

  // ---- the road
  static const String roadRule =
      'اختار صعوبة السؤال: سهل خطوة ومفيش خسارة، متوسط خطوتين، وصعب ٤ خطوات '
      'بس لو غلطت بترجع. أول واحد يوصل آخر الطريق يكسب.';
  static const String roadTurn = 'دور';
  static const String roadAgain = 'من الأول';
  static const String pictureAlt = 'صورة السؤال';
  static const String playerOne = 'لاعب ١';
  static const String playerTwo = 'لاعب ٢';
  static const String nameLabelOne = 'اسم اللاعب الأول';
  static const String nameLabelTwo = 'اسم اللاعب التاني';
  static const String startRace = 'ابدأ';
  static const String namesHint = 'اكتبوا الاسمين، وبعدين ابدأ';

  static String roadSteps(int steps) => steps == 1 ? 'خطوة' : 'خطوات';

  static String roadBack(int back) {
    return switch (back) {
      0 => 'ولو غلطت مش بترجع',
      1 => 'ولو غلطت ترجع خطوة',
      2 => 'ولو غلطت ترجع خطوتين',
      _ => 'ولو غلطت ترجع ${arNum(back)} خطوات',
    };
  }

  /// The line under a tier's name on the dial. The name is drawn separately, so
  /// it is not repeated here.
  static String roadTierDetail(int steps, int points, int back) =>
      '${arNum(steps)} ${roadSteps(steps)} · ${arNum(points)} نقطة · ${roadBack(back)}';

  static String roadTag(String tier, int steps, String category) =>
      '${arNum(tier)} · ${arNum(steps)} ${roadSteps(steps)} · ${arNum(category)}';
  static const String roadNoTier = 'مفيش أسئلة كفاية في المستوى ده. جرّب مستوى تاني.';

  static String roadCorrect(int steps, int points) =>
      'صح! +${arNum(steps)} ${roadSteps(steps)} · +${arNum(points)} نقطة';

  static String roadWrong(int back, String answer) {
    if (back == 0) {
      return 'غلط. الإجابة: ${arNum(answer)}';
    }
    final String moved = switch (back) {
      1 => 'خطوة',
      2 => 'خطوتين',
      _ => '${arNum(back)} خطوات',
    };
    return 'غلط. رجعت ${arNum(moved)}. الإجابة: ${arNum(answer)}';
  }

  static String roadWinner(String name) => '${arNum(name)} وصل الأول';

  static String roadWinnerLine(int right, int wrong, int points) =>
      '${arNum(right)} صح · ${arNum(wrong)} غلط · ${arNum(points)} نقطة';

  static String roadProgress(int at, int total) => '${arNum(at)}/${arNum(total)}';

  static String roadAsked(int count) => '${arNum(count)} سؤال في السباق';

  static String roadPoints(int points) => '${arNum(points)} نقطة';

  // ---- the intros
  //
  // One explanation per game, played before the clock starts. There is no
  // narrator, so every caption is read while something moves: short enough to
  // read in about two seconds, and never a paragraph.
  static const String introLabel = 'إزاي بتتلعب';
  static const String introSkip = 'دوس في أي حتة تتخطّى';
  static const String introReplay = 'شوف الشرح';

  /// Stops the spoken explanation. An icon with this as its tooltip and its
  /// semantic label, so it is reachable by a screen reader and by eye.
  static const String introStopVoice = 'اسكت الشرح';
  static const String introStop = 'أوقف';
  static const String introBidLabel = 'المزايدة';
  static const String bidIntroTopicLabel = 'الموضوع';
  static const String bidIntroRaiseLabel = 'زوّد';
  static String introNumber(int value) => arNum(value);

  // الطريق
  static const String roadIntroOne = 'كل لاعب على طريقه';
  static const String roadIntroTwo = 'صح؟ خطوة قدام';
  // A wrong answer walks the token back on the middle and hard tiers only: the
  // easy tier's own rule is `back: 0` (road_game.dart:38). The caption used to
  // promise a step back for every wrong answer, which is a rule the family then
  // plays by and the code does not.
  static const String roadIntroThree = 'غلط؟ ورا في المتوسط والصعب';
  static const String roadIntroFour = 'أول واحد يوصل يكسب';
  static const String roadIntroWin = 'وصل';

  // صح أو غلط
  static const String tfIntroOne = 'جملة بتظهر في النص';
  static const String tfIntroStatement = 'الدجاجة بتحط بيض';
  static const String tfIntroStatementLabel = 'الجملة';
  static const String tfIntroTwo = 'صح ولا غلط؟ دوس الأول';
  static const String tfIntroTrue = 'صح';
  static const String tfIntroFalse = 'غلط';
  static const String tfIntroThree = 'الصح +١، والغلط −١';
  static const String tfIntroPlus = '+١';
  static const String tfIntroMinus = '−١';

  // بازر
  static const String buzzIntroOne = '٣، ٢، ١… وبعدها السؤال';
  static String buzzIntroCount(int value) => arNum(value);
  static const String buzzIntroTwo = 'اللي يدوس الأول يجاوب';
  static const String buzzIntroTap = 'دوس';
  static const String buzzIntroThree = 'عنده ١٠ ثواني';
  static const String buzzIntroFour = 'غلط؟ التاني بياخدها';

  // المزايدة
  static const String bidIntroOne = 'موضوع ورقم';
  static const String bidIntroTopic = 'دول عربية';
  static const String bidIntroTwo = 'زوّد: ١ أو ٢ أو ٥';
  static const String bidIntroThree = 'اللي بيقف بيوقف اللي بعده';
  static const String bidIntroRaise = '+٥';
  static const String bidIntroFour = 'وعنده ٦٠ ثانية ينفّذ';

  // الذكر بالدور
  static const String maraIntroOne = 'موضوع واحد للجولة';
  static const String maraIntroTopic = 'حيوانات';
  static const String maraIntroTwo = 'دورك تقول كلمة';
  static const String maraIntroThree = 'التكرار بيخسّرك';
  static const String maraIntroFour = '١٠ ثواني وخلاص';

  // أطول سلسلة
  static const String chainIntroOne = 'حرف في الأول';
  static const String chainIntroTwo = 'كل دور كلمة بالحرف ده';
  static const String chainIntroThree = 'الحرف بيطلع واحد كل دور';
  static const String chainIntroFour = 'اللي يكرّر أو يغلط يخسر';
  static const String chainIntroTurnOne = 'دور ١';
  static const String chainIntroTurnTwo = 'دور ٢';
  static const String chainIntroLose = 'خسر';

  // مين أنا
  static const String whoIntroOne = 'شوف الكلمة، وبلاش تنطقها';
  static const String whoIntroTwo = 'فريقك يشرح من غير ما ينطقها';
  static const String whoIntroWord = 'برتقالة';
  static const String whoIntroThree = 'جابها؟ نقطة وورقة جديدة';
  static const String whoIntroFour = 'عدّي؟ ورقة جديدة بلا نقطة';
  static const String whoIntroFive = '٦٠ ثانية';

  // أتوبيس
  // Seven categories, not five (content/minigame_content.dart:611). The grid on
  // the beat draws six cells as a sample, and the caption used to read the
  // sample instead of the rule.
  static const String busIntroOne = 'حرف، وسبع خانات';
  static const String busIntroTwo = 'املا: اسم، حيوان، نبات…';
  static const String busIntroThree = 'الخانة ١٠ نقط، والناقصة ٥';
  static const String busIntroFour = 'الحرف صعب؟ بدّله';
  static const String busIntroSwap = 'حرف تاني';

  // ---- the spoken explanation
  //
  // Recorded verbatim, one clip per game, and played by «شوف الشرح» from the
  // mini-games list and from the game's ready screen. Modern Standard Arabic on
  // purpose: the screens speak the dialect, but the voice is a host introducing
  // a game to a family, and a host speaks MSA. Each one says what the game is,
  // what you do, and the one thing that catches people out - nothing else fits
  // in twenty-odd words, and nothing else is needed.
  //
  // The recording is made from these exact strings, so editing one is not an
  // edit: it is a re-record. [voiceScripts] is the list a test checks against
  // the games, and the clip names in Narration follow the ids here.
  static const String roadVoice =
      'لاعبان على طريق واحد. تختار صعوبة السؤال: السهل خطوة ولا تخسر شيئاً، '
      'والصعب أربع خطوات لكن الخطأ يرجعك. أول من يصل إلى نهاية الطريق يفوز.';
  static const String tfVoice =
      'عشر جمل، تظهر للاعبين معاً. أول من يضغط الإجابة الصحيحة يأخذ نقطة، '
      'ومن يخطئ يخسر نقطة ويُمنع من الجملة نفسها. الأعلى نقاطاً يفوز.';
  static const String buzzVoice =
      'أول من يضغط بعد ظهور السؤال يجيب في عشر ثوان. من يضغط قبل السؤال يُحرم '
      'منه، والخطأ يمنح الخصم محاولة. من يجمع ثلاث نقاط أولاً يفوز.';
  static const String bidVoice =
      'موضوع ورقم، واللاعبان يرفعان: زائد واحد أو اثنين أو خمسة. من يتوقف يضع '
      'الرقم على الخصم، وعليه أن يذكر ذلك العدد في ستين ثانية. النجاح له، '
      'والفشل للخصم.';
  static const String busVoice =
      'حرف واحد وسبع خانات: ولد وبنت وبلد وحيوان ونبات. الفريقان يكتبان، وأول '
      'من ينتهي يوقف الجولة. الإجابة التي انفردتم بها عشر نقاط، والمشتركة خمس.';
  static const String whoVoice =
      'واحد منكم يرى الكلمة، وعلى فريقه أن يشرحها له بالكلام أو بالتمثيل من دون '
      'أن ينطقها. كل كلمة تعرفونها نقطة، والتخطي بلا نقطة. ستون ثانية لكل فريق.';
  static const String maraVoice =
      'موضوع واحد للجولة كلها، واللاعبان يذكران أسماء من هذا الموضوع بالتبادل. '
      'التكرار أو الخروج عن الموضوع يخسر الجولة، وكذلك انتهاء عشر ثوان من دون '
      'كلمة.';
  static const String chainVoice =
      'حرف على الشاشة، وكل لاعب يقول كلمة تبدأ به. بعد كل كلمة يتغير الحرف إلى '
      'الذي يليه، فانتبه للحرف الجديد لا للسابق. التكرار أو التأخر يخسر الجولة.';

  /// Every game's spoken explanation, keyed by the mini-game id.
  ///
  /// A game in the menu with no script here is a game that opens in silence, so
  /// the test walks the mini-game list rather than this map: the map cannot vouch for
  /// a game nobody added to it.
  static const Map<String, String> voiceScripts = <String, String>{
    'road': roadVoice,
    'tf': tfVoice,
    'buzz': buzzVoice,
    'bid': bidVoice,
    'mara': maraVoice,
    'chain': chainVoice,
    'who': whoVoice,
    'bus': busVoice,
  };
}
