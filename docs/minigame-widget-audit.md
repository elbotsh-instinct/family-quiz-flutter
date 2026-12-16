# The shared mini-game widgets: what paints gold, and how far it reaches

Read-only. Line numbers from the tree at 74b30a6. This is the companion to
docs/minigame-token-audit.md, which walked the screens and could not see these:
a screen's own file can be clean of `AppColors.brass` while the widget it puts on
the glass is painting gold.

Two files hold every shared widget: `widgets/mini_kit.dart` and
`widgets/duel_names.dart`.

## What each widget paints, and whether it reads the theme

| widget | theme read? | what it paints | files it reaches |
| --- | --- | --- | --- |
| `MiniPlate` | yes (line 84) | corner, border, surface from the theme; the border falls back to `AppColors.brassDeep` | 10 |
| `MiniClock` | no | the ring is `AppColors.brass`, red when urgent (line 135) | 7 |
| `MiniChip` | partly (line 206) | the shape comes from the theme; an accent chip's fill, edge and text are `AppColors.brass` / `brassDeep` / `brassSoft` (lines 215-231) | 4 |
| `MiniChain` | no | the newest link is brass (lines 296-303) | 1 |
| `MiniAction` | no | the primary action's fill, edge and text are brass (lines 337-380) | 5 |
| `MiniToken` | no | the token's colour defaults to `AppColors.brass` (line 401) | 2 |
| `MiniFacing` | no colour | layout only | 5 |
| `DuelNames` | no | the topic plate's frame, the topic word and the name chips are brass and brassSoft (3 + 1 lines, 4 corners) | 8 |

## The arithmetic that matters

The shared widgets hold 15 of the 121 brass and brassSoft lines in the mini-game
screens and widgets together. So they are not where most of the count is. They
are where most of the *screen* is: `DuelNames` puts the topic word and the name
chips on eight files, `MiniClock` puts the ring on seven, `MiniAction` puts the
primary button on five, `MiniChip` puts every chip on four.

One change to each of those six widgets is what makes every screen's headline
elements take its game's own colour. The remaining per-screen brass is the
incidental colour: a caption here, a rule there, a highlight on a panel.

## Order, if the aim is two or three changes instead of seven deltas

1. **`DuelNames`** (8 files, 4 brass lines, 4 corners). The topic word and the
   name chips are the largest gold object on most of these screens, and this is
   the one the lane has already been pointed at.
2. **`MiniClock` and `MiniChip`** (7 and 4 files). The ring and the chips: both
   are small in area and both are on nearly every screen, and `MiniChip` already
   reads the theme for its shape, so the accent is the same read one line up.
3. **`MiniAction` and `MiniToken`** (5 and 2 files). The primary button and the
   pieces. `MiniToken` takes its colour as a parameter already, so the callers
   decide; the default is what needs to become the theme's.
4. **`MiniChain`** (1 file). The newest link only, and only مين أنا uses it.

## The trap that cost tonight

`MiniPlate` reads the theme from the context where it is *built*, which is below
`MiniIntroReplay`'s scope, so it works. A reader written as a getter on a
screen's State reads the State's own context, which is *above* that scope, and
falls back silently to the app's tokens: that is how the turn-accent delta moved
12,109 pixels on مين أنا without one of them being the game's colour. Any change
here has to be proved by a capture where the word is the game's colour, not by a
byte count.
