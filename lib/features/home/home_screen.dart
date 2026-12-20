import 'dart:async';
import 'dart:io';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/routes.dart';
import 'package:family_quiz/core/app_info.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/content/content_checker.dart';
import 'package:family_quiz/core/content/content_pack_store.dart' show ContentPackStore;
import 'package:family_quiz/core/content/content_pack_store.dart' show HttpClientContentFetcher;
import 'package:family_quiz/core/content/content_source.dart';
import 'package:family_quiz/core/content/incremental_store.dart';
import 'package:family_quiz/core/l10n/app_strings.dart';
import 'package:family_quiz/core/l10n/numbers.dart';
import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/core/performance/frame_stats.dart';
import 'package:family_quiz/core/settings/settings_controller.dart';
import 'package:family_quiz/core/settings/settings_scope.dart';
import 'package:family_quiz/core/settings/settings_store.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/update/apk_identity.dart';
import 'package:family_quiz/core/update/apk_installer.dart';
import 'package:family_quiz/core/update/download_policy.dart';
import 'package:family_quiz/core/update/storage_probe.dart';
import 'package:family_quiz/core/update/update_checker.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/update_source.dart';
import 'package:family_quiz/core/update/update_store.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:family_quiz/core/widgets/game_ui.dart';
import 'package:family_quiz/core/widgets/mode_explain_page.dart';
import 'package:family_quiz/core/widgets/ornament.dart';
import 'package:family_quiz/core/widgets/warm_background.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:family_quiz/features/home/widgets/bank_footer.dart';
import 'package:family_quiz/features/home/widgets/home_header.dart';
import 'package:family_quiz/features/home/widgets/mode_band.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_resume.dart';
import 'package:family_quiz/features/update/content_updater.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:family_quiz/features/update/update_section.dart';
import 'package:family_quiz/features/update/whats_new.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// Where the family lands: three modes on the table, a warm room behind them,
/// and one line telling you which bank you are playing.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.seatStore,
    this.updates,
    this.content,
    this.installer,
    this.resumeStore,
  });

  /// Where the family's character choice is kept. Null means the app's own file
  /// store; tests pass one in memory.
  final SeatStore? seatStore;

  /// The update row's controller. Null means the real one, pointed at the
  /// published release; tests pass one with fakes so nothing reaches the network.
  final UpdateController? updates;

  /// The content pack updater. Null means the real one; tests pass a fake.
  final ContentUpdater? content;

  /// Where the unfinished night is read from. Null means the app's own file;
  /// tests pass one in memory so a resume can be tested without a disk.
  final QuizResumeStore? resumeStore;

  /// The seam that hands a downloaded APK to Android's installer. Null means
  /// the real method channel; tests pass one that records the call.
  final ApkInstaller? installer;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: AppMotion.entrance,
  );

  late final SeatStore _store = widget.seatStore ?? FileSeatStore();

  /// The unfinished night, if there is one. Read once per home visit and
  /// re-read after a game closes, so the card appears and disappears with
  /// the file it is drawn from.
  late final QuizResumeStore _resumeStore = widget.resumeStore ?? QuizResumeStore();
  QuizSnapshot? _resume;

  /// False when the saved night cannot be continued against this bank. The card
  /// still draws - the team names and the scores are still the family's - and
  /// says why instead of disappearing.
  bool _resumePlayable = true;
  bool _resumeChecked = false;

  late final UpdateController _updates = widget.updates ?? _buildUpdateController();

  /// The look-again clock while the app stays open.
  ///
  /// It ticks every minute and asks the controller whether a check is due,
  /// rather than being a fifteen-minute timer: a periodic timer does not fire
  /// while the process is suspended, so after a long background it would be late
  /// by however long the phone slept. A short tick that asks a schedule is right
  /// after a suspend and costs one comparison a minute.
  Timer? _checkTick;

  UpdateController _buildUpdateController() {
    final AppVersion current = AppVersion.parse(AppInfo.version);
    return UpdateController(
      current: current,
      currentBuild: AppInfo.buildNumber,
      // What survives a launch: the last check and the install Android was
      // handed. Without it the row cannot tell "the installer opened" from
      // "the update happened".
      store: UpdateStore.resolved(
        () async {
          final Directory base = await getApplicationSupportDirectory();
          return File('${base.path}/updates/state.json');
        },
      ),
      // Asked before anything is handed to Android: package id, versionCode and
      // the signing certificate, which the hash cannot prove.
      verifier: const PlatformApkVerifier(),
      // The room left on the phone, from Android. Without this the downloader's
      // space check would be a seam only a test fills in.
      freeBytes: (Directory _) => const PlatformStorageProbe().freeBytes(),
      checker: UpdateChecker(
        fetcher: const HttpClientContentFetcher(),
        manifestUrl: Uri.parse(kUpdateManifestUrl),
        current: current,
        currentBuild: AppInfo.buildNumber,
        abi: currentAbiName(),
      ),
      downloader: UpdateDownloader(
        directory: () async {
          final Directory base = await getApplicationSupportDirectory();
          return Directory('${base.path}/updates');
        },
        open: UpdateDownloader.httpOpener(),
        openFrom: UpdateDownloader.httpOpenerFrom(),
      ),
      installer: widget.installer ?? const PlatformApkInstaller(),
      // The phone's own answer about the connection, so "download on Wi-Fi
      // only" is a fact and not a promise.
      network: const PlatformNetworkStatus(),
    );
  }

  /// The family's stored character, once it has been read.
  SeatCharacter? _chosen;

  /// Set when the seat could not be read, so the entry can say so instead of
  /// pretending nobody has picked yet.
  bool _seatUnreadable = false;

  ContentUpdater? _content;

  /// Why the content path is off, when it could not be built. Null is the normal
  /// case; anything else is shown once, quietly, in the settings sheet.
  String? _contentProblem;

  /// When the content check last ran. Coming back to the app is the one moment a
  /// failed check can quietly become a success: the phone was in a pocket, or
  /// offline, when the launch ran. The retry is rate-limited so that switching
  /// apps a dozen times does not hammer the manifest.
  DateTime? _lastContentCheck;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_resumeChecked) {
      return;
    }
    _resumeChecked = true;
    unawaited(_loadResume());
  }

  /// The saved night, if the file exists.
  ///
  /// It used to be offered only when the saved file's bank version matched the
  /// one running, so an app update silently dropped a night a family had put
  /// down. It survives an update now: the game decides what can still be played
  /// with `QuizGame.canRestore`, and the card stays either way. A card that
  /// vanishes is the same loss as the round being dropped, only quieter.
  Future<void> _loadResume() async {
    final QuestionBank? bank = AppScope.of(context).bank;
    final QuizSnapshot? saved = await _resumeStore.read();
    if (!mounted) {
      return;
    }
    setState(() {
      _resume = saved;
      _resumePlayable = saved == null || bank == null || QuizGame.canRestore(bank, saved);
    });
  }

  /// Start over: the saved file goes, and the card with it.
  Future<void> _discardNight() async {
    await _resumeStore.clear();
    if (!mounted) {
      return;
    }
    setState(() {
      _resume = null;
      _resumePlayable = true;
    });
  }

  Future<void> _continueNight() async {
    final QuizSnapshot? saved = _resume;
    if (saved == null) {
      return;
    }
    await AppRoutes.openQuiz(context, resume: saved);
    if (!mounted) {
      return;
    }
    // The game clears the file when the night ends, so the card follows it.
    setState(() => _resume = null);
    await _loadResume();
  }

  @override
  void initState() {
    super.initState();
    _entrance.forward();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_startUp());
    unawaited(_startContent());
    // A newer build is looked for on every launch, quietly: it says something
    // only if there is an update to offer. Waiting for someone to press
    // "check" would make the app update only for people who remember to ask.
    // The install that was handed to Android last session is proven here, before
    // any check: a launch on the new build is the only proof there is.
    unawaited(_updates.confirmPendingInstall().then((_) => _updates.checkQuietly()));
    // The app is open, and it stays open for hours: this is the line that makes
    // it look again without waiting for the next process start.
    _checkTick = Timer.periodic(
      const Duration(minutes: 1),
      (Timer _) => unawaited(_updates.tick()),
    );
  }

  /// A newer pack is fetched quietly at launch. Nothing is said on the home
  /// screen: the row that reports it is in settings, and a check he did not ask
  /// for must never put a line in front of a player.
  Future<void> _startContent() async {
    _lastContentCheck = DateTime.now();
    try {
      final ContentUpdater updater = widget.content ?? await _buildContentUpdater();
      if (!mounted) {
        updater.dispose();
        return;
      }
      setState(() {
        _content = updater;
        _contentProblem = null;
      });
      await updater.run();
    } on Object catch (error) {
      // No directory, no store: the bundled game plays. That part is fine. What
      // is not fine is saying nothing about it - a phone whose content path never
      // started looks exactly like a phone with nothing newer to fetch, so the
      // reason goes to the log and the settings row says the path is off.
      debugPrint('content: the updater could not be built ($error), content updates are off');
      if (!mounted) {
        return;
      }
      setState(() => _contentProblem = '$error');
    }
  }

  /// Checks for content again on resume, unless the last attempt just ran.
  ///
  /// A failure is retried immediately, because that is the case where the row
  /// has something on screen to clear. A success waits ten minutes: the launch
  /// check already happened, and the only thing a faster retry would buy is
  /// traffic.
  Future<void> _recheckContent() async {
    final ContentUpdater? updater = _content;
    final DateTime? last = _lastContentCheck;
    final bool failed = updater?.view is UpdateFailed;
    if (!failed && last != null && DateTime.now().difference(last) < const Duration(minutes: 10)) {
      return;
    }
    if (updater == null) {
      await _startContent();
      return;
    }
    _lastContentCheck = DateTime.now();
    await updater.run();
  }

  Future<ContentUpdater> _buildContentUpdater() async {
    // Read from the shell before any await, so no BuildContext crosses a gap.
    final String currentVersion = AppScope.of(context).bank?.version ?? 'v0';
    final Directory base = await getApplicationSupportDirectory();
    return ContentUpdater(
      checker: ContentChecker(
        fetcher: const HttpClientContentFetcher(),
        manifestUrl: Uri.parse(kContentManifestUrl),
        currentVersion: currentVersion,
      ),
      store: ContentPackStore(
        root: Directory('${base.path}/content'),
        fetcher: const HttpClientContentFetcher(),
      ),
      // The split index first, in its own folder beside the packs so the two
      // layouts cannot write over each other. It answers while the publisher
      // has not written content-v2.json yet, and the zip above answers then.
      incremental: IncrementalContentStore(
        root: Directory('${base.path}/content/split'),
        fetcher: const HttpClientContentFetcher(),
        manifestUrl: Uri.parse(kContentIncrementalManifestUrl),
      ),
    );
  }

  /// Reads the seat, and opens the picker once when nobody has chosen yet.
  ///
  /// The board is never gated on this: if the seat cannot be read the family
  /// plays and can pick from the «أنت» entry.
  Future<void> _startUp() async {
    SeatCharacter? stored;
    bool readable = true;
    try {
      stored = await _store.read(AppRoutes.familySeat);
    } on Object {
      readable = false;
      if (mounted) {
        setState(() => _seatUnreadable = true);
      }
    }
    if (!mounted) {
      return;
    }
    setState(() => _chosen = stored);
    // Only ask when we know nobody has chosen. A seat we could not read is not
    // the same as an empty one: the entry says so on the board, and the family
    // opens the picker from there, rather than a modal appearing over a state
    // nobody understands.
    if (readable && stored == null) {
      await openCharacterPicker();
    }
  }

  Future<void> openCharacterPicker() async {
    await AppRoutes.openCharacterPicker(context, store: _store);
    if (!mounted) {
      return;
    }
    try {
      final SeatCharacter? chosen = await _store.read(AppRoutes.familySeat);
      if (mounted) {
        setState(() {
          _chosen = chosen;
          _seatUnreadable = false;
        });
      }
    } on Object {
      if (mounted) {
        setState(() => _seatUnreadable = true);
      }
    }
  }

  /// What the entry says.
  ///
  /// It used to fall back to the character's own label, which is the *shirt
  /// colour* - «أنت: عاجي» read like a name and was not one. A player is a name
  /// they typed; with no name the entry is an invitation to type one.
  String get _youLabel {
    if (_seatUnreadable) {
      return 'مش قادرين نقرا اسمك · دوس تكتبه من الأول';
    }
    final String? name = _chosen?.name;
    if (name == null || name.trim().isEmpty) {
      return 'اكتب اسمك';
    }
    return 'أنت: $name';
  }

  /// The frame meter, opened by a long-press on the build number.
  ///
  /// One line per screen, each with its worst frame and how many frames it
  /// contributed, plus one line to copy.
  ///
  /// The worst frame is the one that matters - a hundred good frames and one
  /// 40 ms frame is a stutter the player sees, and an average hides it. The
  /// label is what makes it usable: a 27 ms frame on the board and a 27 ms
  /// frame in settings are different facts, and the meter used to report the
  /// second as if it were the first.
  Future<void> _showFrameStats(BuildContext context) async {
    final FrameStats stats = FrameStats.instance;
    final List<FrameLabelStat> rows = stats.summary();
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialog) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('عدّاد الفريمات'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (rows.isEmpty)
                Text('لسه مفيش فريمات', style: AppTypography.textTheme.bodyMedium)
              else
                for (final FrameLabelStat row in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      // Arabic-Indic digits, so the line is one script: with
                      // Latin digits the count and its word split across the
                      // bidi run and read as two fragments.
                      '${row.label.arabic} · '
                      '${arabicDigits(row.worstMs.toStringAsFixed(1)).replaceAll('.', '٫')} مللي · '
                      '${arabicDigits('${row.count}')} فريم',
                      style: AppTypography.textTheme.bodyMedium,
                    ),
                  ),
              if (stats.unrasterizedFrames > 0) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'اتبنت ومترسمتش · ${arabicDigits('${stats.unrasterizedFrames}')}',
                  style: AppTypography.textTheme.labelSmall?.copyWith(
                    fontSize: AppDense.small,
                    color: AppColors.warning,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Text(
                'آخر ${arabicDigits(stats.spanSeconds.toStringAsFixed(0))} ثانية. أسوأ فريم هو الرقم اللي '
                'بيتحسب: فريم واحد بطيء وسط مية كويسين بيتشاف.',
                style: AppTypography.textTheme.labelSmall?.copyWith(
                  fontSize: AppDense.small,
                  color: AppColors.creamDim,
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: stats.line()));
                if (dialog.mounted) {
                  Navigator.of(dialog).pop();
                }
              },
              child: const Text('انسخ'),
            ),
            TextButton(
              onPressed: () {
                stats.reset();
                Navigator.of(dialog).pop();
              },
              child: const Text('صفّر'),
            ),
          ],
        );
      },
    );
  }

  /// Everything about the build, one tap from the home screen instead of in the
  /// middle of it: version, the update check, the content pack and the bank
  /// count. `AppState` is read before the sheet opens so no context crosses a
  /// gap inside it.
  Future<void> _openSettings() async {
    final AppState state = AppScope.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      // Named so the frame meter can tell settings frames from the home screen
      // it is opened over.
      routeSettings: const RouteSettings(name: '/settings'),
      showDragHandle: true,
      isScrollControlled: true,
      builder: (BuildContext sheet) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.sm,
              AppSpacing.gutter,
              AppSpacing.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text('إعدادات ومعلومات', style: AppTypography.textTheme.titleLarge),
                    const Spacer(),
                    // The build number is also the frame meter's door: a
                    // long-press opens the numbers, because the person holding
                    // the phone is the only one who can measure it.
                    GestureDetector(
                      onLongPress: () => _showFrameStats(sheet),
                      child: const InfoPill(label: AppInfo.versionLabel, dense: true),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                const _SettingsSwitches(),
                const SizedBox(height: AppSpacing.sm),
                WhatsNewCard(controller: _updates),
                UpdateSection(
    controller: _updates,
    content: _content,
    contentUnavailable: _contentProblem != null,
  ),
                const SizedBox(height: AppSpacing.lg),
                const OrnamentDivider(),
                const SizedBox(height: AppSpacing.lg),
                BankFooter(state: state),
                if (kDebugMode) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed: () {
                        Navigator.of(sheet).pop();
                        unawaited(AppRoutes.openCharacterLab(context, store: _store));
                      },
                      child: const Text('مختبر الشخصيات'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from Android's settings is the moment the permission the row
    // asked for may have been granted, so the row re-reads it instead of still
    // asking for something that is already allowed.
    if (state == AppLifecycleState.resumed) {
      unawaited(_updates.onResumed());
      unawaited(_recheckContent());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _checkTick?.cancel();
    _entrance.dispose();
    if (widget.updates == null) {
      _updates.dispose();
    }
    // The content updater is the screen's own unless a test passed one in: it
    // holds a checker and a store, and it reports to a row that is going with
    // the screen.
    if (widget.content == null) {
      _content?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final List<GameMode> modes = state.registry.modes;
    // The band scrolls, so the column cannot stretch the cards itself. On a tall
    // phone the three modes take the spare height and the single Spacer between
    // the name row and the modes stays a gap instead of a hole; on a short phone
    // the cards keep their own height and the screen scrolls.
    final Size viewport = MediaQuery.sizeOf(context);
    final double gutter = viewport.width > 760 ? (viewport.width - 720) / 2 : AppSpacing.gutter;
    final bool short = viewport.height < 700;

    return Scaffold(
      backgroundColor: AppColors.ink,
      body: WarmBackground(
        // No scroll view and no computed card height. The bands take the height
        // that is left, in equal thirds, so a third mode can never be cut off by
        // the bottom of the screen - which is what the computed card height did
        // on 412x915, where the old maths assumed a card that could be 118 px.
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              gutter,
              short ? AppSpacing.s4 : AppSpacing.lg,
              gutter,
              short ? AppSpacing.s8 : AppSpacing.s16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _Entrance(
                  animation: _entrance,
                  interval: const Interval(0, 0.55, curve: AppMotion.standard),
                  child: HomeHeader(
                    versionLabel: AppInfo.versionLabel,
                    onSettings: _openSettings,
                  ),
                ),
                if (state.bank == null) ...<Widget>[
                  const SizedBox(height: AppSpacing.s12),
                  BankFooter(state: state),
                ],
                SizedBox(height: short ? AppSpacing.s4 : AppSpacing.s12),
                _Entrance(
                  animation: _entrance,
                  interval: const Interval(0.1, 0.6, curve: AppMotion.standard),
                  child: _PlayerBlock(label: _youLabel, onTap: openCharacterPicker),
                ),
                SizedBox(height: short ? AppSpacing.s8 : AppSpacing.s16),
                if (_resume != null) ...<Widget>[
                  _Entrance(
                    animation: _entrance,
                    interval: const Interval(0.12, 0.62, curve: AppMotion.standard),
                    child: _ResumeCard(
                      snapshot: _resume!,
                      playable: _resumePlayable,
                      onContinue: _continueNight,
                      onNewNight: _discardNight,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s16),
                ],
                _Entrance(
                  animation: _entrance,
                  interval: const Interval(0.15, 0.65, curve: AppMotion.standard),
                  child: const SectionHeader(title: AppStrings.chooseMode),
                ),
                SizedBox(height: short ? AppSpacing.s8 : AppSpacing.s12),
                Expanded(
                  child: Column(
                    children: <Widget>[
                      for (int i = 0; i < modes.length; i++) ...<Widget>[
                        Expanded(
                          child: _Entrance(
                            animation: _entrance,
                            interval: Interval(
                              0.22 + i * 0.12,
                              (0.72 + i * 0.12).clamp(0.0, 1.0),
                              curve: AppMotion.emphasized,
                            ),
                            child: ModeBand(
                              mode: modes[i],
                              onTap: (BuildContext band) => AppRoutes.openMode(band, modes[i]),
                              onExplain: modes[i].isReady && modes[i].explainerClip != null
                                  ? () => showModeExplain(
                                      context,
                                      clipId: modes[i].explainerClip!,
                                      title: modes[i].title,
                                      script: modes[i].explainerScript ?? '',
                                      accent: modes[i].accent.color,
                                      stage: modes[i].explainerStage,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        if (i != modes.length - 1) const SizedBox(height: AppSpacing.s12),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Who is playing, on its own line, with the way to change it.
///
/// It used to be a button on its own, and on the band layout it read as a slab
/// floating over the heading below it. A player is a name and a face, so it gets
/// a block: the face, the name, and «تغيير» at the far end where a setting
/// belongs. The heading below it is then a heading, not a neighbour.
class _PlayerBlock extends StatelessWidget {
  const _PlayerBlock({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.r12),
      child: Row(
      children: <Widget>[
        const CircleAvatar(
          radius: 18,
          backgroundColor: AppColors.surfaceHigh,
          child: Icon(Icons.person_rounded, size: 20, color: AppColors.cream),
        ),
        const SizedBox(width: AppSpacing.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text('جاهز للعب', style: AppTypography.textTheme.bodySmall?.copyWith(fontSize: 12)),
            ],
          ),
        ),
        GameButton(
          label: 'تغيير',
          kind: GameButtonKind.ghost,
          onPressed: onTap,
        ),
      ],
      ),
    );
  }
}

/// The unfinished night.
///
/// It is the first thing on the screen when there is one, because a family that
/// stopped halfway is coming back to that board, not to a menu. Everything on it
/// is read from the saved snapshot: the two team names, their scores and how
/// many cells are gone - so the card cannot say something the file does not.
class _ResumeCard extends StatelessWidget {
  const _ResumeCard({
    required this.snapshot,
    required this.onContinue,
    required this.onNewNight,
    this.playable = true,
  });

  final QuizSnapshot snapshot;
  final VoidCallback onContinue;

  /// Only drawn when [playable] is false: the way out of a night the new bank
  /// cannot open.
  final VoidCallback onNewNight;
  final bool playable;

  /// Named players across both teams. An empty slot is not a player.
  int get _players => <String>[
    for (final QuizSnapshotTeam team in snapshot.teams)
      for (final String player in team.players)
        if (player.trim().isNotEmpty) player,
  ].length;

  @override
  Widget build(BuildContext context) {
    if (!playable) {
      // The night is still the family's - same teams, same scores - and it says
      // why it cannot open rather than vanishing. The words are the quiz
      // screen's own, so a night refused here reads the same as one refused
      // after it is opened.
      return Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(AppRadius.r16),
          border: Border.all(color: AppColors.hairlineStrong),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'السهرة المحفوظة مش هينفع نكملها',
              style: AppTypography.textTheme.titleLarge?.copyWith(fontSize: AppType.sectionHeader),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              'أسئلتها اتغيّرت في النسخة الجديدة.',
              style: AppTypography.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.s12),
            GameButton(
              label: 'ابدأ سهرة جديدة',
              kind: GameButtonKind.secondary,
              expand: true,
              onPressed: onNewNight,
            ),
          ],
        ),
      );
    }
    final double share = snapshot.totalCells == 0
        ? 0
        : (snapshot.playedCells / snapshot.totalCells).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF33241A), Color(0xFF241B14)],
        ),
        border: Border.all(color: AppColors.brass.withValues(alpha: 0.42)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('كمّل السهرة', style: AppTypography.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          Text(
            <String>[
              for (final QuizSnapshotTeam team in snapshot.teams)
                '${team.name} ${arabicDigits('${team.score}')}',
            ].join(' · '),
            style: AppTypography.textTheme.bodySmall?.copyWith(color: AppColors.creamDim),
          ),
          const SizedBox(height: 2),
          // What the night is, in words: two teams, how many players are named,
          // and whose turn it is. The scores above say the score; this says the
          // shape of the thing you are coming back to.
          Text(
            'فريقين · ${arabicDigits('$_players')} لاعبين · '
            'الدور ${arabicDigits('${snapshot.turn + 1}')}',
            style: AppTypography.textTheme.labelSmall,
          ),
          const SizedBox(height: AppSpacing.md),
          // The rail is the night's progress, and it sits above the button so
          // nothing crosses behind it.
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: share,
              minHeight: 6,
              backgroundColor: AppColors.ink.withValues(alpha: 0.55),
              color: AppColors.brass,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${arabicDigits('${snapshot.playedCells}')} من '
            '${arabicDigits('${snapshot.totalCells}')} خانة',
            style: AppTypography.textTheme.labelSmall,
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: onContinue,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.brass,
                foregroundColor: AppColors.ink,
                textStyle: AppTypography.textTheme.titleMedium,
              ),
              child: const Text('كمّل من حيث وقفت'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Fade + a short rise, staggered per section. Cheap enough to run on a tablet
/// and it keeps the home screen from appearing all at once.
class _Entrance extends StatelessWidget {
  const _Entrance({required this.animation, required this.interval, required this.child});

  final Animation<double> animation;
  final Interval interval;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // The one place the motion switches are read: a person who asked for less
    // movement gets the screen, not the walk-in.
    if (SettingsScope.reduceMotionOf(context)) {
      return child;
    }
    final CurvedAnimation curved = CurvedAnimation(parent: animation, curve: interval);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  }
}

/// The two switches, read and written through the one controller.
class _SettingsSwitches extends StatelessWidget {
  const _SettingsSwitches();

  @override
  Widget build(BuildContext context) {
    final SettingsController settings = SettingsScope.of(context);
    final AppSettings value = settings.value;
    return Column(
      children: <Widget>[
        SwitchListTile.adaptive(
          value: value.muted,
          onChanged: (bool on) => unawaited(settings.setMuted(on)),
          contentPadding: EdgeInsets.zero,
          title: const Text('الصوت'),
          subtitle: const Text('مقفول يعني مفيش أي نغمة في اللعبة'),
        ),
        SwitchListTile.adaptive(
          value: value.reduceMotion,
          onChanged: (bool on) => unawaited(settings.setReduceMotion(on)),
          contentPadding: EdgeInsets.zero,
          title: const Text('تقليل الحركة'),
          subtitle: const Text('الشاشات بتوصل على طول من غير دخول متحرك'),
        ),
      ],
    );
  }
}
