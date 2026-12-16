# How far the themes reach, screen by screen

Written so a later reading of the theme work does not turn it into more than it
was. Each line is what is on the glass, not what was intended.

## The theme is already in scope on every play screen

`MiniIntroReplay` (intro/intro_beats.dart) wraps its child in
`MiniThemeScope(theme: kMiniThemes[identity.id]!)` and paints the game's space
behind it. Every mini-game screen returns `MiniIntroReplay`, so every play screen
is already inside its own theme: its plates take the game's corner and edge, its
background is the game's room, and `MiniThemeScope.maybeOf` inside those screens
never returns null.

That means a delta that "wraps the screen in its theme" wraps it in the theme it
was already inside. It is harmless and it changes no pixels. The changes that
show are the hunks that read something new from the theme: a weight, a beat, a
radius that a widget was hardcoding.

## What each screen actually reads from its theme

- **الطريق**: motion (the racer's step and curve) and a card instead of the
  theme's pill for the question. Its **type is unchanged on the glass**: the
  prompt's weight was set from the theme's scale, and the road's weight is
  already what the prompt was painting, so the goldens came back byte-identical.
- **صح أو غلط بالسرعة**: the statement's weight (the desk's w700 against the
  app's w800, a real change), and the verdict landing at the desk's beat. Its
  type axis is **partial**: it does **not** take the theme's 44 for the
  statement's ceiling. At 44 a one-line statement at 412 leaves the card a third
  empty, because the plate's padding and the reserved verdict line do not shrink
  with the type, and the plate-fill check reads that as a plate nobody filled
  (29% against a 25% limit).
- **المزايدة**: the number lands at the auction's beat, and the topic takes the
  auction's weight. The weight is w800, which is what the app's headline style
  already paints, so the only change here is motion, and a settled golden cannot
  show it: the bid goldens are byte-identical and that is correct.
- **أتوبيس**: the letter's frame and the seven category chips now take the
  paper's corner and edge instead of a hardcoded pill, and the letter lands at
  the paper's beat. This one moved the play golden by 2.6%.
- **سؤال السرعة**, **مين أنا**, **الذكر بالدور**: the theme is in scope for their
  plates and their room, but these screens read nothing else from it. سؤال السرعة
  reads one number, the hero height of the answer band.

## Two things the checks do not see on أتوبيس

**The ruled paper is painted by the space, not by a plate.** `MiniSpacePainter`
draws it, so `expectPlatesFilled` does not measure it: on the play state the
check reports one plate, the letter's, at 0% empty band, and that number says
nothing about the paper above it. The paper is the room and it is deliberate: the
two teams write on real paper and the app only scores, which is why the play
state has no field to type into.

**The clock is behind a toggle.** `BusGame.timed` is `false` by default, the
toggle is «عدّاد ٦٠ ثانية» in the rules card, and when it is on the screen draws a
`MiniClock` at 64 in the header during play. The play capture has no clock
because the golden's game leaves it off. It is built and it is not missing.

## What that means for a claim

"Each game sits in its own room" is true of every play screen, because the space
and the theme scope come from `MiniIntroReplay`. What is not yet true is that
every screen uses its theme's type and motion: three of the seven read nothing
but the corner, and صح أو غلط's type axis is partial in the way written above.

## Known weak room: أطول سلسلة

Its accent is amber `#C98B3E`, which is 13.4 ΔE76 from the brass it replaced, where the
other seven accents sit 31 to 76 away. On the glass the chain screen therefore reads as
slightly warmer gold rather than as another room, and that is the theme's colour choice
rather than a fault in the screen. Recorded here so it is a decision on the record and not
a mystery later; changing it is a design decision for the owner, not a code change.
