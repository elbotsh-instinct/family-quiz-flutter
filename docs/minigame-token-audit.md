# Where a play screen hardcodes what its theme already owns

A read-only audit. Line numbers are from the tree at 3e328f0. Nothing here is
changed; the lane does the edits.

| game | corner | border | step | arrive | hero | weight | body | accent |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| road | AppRadius.sm (10) | 2 | 220ms | easeOutCubic | 96 | w800 | 18 | 0xFF8AAE74 |
| tf | 8 | 2 | 180ms | easeOutQuart | 44 | w700 | 20 | 0xFF5FA8AE |
| buzz | pill (999) | 2 | 120ms | easeOutExpo | 120 | w800 | 18 | 0xFFD9614F |
| bid | AppRadius.md (16) | 2 | 160ms | easeOutBack | 104 | w800 | 18 | brass |
| mara | AppRadius.xl (28) | 1 | 320ms | easeOutSine | 56 | w700 | 18 | 0xFFB07FC0 |
| chain | 4 | 2 | 140ms | easeOutCubic | 88 | w900 | 18 | 0xFFC98B3E |
| who | AppRadius.lg (22) | 1.5 | 280ms | easeOutSine | 72 | w700 | 18 | 0xFF9DBA63 |
| bus | 3 | 1.5 | 150ms | easeOutQuad | 116 | w900 | 16 | 0xFF6A8FC0 |

Three facts decide most of the list.

1. **Seven of eight games have their own accent, and no screen paints it.**
   `MiniTheme.accent` comes from `kMiniIdentities[id].accent`: a distinct colour
   for seven games, brass only for المزايدة. Every screen paints
   `AppColors.brass`, so eight games share one gold. This is the largest block
   in the list and the one a player would notice first.

2. **The corner is what makes a plate belong to its game.** A plate that reads the
   theme changes shape per game (3 paper, 4 chain, 8 desk, 16 auction, 22 who, 28
   mara, pill buzz). A plate that hardcodes AppRadius.md is the same shape in all
   eight, which is most of why four screens looked themed and four did not.

3. **`turn_duel_screen.dart` serves two games.** It picks `mara` or `chain` by
   `widget.kind` (line 272), so its hardcoded tokens are measured against two
   themes whose values are far apart: corner 28 against 4, step 320 against 140,
   hero 56 against 88, weight w700 against w900. A constant there is wrong for
   one of the two games whatever it is set to, and it has to read the theme at
   runtime.


## الطريق — `lib/features/minigames/road/road_screen.dart`

**Corners** — 6 lines, 4 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 359 | `AppRadius.md` | theme corner AppRadius.sm (10) | differs |
| 417 | `AppRadius.sm` | theme corner AppRadius.sm (10) | same |
| 533 | `AppRadius.md` | theme corner AppRadius.sm (10) | differs |
| 672 | `AppRadius.md` | theme corner AppRadius.sm (10) | differs |
| 787 | `AppRadius.sm` | theme corner AppRadius.sm (10) | same |
| 828 | `AppRadius.md` | theme corner AppRadius.sm (10) | differs |

**Type** — 1 lines, 1 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 588 | `fontSize 14` | hero 96 | differs |

**Motion** — 1 lines, 1 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 228 | `700ms` | step 220ms | differs |

**Brass where the theme has an accent** — 17 lines, 17 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 357 | `? AppColors.brass.withValues(alpha: 0.10)` | theme accent 0xFF8AAE74 | differs |
| 360 | `border: Border.all(color: onTurn ? AppColors.brassDeep : AppColors.hairline),` | theme accent 0xFF8AAE74 | differs |
| 372 | `color: onTurn ? AppColors.brassSoft : AppColors.creamDim,` | theme accent 0xFF8AAE74 | differs |
| 379 | `color: onTurn ? AppColors.brass : AppColors.creamMuted,` | theme accent 0xFF8AAE74 | differs |
| 451 | `color: mark == game.trackLength ? AppColors.brass : AppColors.hairlineStrong,` | theme accent 0xFF8AAE74 | differs |
| 534 | `side: BorderSide(color: AppColors.brassDeep.withValues(alpha: 0.55)),` | theme accent 0xFF8AAE74 | differs |
| 546 | `style: AppTypography.textTheme.titleLarge?.copyWith(color: AppColors.brassSoft),` | theme accent 0xFF8AAE74 | differs |
| 587 | `color: AppColors.brass,` | theme accent 0xFF8AAE74 | differs |
| 716 | `child: Container(width: 14, height: 1.5, color: AppColors.brassDeep),` | theme accent 0xFF8AAE74 | differs |
| 749 | `style: AppTypography.textTheme.displayMedium?.copyWith(color: AppColors.brassSof` | theme accent 0xFF8AAE74 | differs |
| 785 | `? AppColors.brass.withValues(alpha: 0.12)` | theme accent 0xFF8AAE74 | differs |
| 788 | `border: Border.all(color: isWinner ? AppColors.brassDeep : AppColors.hairline),` | theme accent 0xFF8AAE74 | differs |
| 797 | `color: isWinner ? AppColors.brass : AppColors.creamMuted,` | theme accent 0xFF8AAE74 | differs |
| 816 | `style: AppTypography.textTheme.labelMedium?.copyWith(color: AppColors.brass),` | theme accent 0xFF8AAE74 | differs |
| 826 | `color: primary ? AppColors.brass.withValues(alpha: 0.18) : AppColors.surfaceHigh` | theme accent 0xFF8AAE74 | differs |
| 829 | `side: BorderSide(color: primary ? AppColors.brass : AppColors.hairlineStrong),` | theme accent 0xFF8AAE74 | differs |
| 840 | `color: primary ? AppColors.brassSoft : AppColors.creamDim,` | theme accent 0xFF8AAE74 | differs |

**Surfaces and ink** — 6 lines, 0 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 358 | `: AppColors.surface.withValues(alpha: 0.55),` | theme material / ground / ink | check |
| 421 | `colors: <Color>[AppColors.inkClear, AppColors.ink, AppColors.inkClear],` | theme material / ground / ink | check |
| 531 | `color: AppColors.surfaceHigh,` | theme material / ground / ink | check |
| 651 | `Color fill = AppColors.surfaceHigh;` | theme material / ground / ink | check |
| 786 | `: AppColors.surface.withValues(alpha: 0.5),` | theme material / ground / ink | check |
| 826 | `color: primary ? AppColors.brass.withValues(alpha: 0.18) : AppColors.surfaceHigh` | theme material / ground / ink | check |


## صح أو غلط بالسرعة — `lib/features/minigames/tf/tf_screen.dart`

**Corners** — 4 lines, 4 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 431 | `AppRadius.md` | theme corner 8 | differs |
| 494 | `AppRadius.md` | theme corner 8 | differs |
| 574 | `AppRadius.md` | theme corner 8 | differs |
| 644 | `AppRadius.md` | theme corner 8 | differs |

**Type**: none.

**Motion** — 1 lines, 1 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 144 | `1500ms` | step 180ms | differs |

**Brass where the theme has an accent** — 10 lines, 10 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 305 | `AppTypography.textTheme.labelSmall!.copyWith(color: AppColors.brass);` | theme accent 0xFF5FA8AE | differs |
| 429 | `? AppColors.brass.withValues(alpha: 0.12)` | theme accent 0xFF5FA8AE | differs |
| 433 | `color: isWinner ? AppColors.brass : AppColors.hairline,` | theme accent 0xFF5FA8AE | differs |
| 454 | `color: isWinner ? AppColors.brassSoft : AppColors.cream,` | theme accent 0xFF5FA8AE | differs |
| 463 | `color: isWinner ? AppColors.brass : AppColors.cream,` | theme accent 0xFF5FA8AE | differs |
| 531 | `color: AppColors.brass,` | theme accent 0xFF5FA8AE | differs |
| 614 | `style: AppTypography.textTheme.displayMedium?.copyWith(color: AppColors.brassSof` | theme accent 0xFF5FA8AE | differs |
| 642 | `color: primary ? AppColors.brass.withValues(alpha: 0.18) : AppColors.surfaceHigh` | theme accent 0xFF5FA8AE | differs |
| 645 | `side: BorderSide(color: primary ? AppColors.brass : AppColors.hairlineStrong),` | theme accent 0xFF5FA8AE | differs |
| 656 | `color: primary ? AppColors.brassSoft : AppColors.creamDim,` | theme accent 0xFF5FA8AE | differs |

**Surfaces and ink** — 3 lines, 0 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 430 | `: AppColors.surface.withValues(alpha: 0.6),` | theme material / ground / ink | check |
| 493 | `color: AppColors.surface.withValues(alpha: 0.94),` | theme material / ground / ink | check |
| 642 | `color: primary ? AppColors.brass.withValues(alpha: 0.18) : AppColors.surfaceHigh` | theme material / ground / ink | check |


## سؤال السرعة — `lib/features/minigames/buzz/buzz_screen.dart`

**Corners** — 4 lines, 4 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 639 | `AppRadius.md` | theme corner AppRadius.pill (999) | differs |
| 711 | `AppRadius.lg` | theme corner AppRadius.pill (999) | differs |
| 875 | `AppRadius.md` | theme corner AppRadius.pill (999) | differs |
| 907 | `AppRadius.md` | theme corner AppRadius.pill (999) | differs |

**Type**: none.

**Motion** — 1 lines, 1 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 160 | `700ms` | step 120ms | differs |

**Brass where the theme has an accent** — 20 lines, 20 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 313 | `color: AppColors.brassSoft,` | theme accent 0xFFD9614F | differs |
| 416 | `color: AppColors.brassSoft,` | theme accent 0xFFD9614F | differs |
| 460 | `color: AppColors.brassSoft,` | theme accent 0xFFD9614F | differs |
| 484 | `color: AppColors.brass,` | theme accent 0xFFD9614F | differs |
| 581 | `color: AppColors.brassSoft,` | theme accent 0xFFD9614F | differs |
| 655 | `? AppColors.brassSoft` | theme accent 0xFFD9614F | differs |
| 673 | `color: AppColors.brass,` | theme accent 0xFFD9614F | differs |
| 695 | `? AppColors.brass` | theme accent 0xFFD9614F | differs |
| 696 | `: AppColors.brassDeep.withValues(alpha: 0.6);` | theme accent 0xFFD9614F | differs |
| 698 | `? AppColors.brass.withValues(alpha: 0.16)` | theme accent 0xFFD9614F | differs |
| 700 | `? AppColors.brass.withValues(alpha: 0.12)` | theme accent 0xFFD9614F | differs |
| 758 | `: AppColors.brassSoft,` | theme accent 0xFFD9614F | differs |
| 776 | `color: AppColors.brass,` | theme accent 0xFFD9614F | differs |
| 835 | `color: AppColors.brassSoft,` | theme accent 0xFFD9614F | differs |
| 847 | `color: AppColors.brass,` | theme accent 0xFFD9614F | differs |
| 872 | `? AppColors.brass.withValues(alpha: 0.18)` | theme accent 0xFFD9614F | differs |
| 877 | `color: primary ? AppColors.brass : AppColors.hairlineStrong,` | theme accent 0xFFD9614F | differs |
| 890 | `color: primary ? AppColors.brassSoft : AppColors.creamDim,` | theme accent 0xFFD9614F | differs |
| 945 | `color: AppColors.brassSoft,` | theme accent 0xFFD9614F | differs |
| 964 | `color: AppColors.brass,` | theme accent 0xFFD9614F | differs |

**Surfaces and ink** — 3 lines, 0 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 638 | `color: AppColors.surface.withValues(alpha: 0.6),` | theme material / ground / ink | check |
| 701 | `: AppColors.surfaceRaised.withValues(alpha: 0.9);` | theme material / ground / ink | check |
| 873 | `: AppColors.surfaceHigh,` | theme material / ground / ink | check |


## المزايدة — `lib/features/minigames/bid/bid_screen.dart`

**Corners** — 8 lines, 3 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 763 | `AppRadius.md` | theme corner AppRadius.md (16) | same |
| 825 | `AppRadius.md` | theme corner AppRadius.md (16) | same |
| 856 | `AppRadius.pill` | theme corner AppRadius.md (16) | differs |
| 903 | `AppRadius.sm` | theme corner AppRadius.md (16) | differs |
| 929 | `AppRadius.sm` | theme corner AppRadius.md (16) | differs |
| 961 | `AppRadius.md` | theme corner AppRadius.md (16) | same |
| 1028 | `AppRadius.md` | theme corner AppRadius.md (16) | same |
| 1052 | `AppRadius.md` | theme corner AppRadius.md (16) | same |

**Type** — 1 lines, 1 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 402 | `fontSize 72` | hero 104 | differs |

**Motion**: none.

**Brass where the theme has an accent** — 18 lines, 0 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 354 | `color: AppColors.brassSoft,` | theme accent AppColors.brass | same |
| 405 | `color: AppColors.brassSoft,` | theme accent AppColors.brass | same |
| 489 | `color: latest ? AppColors.brassSoft : AppColors.creamDim,` | theme accent AppColors.brass | same |
| 496 | `color: latest ? AppColors.brass : AppColors.creamMuted,` | theme accent AppColors.brass | same |
| 603 | `: AppColors.brass,` | theme accent AppColors.brass | same |
| 760 | `? AppColors.brass.withValues(alpha: 0.12)` | theme accent AppColors.brass | same |
| 764 | `side: BorderSide(color: lit ? AppColors.brass : AppColors.hairline),` | theme accent AppColors.brass | same |
| 777 | `color: lit ? AppColors.brassSoft : AppColors.creamMuted,` | theme accent AppColors.brass | same |
| 823 | `color: AppColors.brass.withValues(alpha: 0.18),` | theme accent AppColors.brass | same |
| 826 | `side: const BorderSide(color: AppColors.brass),` | theme accent AppColors.brass | same |
| 840 | `color: AppColors.brassSoft,` | theme accent AppColors.brass | same |
| 927 | `color: AppColors.brass.withValues(alpha: 0.18),` | theme accent AppColors.brass | same |
| 930 | `side: const BorderSide(color: AppColors.brass),` | theme accent AppColors.brass | same |
| 943 | `color: AppColors.brassSoft,` | theme accent AppColors.brass | same |
| 1004 | `color: AppColors.brassSoft,` | theme accent AppColors.brass | same |
| 1026 | `color: AppColors.brass.withValues(alpha: 0.18),` | theme accent AppColors.brass | same |
| 1029 | `side: const BorderSide(color: AppColors.brass),` | theme accent AppColors.brass | same |
| 1040 | `color: AppColors.brassSoft,` | theme accent AppColors.brass | same |

**Surfaces and ink** — 4 lines, 0 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 761 | `: AppColors.surface.withValues(alpha: 0.6),` | theme material / ground / ink | check |
| 854 | `: AppColors.surfaceHigh,` | theme material / ground / ink | check |
| 901 | `color: AppColors.surfaceHigh,` | theme material / ground / ink | check |
| 1050 | `color: AppColors.surfaceHigh,` | theme material / ground / ink | check |


## أتوبيس — `lib/features/minigames/bus/bus_screen.dart`

**Corners** — 1 lines, 1 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 545 | `AppRadius.sm` | theme corner 3 | differs |

**Type**: none.

**Motion** — 3 lines, 1 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 363 | `150ms` | step 150ms | same |
| 364 | `Curves.easeOutQuad` | arrive Curves.easeOutQuad | same |
| 365 | `Curves.easeInQuad` | arrive Curves.easeOutQuad | differs |

**Brass where the theme has an accent** — 9 lines, 9 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 278 | `style: AppTypography.textTheme.titleMedium?.copyWith(color: AppColors.brassSoft)` | theme accent 0xFF6A8FC0 | differs |
| 369 | `color: AppColors.brass.withValues(alpha: 0.16),` | theme accent 0xFF6A8FC0 | differs |
| 371 | `border: Border.all(color: AppColors.brass, width: edge),` | theme accent 0xFF6A8FC0 | differs |
| 382 | `color: AppColors.brassSoft,` | theme accent 0xFF6A8FC0 | differs |
| 511 | `style: AppTypography.textTheme.titleMedium?.copyWith(color: AppColors.brass),` | theme accent 0xFF6A8FC0 | differs |
| 571 | `style: AppTypography.textTheme.headlineMedium?.copyWith(color: AppColors.brassSo` | theme accent 0xFF6A8FC0 | differs |
| 595 | `color: winner == i ? AppColors.brassSoft : AppColors.creamDim,` | theme accent 0xFF6A8FC0 | differs |
| 602 | `color: winner == i ? AppColors.brass : AppColors.creamMuted,` | theme accent 0xFF6A8FC0 | differs |
| 614 | `style: AppTypography.textTheme.titleMedium?.copyWith(color: AppColors.brass),` | theme accent 0xFF6A8FC0 | differs |

**Surfaces and ink** — 2 lines, 0 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 420 | `color: AppColors.surfaceHigh,` | theme material / ground / ink | check |
| 543 | `color: value == 0 ? AppColors.surfaceHigh : tint.withValues(alpha: 0.22),` | theme material / ground / ink | check |


## مين أنا — `lib/features/minigames/who/who_screen.dart`

**Corners** — 2 lines, 2 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 461 | `AppRadius.pill` | theme corner AppRadius.lg (22) | differs |
| 543 | `AppRadius.sm` | theme corner AppRadius.lg (22) | differs |

**Type**: none.

**Motion**: none.

**Brass where the theme has an accent** — 15 lines, 15 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 217 | `color: AppColors.brassSoft,` | theme accent 0xFF9DBA63 | differs |
| 290 | `color: AppColors.brassSoft,` | theme accent 0xFF9DBA63 | differs |
| 334 | `style: style.copyWith(fontSize: size, color: AppColors.brassSoft),` | theme accent 0xFF9DBA63 | differs |
| 385 | `style: style.copyWith(fontSize: size, height: 1, color: AppColors.brassSoft),` | theme accent 0xFF9DBA63 | differs |
| 393 | `style: AppTypography.textTheme.titleMedium?.copyWith(color: AppColors.brass),` | theme accent 0xFF9DBA63 | differs |
| 459 | `? AppColors.brass.withValues(alpha: 0.14)` | theme accent 0xFF9DBA63 | differs |
| 462 | `border: Border.all(color: onTurn ? AppColors.brassDeep : AppColors.hairlineStron` | theme accent 0xFF9DBA63 | differs |
| 471 | `color: onTurn ? AppColors.brassSoft : AppColors.creamDim,` | theme accent 0xFF9DBA63 | differs |
| 479 | `color: onTurn ? AppColors.brass : AppColors.creamMuted,` | theme accent 0xFF9DBA63 | differs |
| 507 | `color: winner == i ? AppColors.brassSoft : AppColors.creamDim,` | theme accent 0xFF9DBA63 | differs |
| 514 | `color: winner == i ? AppColors.brass : AppColors.creamMuted,` | theme accent 0xFF9DBA63 | differs |
| 526 | `style: AppTypography.textTheme.titleMedium?.copyWith(color: AppColors.brass),` | theme accent 0xFF9DBA63 | differs |
| 542 | `color: AppColors.brass.withValues(alpha: 0.18),` | theme accent 0xFF9DBA63 | differs |
| 544 | `border: Border.all(color: AppColors.brass),` | theme accent 0xFF9DBA63 | differs |
| 550 | `color: AppColors.brassSoft,` | theme accent 0xFF9DBA63 | differs |

**Surfaces and ink** — 1 lines, 0 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 460 | `: AppColors.surface.withValues(alpha: 0.7),` | theme material / ground / ink | check |


## الذكر بالدور وأطول سلسلة — `lib/features/minigames/turn/turn_duel_screen.dart`

**Corners** — 4 lines, 4 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 659 | `AppRadius.sm` | theme corner AppRadius.xl (28) / 4 | differs |
| 697 | `AppRadius.lg` | theme corner AppRadius.xl (28) / 4 | differs |
| 795 | `AppRadius.lg` | theme corner AppRadius.xl (28) / 4 | differs |
| 1007 | `AppRadius.md` | theme corner AppRadius.xl (28) / 4 | differs |

**Type**: none.

**Motion**: none.

**Brass where the theme has an accent** — 17 lines, 17 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 341 | `color: AppColors.brassSoft,` | theme accent 0xFFB07FC0 / 0xFFC98B3E | differs |
| 345 | `color: AppColors.brassSoft,` | theme accent 0xFFB07FC0 / 0xFFC98B3E | differs |
| 568 | `color: AppColors.brassSoft,` | theme accent 0xFFB07FC0 / 0xFFC98B3E | differs |
| 657 | `? AppColors.brass.withValues(alpha: 0.22)` | theme accent 0xFFB07FC0 / 0xFFC98B3E | differs |
| 661 | `color: current ? AppColors.brass : AppColors.hairline,` | theme accent 0xFFB07FC0 / 0xFFC98B3E | differs |
| 677 | `? AppColors.brassSoft` | theme accent 0xFFB07FC0 / 0xFFC98B3E | differs |
| 751 | `color: accent ? AppColors.brass : AppColors.hairlineStrong,` | theme accent 0xFFB07FC0 / 0xFFC98B3E | differs |
| 759 | `color: accent ? AppColors.brassSoft : AppColors.creamDim,` | theme accent 0xFFB07FC0 / 0xFFC98B3E | differs |
| 793 | `? AppColors.brass.withValues(alpha: 0.10)` | theme accent 0xFFB07FC0 / 0xFFC98B3E | differs |
| 797 | `color: onTurn ? AppColors.brass : AppColors.hairline,` | theme accent 0xFFB07FC0 / 0xFFC98B3E | differs |
| 815 | `color: onTurn ? AppColors.brassSoft : AppColors.creamMuted,` | theme accent 0xFFB07FC0 / 0xFFC98B3E | differs |
| 825 | `color: AppColors.brass,` | theme accent 0xFFB07FC0 / 0xFFC98B3E | differs |
| 899 | `color: AppColors.brass,` | theme accent 0xFFB07FC0 / 0xFFC98B3E | differs |
| 953 | `color: AppColors.brassSoft,` | theme accent 0xFFB07FC0 / 0xFFC98B3E | differs |
| 998 | `? AppColors.brass` | theme accent 0xFFB07FC0 / 0xFFC98B3E | differs |
| 1004 | `? AppColors.brass.withValues(alpha: 0.18)` | theme accent 0xFFB07FC0 / 0xFFC98B3E | differs |
| 1022 | `? AppColors.brassSoft` | theme accent 0xFFB07FC0 / 0xFFC98B3E | differs |

**Surfaces and ink** — 3 lines, 0 of them differ from the theme

| line | hardcoded | theme offers | differs |
| --- | --- | --- | --- |
| 658 | `: AppColors.surface.withValues(alpha: 0.45 * (1 - fade)),` | theme material / ground / ink | check |
| 794 | `: AppColors.surface.withValues(alpha: 0.5),` | theme material / ground / ink | check |
| 1005 | `: AppColors.surfaceHigh,` | theme material / ground / ink | check |


## Start here

Ordered by how much of the screen's look it changes per line of edit:

1. **The accent.** Every `AppColors.brass` in a mini-game screen is a line where
   the game's own accent belongs. Seven screens, 106 lines. Nothing else in this
   list changes as much of the screen, and nothing else is as mechanical: the
   replacement is `MiniThemeScope.maybeOf(context)?.accent ?? AppColors.brass`.
   المزايدة is the one screen where the value is brass already, so its 18 lines
   are a rename with no visible change and can be done last or not at all.
2. **The corners.** 29 lines across the seven screens, 22 of which differ from
   the theme's corner. Most are `AppRadius.md` on a plate or a chip that should be
   the game's shape. This is the difference between a screen that reads as themed
   and one that does not.
3. **The motion.** A handful of `AppMotion.base` / `AppMotion.standard` and
   literal durations where the theme has a step and an arrive curve. Small in
   count, and the ones that matter are the ones a player watches: a piece moving,
   a number landing, a verdict arriving.
4. **The type.** Four literal sizes and a few weights. The road's `fontSize: 14`
   on the tag is the only literal size that is a deliberate, recent decision, and
   it should stay a literal unless the theme grows a caption size. The weights
   that already equal the theme's are the ones that wasted time tonight: they look
   like theme work and change nothing.
5. **The surfaces.** `AppColors.surface*` and `AppColors.ink` on plates that sit
   inside a themed room. These are the least visible and the most likely to be
   the same number as the theme's material, so they go last, and each one needs
   the eye rather than the value.
