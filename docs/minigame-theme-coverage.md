# How far the themes reach, screen by screen

Written so a later reading of the theme work does not turn it into more than it
was. Each line is what is on the glass, not what was intended.

## The play screens

A play screen runs inside its game's theme only if it wraps itself in a
`MiniThemeScope`. Two do:

- **الطريق** (`road/road_screen.dart`): inside `kMiniThemes['road']`. The pieces
  walk at the road's own step and curve instead of the app's default, and the
  question sits on a card instead of the theme's pill.
  Its **type is unchanged on the glass**. The delta also set the prompt's weight
  from the theme's type scale, and the road goldens came back byte-identical:
  the road theme's weight is already what the prompt was painting. What the road
  got from this work is motion and the card, not a type axis.
- **صح أو غلط بالسرعة** (`tf/tf_screen.dart`): inside `kMiniThemes['tf']`. The
  statement is set at the desk theme's weight, and the verdict lands on the
  desk's beat instead of fading in.

  Its type axis is **partial**: it takes the theme's weight but **not** the
  theme's 44 for the statement's ceiling. At 44 a one-line statement at 412
  leaves the card a third empty, because the plate's padding and the reserved
  verdict line do not shrink with the type, and the plate-fill check reads that
  as a plate nobody filled (29% against a 25% limit). The ceiling stays where
  the screen's own room puts it.

The other six play screens (**سؤال السرعة**, **المزايدة**, **أتوبيس**,
**أطول سلسلة**, **مين أنا**, **الذكر بالدور**) do **not** run inside their
theme. Their plates fall back to the app's defaults. سؤال السرعة reads one
number from its theme, the hero height of the answer band, and nothing else.

## The intros and the spaces

The eight intros do run inside their theme, through `MiniSpaceLayer`, which
paints the room and installs the `MiniThemeScope`. The play screens above are a
separate case and are listed on their own.

## What that means for a claim

"Each game sits in its own room" is true of the intros and of the two screens
above. It is not yet true of the six play screens listed as not themed, and the
road's and صح أو غلط's type axes are partial in the two ways written here.

## Two things the checks do not see on أتوبيس

**The ruled paper is painted by the space, not by a plate.** `MiniSpacePainter._paper`
draws it, so `expectPlatesFilled` does not measure it: on the play state the check
reports one plate, the letter's, at 0% empty band, and that number says nothing
about the paper above it. The paper is the room and it is deliberate: the two teams
write on real paper and the app only scores, which is why the play state has no
field to type into. Nobody should read the 0% as "this screen has no holes", and
nobody should paint answers onto the page to fill it.

**The clock is behind a toggle.** `BusGame.timed` is `false` by default
(`bus_game.dart`), the toggle is «عدّاد ٦٠ ثانية» in the rules card, and when it is
on, `bus_screen.dart` draws a `MiniClock` at 64 in the header during play. The
play capture has no clock because the golden's game leaves it off. It is built and
it is not missing.
