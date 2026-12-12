# Changelog

## 0.1.0 — skeleton

- Flutter app shell: `FamilyQuizApp`, `AppScope`, bootstrap that loads the bank before the first frame.
- Mode registry + one-line registration (`lib/core/modes/mode_registrations.dart`); three modes registered (كويز العيلة، المليونير، مينيجيمز).
- Navigation home ↔ mode with system back, shared `ModeHost` chrome.
- Theme tokens (warm dark palette, 4pt spacing, radii, motion), Arabic type scale, bundled Cairo + Baloo Bhaijaan 2, RTL forced at the root.
- Bank loader: parses the real v449 bank (5,301 questions, 21 categories), exposes filtering by category and tier, tolerant row handling, `QuestionDeck` for no-repeat draws.
- Home screen with three mode cards, bank footer, staggered entrance.
- 40 unit/widget/theme tests + 2 golden images; CI workflow producing a debug APK.
