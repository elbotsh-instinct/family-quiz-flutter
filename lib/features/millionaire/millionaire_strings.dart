import 'package:family_quiz/features/millionaire/millionaire_friend.dart';
import 'package:family_quiz/features/millionaire/millionaire_money.dart';

/// كل نصوص طور «المليونير».
///
/// Copy that already exists in the live build is taken from
/// `src/js/00e-strings.js` (`ml.*`) word for word, so the family reads the same
/// sentences they have seen on the web. Mode copy lives here, never in
/// `lib/core/l10n/app_strings.dart` (that file belongs to the shell), and no
/// Arabic literal belongs in a widget.
///
/// The host's lines keep `{name}`: the name is state, not copy, and it is
/// filled at the moment the host speaks, never written into a constant.
abstract final class MillionaireStrings {
  // ---- mode
  /// His name for the mode, in his words (15 Dec 2026): «اسمها مسابقات
  /// المليونير». It is the label on the home card, the mode bar and the
  /// start screen, because all three read this one string.
  static const String title = 'مسابقات المليونير';
  static const String subtitle = 'من سيربح المليون';
  static const String description = 'طور منفصل بسلم جوائز ووسائل مساعدة خاصة بيه.';

  // ---- start
  static const String startTitle = 'استعد للسلم';
  static const String startBody =
      '15 سؤال، تلات نقاط أمان، وسلّم واحد. لو غلطت بتنزل لأقرب نقطة أمان.';
  static const String nameLabel = 'اكتب اسمك';
  static const String namePlaceholder = 'مثال: يوسف';
  static const String nameHint = 'لو سيبت الاسم فاضي هنندهك «بطلنا».';
  static const String defaultName = 'بطلنا';
  static const String start = 'ابدأ اللعب';
  /// The saved run is offered, never entered on the player's behalf.
  static const String resume = 'كمّل من حيث وقفت؟';

  // ---- the ladder
  static const String ladder = 'سلّم الجوائز';

  /// «السؤال {n} من {total}»
  /// The rung counter, in the mode's own digits: «السؤال ٥ من ١٥».
  static String rung(int n, int total) =>
      'السؤال ${millionaireCount(n)} من ${millionaireCount(total)}';

  // ---- the question card
  static const String pick = 'اختار إجابة';
  static const String lock = 'ثبّت الإجابة';
  static const String locked = 'الإجابة اتثبّتت';
  static const String reveal = 'اكشف الإجابة';
  static const String correct = 'إجابة صح';
  static const String wrong = 'إجابة غلط';
  static const String next = 'السؤال اللي بعده';

  /// The same button, on a row that shares its width with «خد المبلغ»: half a
  /// plate cannot hold «السؤال اللي بعده», and a word cut in the middle is
  /// worse than a shorter word.
  static const String nextShort = 'التالي';

  /// The show's other ending: take the money on a rung already banked. The
  /// button only appears where the rules allow it, and it says what it does -
  /// «انسحب» alone is a guess about whether the money is kept.
  static const String takeMoney = 'خد المبلغ';
  static const String close = 'إغلاق';

  // ---- lifelines
  static const String lfChoices = 'اختيارات';
  static const String lfHint = 'تلميح';
  static const String lfChange = 'غيّر';

  /// «خمسين خمسين», in words: the digits «٥٠:٥٠» read as «٠:٠٠» on the phone
  /// (Cairo draws ٥ as a circle and ٠ as a dot), so the medal names the
  /// lifeline instead of numbering it.
  static const String lfFifty = 'النصف';
  static const String lfAudience = 'الجمهور';
  static const String lfPhone = 'صديق';

  /// There is one of each lifeline and the medal sits under a thumb, so a tap
  /// asks before it spends. The title names the medal, the body says the one
  /// thing that matters: it does not come back.
  static String lfConfirmTitle(String medal) => 'تستخدم «$medal»؟';
  static const String lfConfirmBody = 'الوسيلة بتتصرف على السؤال ده، ومفيش تانية مكانها.';
  static const String lfConfirmUse = 'تمام، استخدمها';
  static const String lfConfirmCancel = 'لأ';
  static const String phoneTitle = 'صاحبك بيقول';
  static const String phoneLead = 'صاحبك بيقول:';
  static const String hostLabel = 'المذيع';

  /// The confirm bubble. The host asks, the player answers with one of two
  /// words; both are the show's, and the screen reads them from here.
  static const String finalQuestion = 'ده قرارك النهائي؟';

  /// The same question in the confirm bar, where it shares the row with two
  /// buttons: «ده قرارك النهائي؟» does not fit and was cut mid-word.
  static const String finalQuestionShort = 'قرارك النهائي؟';
  static const String finalAnswer = 'نهائي';
  /// «رجوع», not «غيّر»: the lifeline's short name is «غيّر» too, and two
  /// buttons on one screen saying the same word mean two different things -
  /// change my answer, and change the question.
  static const String changeAnswer = 'رجوع';

  /// What the host says the moment a lifeline is spent. New copy for this
  static const List<String> hostSpent = <String>[
    'الوسيلة دي خلصت يا {name}. من هنا ورايح إنت لوحدك.',
    'خلاص يا {name}، دي كانت آخر مساعدة في إيدك.',
    'مفيش مساعدات تانية يا {name}. القرار قرارك.',
  ];

  /// The host reads the poll. One short written line per shape, chosen by what
  /// the bars say. Written, so short: a line that has to be read sits on the
  /// screen while the player is also reading four answers.
  static const List<String> hostPollConfident = <String>['أغلبية مطمنة. الجمهور شكله عارف.'];
  static const List<String> hostPollSplit = <String>['الجمهور منقسم. القرار قرارك.'];
  static const List<String> hostPollMisled = <String>['الجمهور كله على اختيار واحد.'];
  static const List<String> hostPollClueless = <String>['مفيش رأي واضح خالص.'];
  static const List<String> hostPollWrong = <String>['الجمهور ضحك عليك.'];

  /// The three sentences that fit a poll shape.
  static List<String> hostPollFor(String shape) => switch (shape) {
        'confident' => hostPollConfident,
        'split' => hostPollSplit,
        'misled' => hostPollMisled,
        _ => hostPollClueless,
      };

  /// The friend, written. Every line is at most 60 characters, because it
  /// arrives a character at a time and has to be finished inside 1.7 s.
  static const List<String> friendConfident = <String>[
    'أنا متأكد. خدها مني.',
    'دي سهلة، دي كذا.',
    'مفيش شك عندي خالص.',
  ];

  static const List<String> friendHedging = <String>[
    'شبه متأكد… بس راجع مع نفسك.',
    'فاكر إنها دي، مش مية في المية.',
    'مش واثق قوي، بس أعتقد دي.',
  ];

  static const List<String> friendGuessing = <String>[
    'خدها مني وربنا يستر.',
    'أنا بخمن والله.',
    'مش عارف بصراحة، جرّب دي.',
  ];

  static const List<String> friendEliminate = <String>[
    'مش دي خالص.',
    'متأكد إنها مش دي.',
    'شيل دي من حساباتك.',
  ];

  static const List<String> friendRefuse = <String>[
    'أنا مش عارف دي خالص.',
    'دي أكبر مني والله.',
    'معلش، دي معرفهاش.',
  ];

  /// The first half of a correction: he starts on one answer. Short on
  /// purpose, so it finishes writing before [friendReconsider] elapses and the
  /// correction reads as an interruption rather than a cut word.
  static const List<String> friendReconsider = <String>[
    'استنى…',
    'استنى، فكرت.',
  ];

  /// The second half: he takes it back. The outline moves to the answer he
  /// settles on as this line is written, so the line points at a plate rather
  /// than at a number nobody said.
  static const List<String> friendSelfCorrect = <String>[
    'لأ خلاص، هي دي.',
    'لا لا، أنا غلط. هي دي.',
  ];

  static const List<String> friendBackground = <String>['(في صوت عيال في البيت)'];

  static const List<String> friendWithCrowd = <String>['شفت الجمهور؟ أنا معاهم.'];

  static const List<String> friendAgainstCrowd = <String>['أنا مش مع الجمهور خالص.'];

  /// Every line written for the friend, for the length test.
  static const List<List<String>> friendCopy = <List<String>>[
    friendConfident,
    friendHedging,
    friendGuessing,
    friendEliminate,
    friendRefuse,
    friendReconsiderConfident,
    friendReconsiderHedging,
    friendReconsiderGuessing,
    friendCorrectConfident,
    friendCorrectHedging,
    friendCorrectGuessing,
    friendReconsider,
    friendSelfCorrect,
    friendBackground,
    friendWithCrowd,
    friendAgainstCrowd,
  ];

  /// The correction, in two notes and three registers.
  ///
  /// A friend who takes his answer back sounds different depending on how sure
  /// he was, and the drawing separates them: the note's avatar pose and the
  /// strength of the plate's outline both follow the register. The register is
  /// drawn from the question, never from whether he is right, so nothing here
  /// may ever predict a correct answer.
  ///
  /// Lengths are load-bearing: the pause between the two notes is
  /// `max(450, 28 * first + 60)` and the note's hold is
  /// `pause + 28 * second + max(900, 40 * second)`, both computed from these
  /// strings by the test, so a longer line moves the timing with it.
  static const List<String> friendReconsiderConfident = <String>['استنى.'];
  static const List<String> friendReconsiderHedging = <String>['استنى…'];
  static const List<String> friendReconsiderGuessing = <String>['استنى… أنا مش فاكر.'];
  static const List<String> friendCorrectConfident = <String>['لأ، هي دي. أنا متأكد.'];
  static const List<String> friendCorrectHedging = <String>['لأ، أعتقد هي دي.'];
  static const List<String> friendCorrectGuessing = <String>['مش عارف. جرّب دي أحسن.'];

  /// The first note, by how sure he sounds.
  static List<String> friendReconsiderFor(FriendRegister register) => switch (register) {
        FriendRegister.confident => friendReconsiderConfident,
        FriendRegister.hedging => friendReconsiderHedging,
        FriendRegister.guessing => friendReconsiderGuessing,
      };

  /// The second note, by how sure he sounds.
  static List<String> friendCorrectFor(FriendRegister register) => switch (register) {
        FriendRegister.confident => friendCorrectConfident,
        FriendRegister.hedging => friendCorrectHedging,
        FriendRegister.guessing => friendCorrectGuessing,
      };

  /// «٤٢٪» — an audience share, in the mode's own digits.
  static String share(int percent) => '${millionaireCount(percent)}٪';

  // ---- the end
  static const String resultWin = 'وصلت لآخر السلّم';
  static const String resultLoss = 'الجولة خلصت';
  static const String resultWalk = 'وقفت بالفلوس';
  static const String resultTotal = 'رصيد الجولة';
  static const String resultSafety = 'وقفت عند نقطة الأمان';
  static const String resultZero = 'الجولة خلصت قبل أول نقطة أمان';

  /// Beside the haven the money came from, on a fall. The cheque and the ladder
  /// have to agree about which number the run ended on, and on a fall they are
  /// two different rungs: the one it happened on and the one that kept the
  /// money.
  static const String savedRung = 'حفظت الفلوس';

  /// What a safe station is called on its own, for the explanation's three
  /// plates: the result screen says «وقفت عند نقطة الأمان», which is a sentence
  /// about a run, and a plate needs the two words.
  static const String haven = 'نقطة أمان';

  /// The currency on its own, so a narrow frame can set it smaller than the
  /// number instead of clipping the two together.
  static const String pound = 'جنيه';
  static const String playAgain = 'العب تاني';
  static const String exit = 'ارجع للبداية';
  static const String waiting = 'أسئلة المليونير لسه مش جاهزة';

  // ---- the host's lines
  //
  // Four moments, three lines each, exactly the ones the web mode ships. The
  // host picks one per moment and fills the name.
  static const List<String> hostAsk = <String>[
    'يلا يا {name}، إحنا مستنيينك.',
    'سؤال ساهل يا {name}، متخليش الشكل يضحك عليك.',
    'خد وقتك يا {name}، إحنا مش مستعجلين.',
  ];
  static const List<String> hostPick = <String>[
    'اختيارك واضح يا {name}.',
    'الإجابة دي بتفرق يا {name}.',
    'شكلها كده يا {name}، بس مش هقول حاجة.',
  ];
  static const List<String> hostLock = <String>[
    'انت متأكد يا {name}؟',
    'آخر كلمة يا {name}؟',
    'ثبتناها يا {name}، ربنا يستر.',
  ];
  static const List<String> hostReveal = <String>[
    'نشوف بقى يا {name}.',
    'يلا بينا نشوف يا {name}.',
    'اللحظة الحقيقة يا {name}.',
  ];

  /// The host says the name the show says it: when a question arrives, when the
  /// answer is locked, and when the answer is turned over. Not on every tap.
  /// The moment a safe haven is reached: the rule the gold diamonds mark, said
  /// out loud once, when it starts to matter.
  static const String safeHavenReached =
      'دي نقطة أمان يا {name}: {amount} مضمونة ومش هتخسرها لو غلطت بعد كده.';

  static String withName(String line, String name) => line.replaceAll('{name}', name);

  /// The spoken explanation of the mode, recorded verbatim into
  /// `assets/audio/explain_millionaire.wav` and playable before the mode is
  /// entered.
  ///
  /// Modern Standard Arabic, unlike the host's own lines: the show's voice is the
  /// family's dialect, but this is a host explaining the ladder, and a host
  /// speaks MSA. Editing it is a re-record, not an edit.
  static const String explainer =
      'خمسة عشر سؤالاً من مئة جنيه إلى مليون، وأربع وسائل مساعدة. '
      'ثلاث محطات آمنة: الخامس والعاشر والخامس عشر. '
      'الخطأ ينهي الجولة عند آخر محطة آمنتها، والانسحاب يحفظ مالك.';
}
