Native Flutter build of the family quiz game. This repository ships the app that goes on the
phone. The HTML game in `elbotsh-instinct/family-quiz-bank` keeps shipping on its own and its
code is untouched by this project, though both now play the same question bank: the app was three
bank versions behind and now carries v493.

Current release: **0.1.4+5**. كويز العيلة is complete and playable. المليونير and مينيجيمز are
registered modes whose screens are still placeholder cards — the seam is there, the game is not —
and they are next. The bank is v493 with 5,316 questions across 21 categories, and 162 pictures
are bundled.

## Proving the tree

One command, and it is the only one that counts:

```
./tool/verify.sh
```

It runs `flutter analyze`, then the whole suite with the goldens included, then
prints a line you can read:

```
core          194 passed   0 failed   0 skipped    0 goldens  of  194
...
TOTAL         669 passed   0 failed   0 skipped   76 goldens  of  669
VERDICT      OK: 669 tests, none failed, 76 goldens drawn
```

Three things make that line worth trusting, and they are the reason not to run
`flutter test` by hand instead:

- The golden tag is **not** skipped in `dart_test.yaml`, so a plain `flutter test`
  draws every golden screen too. It used to be skipped, which meant a green run
  covered no golden at all, and lanes quoting "goldens pass" from it were
  quoting a command that ran none.
- The script fails when zero golden cases ran. A suite that passes because
  nothing was drawn is the failure mode this exists to catch.
- The script fails when anything is skipped except `live`, which talks to the
  published site over the network. A new skip cannot arrive quietly.

The rule, not a detail: **a partial run is never a pass.** `./tool/verify.sh
--only <chunk>` prints `VERDICT PARTIAL` and exits non-zero, so a chunk run
cannot be quoted as proof of the tree. The same holds for the golden count: if
it ever prints zero, the command fails rather than reporting a green.

Goldens are rendered at the Flutter version pinned in `.fvmrc` (3.50.3). A run
on another version may draw different pixels; that is a version difference to
settle, not a golden to re-render.

## One lane, one worktree

Several lanes work on this repository at once. They share a git object store, not a
working tree.

- **Each lane gets its own worktree for its own branch:**

  ```
  git worktree add /tmp/<lane> <branch>
  ```

  The main checkout belongs to the repo owner. A lane that checks out a different
  branch inside it moves the ground under everyone else working there.
- **No lane runs `rebase`, `reset`, `stash`, `checkout -f`, `clean` or any other
  state-clearing command on a branch it did not create in that run.** A foreign
  rebase state (`git status` saying "currently rebasing" over a tree you did not
  rebase) is reported to the owner, not cleared. Today a lane found the shared
  checkout mid-rebase, with `.git/rebase-merge` holding an empty `head-name`,
  `orig-head` and `onto`; whoever started it could not be identified from the
  record, which is the whole cost of sharing one tree.
- **Uncommitted files a lane did not write are not its to move**, not even to
  stash and restore. Stashing somebody else's work is how a lane's fix ends up on
  another lane's branch.
- **See who is in what** before touching anything:

  ```
  git worktree list
  ```

  A worktree that is stale (detached HEAD, a branch that no longer exists) is the
  owner's to remove, not a lane's, unless the lane created it in that run.

## How this repository builds

The APK is not built from a source tree in this repository's history. It is built by GitHub Actions
from a git bundle carried in parts at the root.

Dispatch `.github/workflows/apk-from-bundle.yml` with the sha256 the reassembled bundle must have.
The workflow reassembles the bundle from the parts (`ls *family-quiz-main.bundle.part* | sort -t. -k3 -V`,
then `cat` in order), verifies that hash and refuses to continue if it does not match, builds the
APK from the bundle, and publishes the release plus `update.json` — the file the installed app's
updater reads.

**The parts.** `1-family-quiz-main.bundle.part0` through `4-...part3` are one git bundle split into
pieces of about 3.5 MB, because the browser upload page will not take a 14 MB file. The numeric
prefix is not decoration: the upload page adds it. Do not rename the parts to tidy them — the glob
and the sort depend on that shape, and a renamed set will not reassemble.

**The rule that matters.** Never add a part without removing the old set in the same change. The
workflow concatenates every file the glob matches, so three old parts and four new ones become seven
files that concatenate into nonsense and the sha256 check refuses. It fails loudly rather than
shipping a wrong build, but it costs a cycle. A part is replaced by uploading a file that produces
the same path, which is what the upload page's counter does.

**Where the app's source lives right now.** Only inside the parts. They reassemble to bundle commit
`580e777`, version 0.1.4, and that tree is not in this repository's history — neither was the v0.1.3
tree before it, `e77a33a`, which sits inside the same bundle as an ancestor. The parts are the only
copy of the app's source on the remote: if they are damaged and no other copy exists, the source is
gone.

**Recovering the source without any tooling from this repo.**

```bash
cat 1-*part0 2-*part1 3-*part2 4-*part3 > family-quiz-main.bundle
sha256sum family-quiz-main.bundle   # 47144f751c81c6cdfe6e713d8c1c602d149e08233be09f85cf809a2d7b4aac96  (0.1.4)
git clone family-quiz-main.bundle
```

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

- المليونير and مينيجيمز are registered with placeholder screens; only كويز العيلة is a finished game.
- Release signing still uses the debug keystore; a real keystore is needed
  before a store upload.
- No audio.
- The app's source lives only in the bundle parts described above, not in this
  repository's history.
