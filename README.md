# ليلة الألعاب — Flutter app

Native Flutter build of the family quiz game. This repository is the
**foundation**: app shell, navigation, theme, bank loading, mode registry, tests
and CI. It is not a port — the HTML game in `elbotsh-instinct/family-quiz-bank`
keeps shipping on its own and is untouched by this project.

Status: skeleton runs, three modes registered, bank loaded from the real
`bank.json` (v449, 5,301 questions, 21 categories). Mode screens are
placeholders waiting for their owners.

## Quick start

Flutter 3.50.3 / Dart 3.14.3.

```bash
flutter pub get
flutter analyze                     # must be clean, CI uses --fatal-infos
flutter test --exclude-tags golden  # unit + widget tests, ~5s
flutter run -d chrome               # fastest loop
flutter run -d <android-device>
```

Builds:

```bash
flutter build apk --debug           # installable debug APK
flutter build apk --release         # signed with debug keys until a keystore exists
flutter build appbundle --release   # Play Store upload
flutter build web --release         # web build (same widget tree)
```

Visual regression (golden images at 412×915):

```bash
flutter test --update-goldens test/visual
# then open test/visual/goldens/home_android.png and look at it
```

CI (`.github/workflows/ci.yml`) runs format check → analyze → tests → debug APK
and uploads the APK as an artifact.

## Layout

```
lib/
  main.dart                     boot: load bank, run app
  app/                          shell: App widget, AppScope, bootstrap, routes
  core/
    bank/                       bank models, loader, sources, QuestionDeck
    modes/                      GameMode, ModeRegistry, registrations
    theme/                      tokens, typography, ThemeData
    l10n/                       shared Arabic strings, number formatting
    widgets/                    WarmBackground, ModeHost, ModePlaceholder, ornament
    app_info.dart               version shown in the UI
  features/
    home/                       home screen + header, mode card, bank footer
    quiz/                       mode 1 (placeholder)
    millionaire/                mode 2 (placeholder)
    minigames/                  mode 3 (placeholder)
assets/
  bank/bank.json                the real bank, same shape as the HTML game
  fonts/                        Cairo 400/600/800, Baloo 700
test/                           unit, widget, theme, golden tests
docs/                           contracts: ownership, mode, bank, tokens
```

## Ownership map

Three agents build in parallel on top of this tree. Stay inside your lane; the
shared shell is frozen.

| Area | Owner | Files |
| --- | --- | --- |
| Shell, theme, bank, registry, home | foundation (done) | `lib/main.dart`, `lib/app/**`, `lib/core/**`, `lib/features/home/**`, `test/support/**`, `docs/**`, `README.md` |
| Main board (كويز العيلة) | agent 1 | `lib/features/quiz/**`, `test/features/quiz/**` |
| Millionaire (المليونير) | agent 2 | `lib/features/millionaire/**`, `test/features/millionaire/**` |
| Mini-games (مينيجيمز) | agent 3 | `lib/features/minigames/**`, `test/features/minigames/**` |

The bank (`assets/bank/`) is shared and read-only; request changes instead.

Shared files nobody edits without asking:

- `lib/core/modes/mode_registrations.dart` (one line per mode; see below)
- `lib/core/theme/tokens.dart` (add a token only if a shade is truly missing)
- `lib/core/l10n/app_strings.dart` (shared shell copy only; put mode copy in your folder)
- `pubspec.yaml` (a new package is a decision for all three modes)
- `lib/core/bank/**` (contract; extend the model by request)

## The three seams

**1. A new mode is one line.** Subclass `GameMode`, put it in
`lib/features/<id>/`, then add one line to `mode_registrations.dart`. The home
screen, registry, navigation and tests pick it up automatically. Details:
`docs/mode-contract.md`.

**2. The bank is a contract, not a service.** `AppScope.of(context).bank` gives
a parsed `QuestionBank`; `bank.questions(category:, tier:)` is the read API and
`app.newDeck(seed:)` draws without repeats. Shape, formats and refresh steps:
`docs/bank-contract.md`.

**3. Design comes from tokens.** Colour, spacing, radii, motion and type live in
`lib/core/theme/`. No raw hex, no `Colors.*`, no magic font sizes. Palette,
contrast guarantees and RTL rules: `docs/design-tokens.md`.

## Arabic and RTL

- Every user-facing string is Arabic; `Locale('ar','EG')` and
  `Directionality.rtl` are forced at the root.
- Back arrows point right, trailing chevrons point left, numbers stay Western.
- Cairo for text, Baloo Bhaijaan 2 for display. Arabic line heights stay at or
  above 1.3 so descenders never collide.
- Fonts are bundled (no network font fetch, no missing glyphs offline).

## Testing

- `test/core/bank/bank_loader_test.dart` — parses the real 5k bank, checks ids,
  formats, tier filtering and the tolerant/strict split of the parser.
- `test/core/bank/question_deck_test.dart` — no-repeat drawing, seeds,
  exhaustion behaviour.
- `test/core/modes/mode_registry_test.dart` — registration contract, duplicate
  ids, lookup.
- `test/app/navigation_test.dart` — home renders, opens a mode, back returns,
  RTL + Arabic locale, degraded boot without a bank.
- `test/theme/tokens_test.dart` — contrast of every text colour on every
  surface, spacing scale, Arabic line heights, theme assembly.
- `test/visual/home_golden_test.dart` — 412×915 golden images, tagged `golden`
  and excluded from CI until a stable renderer baseline exists.

## Known gaps

- Mode screens are placeholders; the three mode agents replace them.
- Bank images (`fl/…`, `lm/…`, `rb/…`) are not bundled; the loader carries the
  paths, nothing renders them yet.
- No persistence yet (scores, seen questions across sessions) and no audio.
- Release signing still uses the debug keystore; a real keystore is needed
  before a store upload.
