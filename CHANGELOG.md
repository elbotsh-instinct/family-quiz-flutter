# Changelog

## 0.1.22 — الأسئلة الجديدة، والصور اللي بتيجي معاها

- بنك الأسئلة بقى v524 بدل v501: الأسئلة اللي اتضافت على الموقع في الفترة اللي فاتت
  بقت جوه التطبيق، ومعاها كل صورة بتحتاجها. قبل كده كان التطبيق بيفضل على v501
  والموقع ماشي لوحده.
- كل صورة في البنك ليها ملفها: ٢٤٤ سؤال بصورة، ٢٤٤ صورة، مفيش خانة فاضية.
- البنك والصور بقوا بيتنقلوا مع بعض بأمر واحد، والأمر بيرفض يمشي لو سؤال بيشاور على
  صورة مفيش لها ملف أصلاً.
- مفيش إطارات قديمة في الشاشات اللي بتتحرك: كل مكان في التطبيق بيترسم فيه حاجة
  بتتحرك اتقاس، والقائمة كلها نضيفة بأرقامها.
- اختبار واحد كان متعلق ببيانات النهاردة (سؤال طويل في دور معين من البنك القديم) وبقى
  يدوّر على السؤال نفسه بدل ما يفترض إنه موجود.

## 0.1.21 — the explainer breathes, and the caption names the right team

- شرح المليونير بقى بيتنفس: الكارت بيوصل مع الطبق اللي بيتلعب، وبيمشي معاه، ومفيش لحظة
  الشاشة فاضية والكارت لسه واقف. الحاجات اللي بتغيب (الأسعار، الستارة) بقت بتغيب مع
  الكارت مش مع المقطع كله.
- لوحة الكاتيجوري بقت واخدة المساحة اللي هي واقفة فيها بدل ما تسيب فراغ تحت آخر صف،
  والكابشن لازق في آخر الشاشة.
- الحكم بقى يقول اسم الفريق اللي ردّ عليه فعلاً، مش الفريق اللي الدور عليه. قبل كده لو
  فريق جاوب صح والدور راح للفريق التاني، الكابشن كان بيكتب اسم الفريق التاني.
- مفيش تغيير في بنك الأسئلة: النسخة اللي جوه التطبيق لسه v501.

## 0.1.20 — every mini-game says its rules, and the words fit

- كل ميني-جيم بيفتح على لوحة قواعد قبل ما الجولة تبدأ: أوتوبيس، مين، مزايدة، وباز.
  القواعد مكتوبة على نفس اللوحة اللي هتلعب عليها، فمفيش شاشة زيادة تتخطاها.
- النصوص الكبيرة بقت تتصغّر بدل ما تتقطع. اسم الكاتيجوري في بداية الكويز كان
  بيظهر «معلومات» بدل «معلومات عامة»، والكلمة كانت بتتقص من غير ما حد ياخد باله.
  دلوقتي الاسم كامل دايمًا.
- الحكم بقى بيتفاعل مع الإجابات: وشه بيتغيّر مع الإجابة الصح والغلط، وردّ الفعل
  بيتثبت في نص المقطع بدل ما ييجي بعد ما الصورة تهدى.
- الألعاب اللي فيها كلام كتير بقت تتحمّل التكبير اللي في إعدادات الموبايل بدل ما
  الكلام يطلع برة اللوحة.
- التحديث بيسيب الملف اللي اتحمّل خلاص في مكانه. لو نزّلت نسخة وكانت موجودة
  بالكامل على الموبايل، مش هينزّلها تاني، ولو السيرفر بعت جزء ناقص التطبيق بيرفضه
  بدل ما يكمّل على ملف بايظ.
- خطوات صاحب الطلب في «مين» بقت محسوبة من نفس الأرقام اللي الشاشة بترسمها،
  فمفيش وقفة أطول من اللازم بين الدورين.

## 0.1.19 — the board arrives, and the update stops lying to you

- The update no longer restarts in silence. If the server refuses to continue a
  download it used to start again from zero with no word about it; now the row
  says «السيرفر مش راضي يكمّل التحميل، فبنبدأ من الأول» and carries on. Leftover
  half-downloads that belong to a version that is no longer on offer are cleared
  away instead of sitting on the phone taking up space, and a download that is
  cut short loses at most four megabytes of what it had written.
- Every mini-game now opens on its own board instead of on a scene you have to
  sit through. The board is playable from the first frame and the spoken
  explanation starts on that same frame and talks over it, so nothing is spent
  waiting for the voice to finish before you can touch anything.
- One badge, two states: while it is talking the badge is silent, and when it is
  done it reads «شوف الشرح» and plays the motion and the voice together again.
- The badge no longer sits on top of the game's title. It was drawn through it on
  four of the seven games; it now sits in the corner and nothing is behind it.
- The band above the board holds its words. On أتوبيس the two lines of the
  instructions were being drawn through each other, «شوف الشرح» was drawn
  through the headers, and the rules paragraph on كلمة مقلوبة was given less room
  than it needs on a small phone. All three are laid out properly at both sizes.
- مسابقات المليونير's explainer is the refined one: the marker slides rather
  than steps, the band no longer crosses an amount on its way past, and the
  referee's face changes between the landing and the withdrawal.

## 0.1.18 — the Millionaire makes its sound, and 33 more pictures

- مسابقات المليونير has sound for the first time. When the money is banked the
  room applauds; while the audience poll fills you hear the room behind it; the
  phone-a-friend lifeline rings before the friend answers; a wrong answer gets
  two falling notes under the verdict. The applause and the crowd are real CC0
  recordings, the ring and the sting are made from scratch, and every file's
  licence sits beside it. Nobody has heard any of it on a phone yet, so if the
  applause sounds too long or too loud, say so and it is a file swap, not a
  rebuild.
- صور وكلمة went from 44 questions to 74, with 29 new pictures. Every one is two
  pictures that make a word between them: a flag and a map for «علم مصر», a bird
  and a garden for «عصفور الجنة», oil and a snake for «زيت الحية».
- Two place names were wrong and are right: «البحرين» and «إسطنبول». The Bahrain
  question also used to offer «أوال», which is the old name of the same island,
  so two of its four choices meant one place; it now offers «بوبيان».
- The two turn games, أطول سلسلة and الذكر بالدور, put the clock on its own row,
  which gave the letter its width back: 184 dp at 412 instead of 146. The ladder
  fits a small phone again, and a player's half no longer grows past its share.
- Four defects fixed: saved progress survives a category disappearing from the
  bank, undo takes the ladder back with the count, a bid at the ceiling no longer
  logs a number that did not change, and a resumed quiz night keeps the challenge
  setting it was played with.
- Eleven categories on the quiz board were drawing the generic icon because
  their label differs from their bank name; they draw their own again.
- The app shows 0.1.18, and the version number comes from the build.

## 0.1.17 — every game explains itself, out loud

- Ten spoken explanations in Modern Standard Arabic, one per game and mode, and
  a way to hear each of them before it is played. The eight mini-games carry
  «شوف الشرح» on their card in the mini-games list and on their own ready
  screen; one recording serves both places.
- كويز العيلة and مسابقات المليونير have their own explanation on a play button
  on their home card, so the two main games can be heard before they are opened.
- The explainer is a live sequence, not a video, so the recording is the clock:
  each beat takes an equal share of the clip and the pictures end when the voice
  does. A clip that is missing, muted or unplayable leaves the explanation
  silent, at the pace it always had.
- The voice stops the moment the explanation is skipped or closed, and the mute
  switch silences it the way it silences every cue.
- Less movement keeps the explanation: with reduce motion on, the pictures are
  drawn at their finished state and the voice still plays. With nothing to hear
  it ends at once, the way the launch intro does.
- أتوبيس and مين أنا open with their explanation like the other six, instead of
  hiding it until somebody found «شوف الشرح».
- Two captions were teaching the wrong rule and now match the code: الطريق said
  a wrong answer always walks you back, when the easy tier costs nothing, and
  أتوبيس said five cells when there are seven categories.
- The audio is 8.4 MB of WAV and it stays WAV tonight, on purpose: neither of us
  can hear it, and re-encoding speech nobody has listened to is how a hiss ships.
  If the app's weight has to come down, the same ten as OGG/Opus are about a
  tenth of that, and that is a decision to take with the number in front of you.
- App 0.1.17+18.

## 0.1.16 — each game in its own colour, and a shorter wait at the start

- The games stop sharing one gold. Every game has had its own accent colour since the rooms went in and no screen painted it: أتوبيس is blue, سؤال السرعة is a red, أتوبيس's paper is blue-grey, الذكر بالدور is a mauve, أطول سلسلة an amber, مين أنا an olive, الطريق a green, صح أو غلط a teal. The topic word, the name chips, the clock ring, the chips and the start button now take the game's own colour, so two games side by side no longer look like the same screen in a different tint.
- The clock still turns red in the last seconds of every game, whatever the game's colour is. Time running out is a fact about the clock, not about the room.
- المزايدة tells the judge whose turn it is on every phone. The line used to vanish on a short screen, where the lit panel told the two players and told the person holding the phone nothing; the number gives up a little height to pay for it, and the column fits a 320 screen.
- The start is three seconds instead of five and a bit. No beat is dropped, they are scaled, so the game gets to the table faster without losing the intro.
- The repository has a licence at last: MIT, his name on it, so the code is legally reusable rather than public and unlicensed.
- App 0.1.16+17, same release key as 0.1.15.

## 0.1.15 — the round stops disappearing under a thumb

- A back gesture asks before it takes a round. On the board or on a question, back now says what is at
  stake and waits; on the setup screen nothing has started yet, so back goes home as it always did.
- A lifeline asks before it is spent. One tap under a thumb used to cost the help he was saving for
  the eleventh question; now the medal asks «تمام، استخدمها» first.
- الطريق has a clock. Every question in the road has 30 seconds, in the same ring as the other games,
  and running it out costs the step the way a wrong answer does.
- سؤال السرعة reads better. The question sits on its own card instead of inside an oval that cut the
  first and last line of the longest question in the bank, and the answer has a card of its own
  sitting right on top of صح and غلط instead of a band above them.
- صح أو غلط بالسرعة is calmer. The verdict lands on the desk at the game's own beat instead of fading
  in, the statement is set at the desk's weight, and the line that used to run under «يوسف» is gone:
  the player's row is solid now instead of see-through.
- Numbers from the bank show in Arabic-Indic on every mini-game screen. A question or an answer that
  arrived with a Western digit used to print it as it came.
- A small phone holds the question card. On a 320 screen the road's card used to run past the edge
  with the last option half off it; it closes inside the screen now, with room under it.
- The clock names itself under the ring, so a countdown is a countdown and not a number.
- App 0.1.15+16, same release key as 0.1.14.

## 0.1.14 — every game sounds like itself, and sits in its own room

- Sound is the headline. Eighteen effects now play where they belong: a palm lands on the desk when a
  choice is locked in صح أو غلط, with a bell for a right answer and a thud for a wrong one. A comic
  horn answers a wrong word in الطريق, a step lands on the cell. The hammer comes down on every bid in
  المزايدة and a wooden stop, brighter than the hammer so the two are told apart by ear, answers
  «أوقف». The stamp presses onto the sheet in أتوبيس and a pen crosses it when the answers go up. A
  card turns as the tablet is handed over in مين أنا, a tile goes down in أطول سلسلة, a stone in
  الذكر بالدور, the light and the button in سؤال السرعة, and one tick per second in every game that
  counts down by the second.
- Winning has a sound at last. Every win in the eight games and the end of the quiz play one sting: a
  room erupting, no melody, mixed to sit under people shouting. Until now a win was a system click.
- The rooms from 0.1.13 come with it: eight different spaces rather than one scene in eight tints, and
  the play screens sit inside their game's space. A phone updating from 0.1.12 goes straight to
  this release, so this is the first it sees of them.
- Four moments are silent on purpose, because their sound has not been made: the letter sliding into
  the slot in أطول سلسلة, the paper slide and the flat palm in أتوبيس, and the cheer when the word
  gets through in مين أنا, which needs a real crowd recording. Each name stays in the map, so a file
  dropped in later needs no code.
- The map that joins a moment to a file is now held by tests: every moment has an entry, every entry
  points at a file that is in the app, every effect file has a moment behind it, and the silent list
  is exactly those four. A name deleted from the map fails the build instead of losing a sound
  quietly.
- App 0.1.14+15, same release key as 0.1.13.

## 0.1.13 — every game in its own room

- The mini-games' intros are now eight different spaces rather than one scene in eight tints: asphalt
  under a skyline, a leather desk in warm light, a red studio countdown, an auction hall with brass
  plates, a paper sheet with ruled lines. The two games that share a screen deliberately do not share
  a look.
- The play screens sit inside their game's space too, not on the old shared background.
- The friend in Millionaire corrects himself on one answered call in five, and on one call in sixteen
  the house is audible behind him.
- This release exists because 0.1.12 fixed the updater: a download that stops now continues from
  where it stopped instead of starting again at zero, and his phone downloads about 34 MB instead of
  71. Without that fix none of the above could reach him over a phone connection.
- App 0.1.13+14, same release key as 0.1.12.

## 0.1.12 — the update finishes

- A download that stops partway now continues from where it stopped instead of starting again at
  zero. The partial file stays on the phone, survives the app being backgrounded or closed, and the
  next try asks the server for the rest of it. A server that cannot resume gets a clean download
  instead, and the file is still checked against the manifest before it can be installed.
- The release now ships one APK per processor type as well as the universal one, so his phone
  downloads about 22 MB instead of 71 MB. Anything unrecognised falls back to the universal file.
- App 0.1.12+13, same release key as 0.1.11.

## 0.1.11 — every game explains itself

- The mini-games open with a short intro: one or two captions that play while something moves, then
  the round starts. One tap anywhere skips it, «شوف الشرح» plays it again, and a restart does not
  sit through it a second time. The captions are short because there is no narrator: anything that
  needs a paragraph is the animation's job.
- Millionaire's friend changes his mind on one answered call in five, and on one call in sixteen the
  house is audible behind him as a second line. Both are drawn from the question, so the same
  question always writes the same note.
- A host whose atlas fails to decode now draws the missing-atlas tile instead of standing in an
  empty box for the rest of the session.
- App 0.1.11+12, signed with the family release key, so it installs over 0.1.9 in place.

## 0.1.9 — the update installs again

- App 0.1.9+10. The APK is signed with the family release key on the runner, the same key that
  signed 0.1.0 through 0.1.5, so a phone that already has the app installs this one in place and
  keeps its data.
- Why 0.1.6 failed to install: it was the first build made on the runner, and the runner had no
  keystore, so Gradle fell back to the debug key. Android refuses an update whose signing
  certificate differs from the installed copy and says "App not installed".
- The workflow now refuses to build without the keystore secret, and after the build it checks the
  APK's certificate SHA-256 against the release key and fails if they differ. Neither failure can
  publish a release.

## 0.1.4 — content pack and updater

- App 0.1.4+5, built from bundle commit `580e777`.
- Bank v493: 5,316 questions across 21 categories, and 162 pictures bundled inside the app.
- The in-app updater: reads `update.json`, downloads the APK, checks size and sha256, and hands that
  exact file to the system installer. It refuses a downgrade and leaves no file behind when a check
  fails. Its first real exercise by a person is this release.
- Content pack path: `content.json` on the same origin as `bank.json`, pointing at a versioned zip
  that the app installs and prunes. A missing or bad pack leaves the previous one in place, and the
  app says nothing on launch.
- Adversarial update tests — cut-off download, wrong size, wrong bytes, downgrade offered, manifest
  unreachable then reachable, correct bytes — and a live content test against the published files.
- Gate at +223 tests.

## 0.1.3 — first published build with update.json

- APK built from bundle commit `e77a33a` and published as a release, with `update.json` beside it so
  the in-app updater has something to read.
- Signed with the same certificate as 0.1.2, so it installs over the previous build without
  uninstalling and keeps the saved game.

## 0.1.2 and 0.1.1 — build-only releases

- Both shipped an APK built from the bundle. The release notes for these two record only the build
  commit — `5423a39` for 0.1.2 and `3b76c7d` for 0.1.1 — so this changelog records the same and
  nothing more, rather than inventing detail that was never written down.

## 0.1.0 — skeleton

- Flutter app shell: `FamilyQuizApp`, `AppScope`, bootstrap that loads the bank before the first frame.
- Mode registry + one-line registration (`lib/core/modes/mode_registrations.dart`); three modes registered (كويز العيلة، المليونير، مينيجيمز).
- Navigation home ↔ mode with system back, shared `ModeHost` chrome.
- Theme tokens (warm dark palette, 4pt spacing, radii, motion), Arabic type scale, bundled Cairo + Baloo Bhaijaan 2, RTL forced at the root.
- Bank loader: parses the real v449 bank (5,301 questions, 21 categories), exposes filtering by category and tier, tolerant row handling, `QuestionDeck` for no-repeat draws.
- Home screen with three mode cards, bank footer, staggered entrance.
- 40 unit/widget/theme tests + 2 golden images; CI workflow producing a debug APK.
