import 'dart:convert';
import 'dart:io';

import 'package:family_quiz/app/app.dart';
import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/bootstrap.dart';
import 'package:family_quiz/app/routes.dart';
import 'package:family_quiz/core/bank/bank_images.dart';
import 'package:family_quiz/core/bank/bank_loader.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/file_bank_source.dart';
import 'package:family_quiz/core/modes/mode_registrations.dart';
import 'package:family_quiz/core/modes/mode_registry.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/referee/referee_figure.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The real bank shipped in the app. Tests run from the package root.
const String kBankAssetPath = 'assets/bank/bank.json';

/// The shipped registry, for tests that need an AppState without booting.
ModeRegistry buildRegistryForTest() => buildModeRegistry();

QuestionBank loadRealBank() {
  return BankLoader.parse(File(kBankAssetPath).readAsStringSync(), origin: kBankAssetPath);
}

Future<AppState> loadRealAppState() {
  return AppBootstrap.run(source: const FileBankSource(kBankAssetPath));
}

/// Loads every font the app declares, including MaterialIcons, so widget tests
/// and goldens render real glyphs and real icons instead of placeholder boxes.
Future<void> loadTestFonts() async {
  stubAudioPlugin();
  // The host breathes, and a widget that schedules a frame for ever makes
  // `pumpAndSettle` hang until it times out. Every screen he stands on is
  // pumped and settled by these tests, so the suite gets a still host; the
  // referee's own frame test turns motion back on for itself.
  //
  // THE RULE, because a lane paid three runs to learn it: `pumpAndSettle` is
  // only legal where no host is visible or where this flag is off. Anywhere
  // else it waits for a ticker that never stops - the setup screen included,
  // which is the one people assume is safe because nothing on it "animates".
  // Fixed pumps only, everywhere a host stands.
  RefereeFigure.motionEnabled = false;
  final String manifest = await rootBundle.loadString('FontManifest.json');
  final List<dynamic> families = jsonDecode(manifest) as List<dynamic>;
  for (final dynamic family in families) {
    final Map<String, dynamic> entry = family as Map<String, dynamic>;
    final FontLoader loader = FontLoader(entry['family'] as String);
    for (final dynamic font in entry['fonts'] as List<dynamic>) {
      loader.addFont(rootBundle.load((font as Map<String, dynamic>)['asset'] as String));
    }
    await loader.load();
  }
}

/// The real picture resolver: the refs the app actually ships, read once.
///
/// Loaded in [prepareTestApp] because reading the asset manifest is async and
/// cannot happen inside a `testWidgets` body.
BankImages? _testImages;

BankImages get testImages => _testImages ?? BankImageResolver(bundledRefs: const <String>{});

Future<void> loadTestImages() async {
  _testImages = BankImageResolver(bundledRefs: await BankImageResolver.loadBundledRefs());
}

/// Loads fonts, the picture resolver and the real bank once per file, outside
/// the fake-async test zone. Real file I/O never completes inside `testWidgets`,
/// so this must run in `setUpAll`.
Future<AppState> prepareTestApp() async {
  await loadTestFonts();
  await loadTestImages();
  return loadRealAppState();
}

/// Phone-sized viewport (412 x 915 dp, the Pixel-class size the design is drawn
/// against) and a settled app.
///
/// The seat store defaults to one already holding a choice, so a test that is
/// about the home screen does not get the first-launch picker pushed over it.
/// Pass an empty store to test that picker.
Future<void> pumpPhoneApp(WidgetTester tester, AppState state, {SeatStore? seatStore}) async {
  tester.view.physicalSize = const Size(824, 1830);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final SeatStore store = seatStore ?? MemorySeatStore();
  if (seatStore == null) {
    await store.write(AppRoutes.familySeat, const SeatCharacter(id: CharacterId.girl, name: null));
  }

  await tester.pumpWidget(FamilyQuizApp(state: state, seatStore: store));
  await tester.pumpAndSettle();
}

/// Decodes every image already in the tree and repaints, so a golden captures
/// the picture itself instead of an empty box. `Image.asset` loads its bytes
/// asynchronously, and a plain `pump()` only ever sees the frame before that, so
/// an image golden can pass green while showing nothing.
///
/// Owner: foundation (this file). Kept here so every future image golden gets it
/// for free; the quiz goldens are its first caller.
Future<void> settleImages(WidgetTester tester) async {
  final Iterable<Element> elements = find.byType(Image).evaluate();
  if (elements.isEmpty) {
    return;
  }
  await tester.runAsync(() async {
    for (final Element element in elements) {
      final Image image = element.widget as Image;
      await precacheImage(image.image, element);
    }
  });
  await tester.pump();
}

/// Answers the audioplayers channels, which have no implementation in a test.
///
/// A screen that touches sound opens the plugin's global channel, and an
/// unanswered channel throws `MissingPluginException` from an async stream: that
/// error fails the whole test before the assertion it was written for, so a
/// golden could go red for a reason that has nothing to do with the screen. It
/// is called from [loadTestFonts] because every widget suite already awaits that
/// first, and a suite that never builds a widget must not get a binding it did
/// not ask for: a plain `test()` that opens a real socket needs the real one.
void stubAudioPlugin() {
  final TestDefaultBinaryMessenger messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  for (final String name in <String>[
    'xyz.luan/audioplayers.global',
    'xyz.luan/audioplayers.global/events',
  ]) {
    messenger.setMockMethodCallHandler(MethodChannel(name), (MethodCall call) async => null);
  }
}
