import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/update/update_checker.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:material_ui/material_ui.dart';

/// The update panel: one line of truth, the facts behind it, and the one button
/// that moves it forward.
///
/// It is on the home screen rather than in a debug menu, because a feature a
/// person cannot find is one they will report as broken. It never covers the
/// game and never asks for a decision during a round: a failed optional update
/// leaves the table exactly as it was.
///
/// The design is the game's own - ink and brass, Cairo, the same corner radius
/// and hairline as a card - so an update does not look like a different app
/// interrupting this one. Every string is Egyptian Arabic a family reads without
/// translating.
class UpdateSection extends StatelessWidget {
  const UpdateSection({super.key, required this.controller});

  final UpdateController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) {
        // Variant A: a current app shows nothing. The decision lives on the
        // controller so the screen cannot disagree with it, and it is a switch
        // there rather than a condition here.
        if (!controller.rowVisible) {
          return const SizedBox.shrink();
        }
        final UpdateView view = controller.view;
        final bool calm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
        final Duration swap = calm ? Duration.zero : const Duration(milliseconds: 240);
        return AnimatedSize(
          duration: swap,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: swap,
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            layoutBuilder: (Widget? current, List<Widget> previous) => Stack(
              alignment: Alignment.topCenter,
              children: <Widget>[...previous, ?current],
            ),
            child: KeyedSubtree(
              key: ValueKey<String>(view.phase.name),
              child: _Body(view: view, controller: controller),
            ),
          ),
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.view, required this.controller});

  final UpdateView view;
  final UpdateController controller;

  @override
  Widget build(BuildContext context) {
    final _Tone tone = _toneOf(view);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Header(lastCheckAt: controller.lastCheckAt),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: tone.wash,
            borderRadius: BorderRadius.circular(12),
            border: tone.border == null ? null : Border.all(color: tone.border!),
          ),
          padding: EdgeInsets.all(tone.wash == AppColors.transparent ? 0 : 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _Badge(icon: tone.icon, colour: tone.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        view.message,
                        style: AppTypography.textTheme.bodySmall!.copyWith(
                          color: AppColors.cream,
                          fontSize: 14.5,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (_showsFacts(view)) ...<Widget>[
                const SizedBox(height: 10),
                _Facts(view: view, offer: controller.offer),
              ],
              if (view is UpdateDownloading || view is UpdatePaused) ...<Widget>[
                const SizedBox(height: 10),
                _Progress(view: view),
              ],
              if (_hint(view) case final String hint) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  hint,
                  style: AppTypography.textTheme.bodySmall!.copyWith(
                    color: AppColors.creamDim,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: _buttons(view)),
      ],
    );
  }

  bool _showsFacts(UpdateView view) =>
      view is UpdateOffer ||
      // A failure still shows which version it was for: someone whose download
      // just failed should not have to remember what they were downloading.
      (view is UpdateFailed && controller.offer != null) ||
      view is UpdateDownloading ||
      view is UpdatePaused ||
      view is UpdateReady ||
      view is UpdateInstallFailed ||
      view is UpdateCancelled;

  /// One line about what to do next, when the state has one.
  String? _hint(UpdateView view) => switch (view) {
    UpdateFailed(kind: UpdateFailureKind.noSpace) =>
      'فضّي شوية مساحة من الموبايل (نص جيجا تكفي) وارجع جرّب تاني',
    UpdateFailed(kind: UpdateFailureKind.corrupt) =>
      'الملف نزل ناقص أو مش مطابق للبصمة، فهننزّله تاني من الأول',
    UpdateFailed(kind: UpdateFailureKind.network) =>
      'لو النت رجع، جرّب تاني وهنكمّل من اللي نزل',
    UpdateFailed(kind: UpdateFailureKind.manifest) =>
      'ملف التحديث اللي على السيرفر مش سليم، جرّب تاني بعد شوية',
    UpdateFailed(kind: UpdateFailureKind.incompatible) =>
      'النسخة دي مش بتنفع للموبايل ده، ومش هنعرضها تاني',
    UpdateReady(step: InstallStep.started) => 'لو لسه شاشة التركيب مفتوحة، كمّل من هناك',
    // The message for this step already says what to do, in the same words.
    UpdateReady(step: InstallStep.needsPermission) => null,
    _ => null,
  };

  List<Widget> _buttons(UpdateView view) {
    switch (view) {
      case UpdateOffer():
        return <Widget>[_primary('نزّل التحديث', controller.download)];
      case UpdateDownloading():
        // While the file is being proven there is nothing to pause: the bytes
        // are all here and the hash is local.
        if (view.verifying) {
          return const <Widget>[];
        }
        return <Widget>[
          _primary('وقّف التحميل', controller.pause),
          _quiet('إلغاء', controller.cancel),
        ];
      case UpdatePaused():
        return <Widget>[
          _primary('كمّل التحميل', controller.resume),
          _quiet('إلغاء', controller.cancel),
        ];
      case UpdateReady():
        return <Widget>[
          _primary(
            switch (view.step) {
              InstallStep.waiting => 'ثبّت التحديث',
              InstallStep.started => 'افتح شاشة التركيب',
              InstallStep.needsPermission => 'افتح الإعدادات',
            },
            controller.install,
          ),
        ];
      case UpdateInstallFailed():
        return <Widget>[_primary('جرّب تاني', controller.install)];
      case UpdateFailed():
        return <Widget>[
          if (controller.offer != null) _primary('جرّب تاني', controller.retry),
          _quiet('تحقق من التحديثات', controller.busy ? null : controller.check),
        ];
      case UpdateCancelled():
        return <Widget>[
          if (controller.offer != null) _primary('نزّل التحديث', controller.retry),
          _quiet('تحقق من التحديثات', controller.busy ? null : controller.check),
        ];
      case _:
        return <Widget>[
          _quiet('تحقق من التحديثات', controller.busy ? null : controller.check),
        ];
    }
  }

  Widget _primary(String label, VoidCallback action) =>
      FilledButton(onPressed: action, child: Text(label));

  Widget _quiet(String label, VoidCallback? action) =>
      OutlinedButton(onPressed: action, child: Text(label));
}

/// The colour a state carries: the icon, and the tint of the box it sits in.
class _Tone {
  const _Tone({required this.icon, required this.accent, required this.wash, this.border});

  final IconData icon;
  final Color accent;
  final Color wash;
  final Color? border;
}

_Tone _toneOf(UpdateView view) => switch (view) {
  UpdateIdle() => const _Tone(
    icon: Icons.system_update_alt_rounded,
    accent: AppColors.creamDim,
    wash: AppColors.transparent,
  ),
  UpdateChecking() => const _Tone(
    icon: Icons.travel_explore_rounded,
    accent: AppColors.brass,
    wash: AppColors.transparent,
  ),
  UpdateCurrent() => const _Tone(
    icon: Icons.check_circle_outline_rounded,
    accent: AppColors.success,
    wash: AppColors.transparent,
  ),
  UpdateInstalled() => const _Tone(
    icon: Icons.verified_rounded,
    accent: AppColors.success,
    wash: Color(0x144F9E6A),
    border: Color(0x554F9E6A),
  ),
  UpdateOffer() => const _Tone(
    icon: Icons.system_update_alt_rounded,
    accent: AppColors.brass,
    wash: AppColors.transparent,
  ),
  UpdateDownloading() => const _Tone(
    icon: Icons.downloading_rounded,
    accent: AppColors.brass,
    wash: AppColors.transparent,
  ),
  UpdatePaused() => const _Tone(
    icon: Icons.pause_circle_outline_rounded,
    accent: AppColors.brassSoft,
    wash: AppColors.transparent,
  ),
  UpdateReady() => const _Tone(
    icon: Icons.install_desktop_rounded,
    accent: AppColors.brassSoft,
    wash: AppColors.brassWash,
    border: Color(0x33F2BC63),
  ),
  UpdateFailed() || UpdateInstallFailed() => const _Tone(
    icon: Icons.error_outline_rounded,
    accent: AppColors.clay,
    wash: Color(0x14F28268),
    border: Color(0x44F28268),
  ),
  UpdateCancelled() => const _Tone(
    icon: Icons.remove_circle_outline_rounded,
    accent: AppColors.creamMuted,
    wash: AppColors.transparent,
  ),
};

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.colour});

  final IconData icon;
  final Color colour;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: colour.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 17, color: colour),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.lastCheckAt});

  final DateTime? lastCheckAt;

  @override
  Widget build(BuildContext context) {
    final DateTime? at = lastCheckAt;
    return Row(
      children: <Widget>[
        Text(
          'التحديثات',
          style: AppTypography.textTheme.bodySmall!.copyWith(
            color: AppColors.brassSoft,
            fontWeight: FontWeight.w700,
            fontSize: 13,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(height: 1, color: AppColors.hairline),
        ),
        const SizedBox(width: 8),
        Text(
          at == null ? 'لسه ما اتعملش فحص' : 'آخر فحص ${_clock(at)}',
          style: AppTypography.textTheme.bodySmall!.copyWith(
            color: AppColors.creamMuted,
            fontSize: 11.5,
          ),
        ),
      ],
    );
  }
}

/// The facts a person wants before spending data on a download.
class _Facts extends StatelessWidget {
  const _Facts({required this.view, this.offer});

  final UpdateView view;

  /// The release being downloaded or installed, so the facts stay on screen
  /// through every step.
  final UpdateAvailable? offer;

  @override
  Widget build(BuildContext context) {
    final _OfferFacts? facts = _factsOf(view, offer);
    if (facts == null) {
      return const SizedBox.shrink();
    }
    final DateTime? published = facts.publishedAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            _Column(label: 'نسختك', value: facts.from),
            const SizedBox(width: 14),
            _Column(label: 'الجديدة', value: facts.to, strong: true),
            // Fixed gaps, not a Spacer: on a tablet the columns stay together on
            // the reading side instead of being pushed to opposite corners.
            if (facts.megabytes > 0) ...<Widget>[
              const SizedBox(width: 24),
              _Column(label: 'الحجم', value: '${facts.megabytes} ميجا'),
            ],
          ],
        ),
        if (published != null || facts.notes != null) ...<Widget>[
          const SizedBox(height: 8),
          Container(height: 1, color: AppColors.hairline),
        ],
        if (published != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            'نزلت ${_date(published)}',
            style: AppTypography.textTheme.bodySmall!.copyWith(
              color: AppColors.creamMuted,
              fontSize: 11.5,
            ),
          ),
        ],
        if (facts.notes != null) ...<Widget>[
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 6),
                child: Container(
                  width: 4,
                  height: 4,
                  decoration: const BoxDecoration(
                    color: AppColors.brass,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  facts.notes!,
                  style: AppTypography.textTheme.bodySmall!.copyWith(
                    color: AppColors.creamDim,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Column extends StatelessWidget {
  const _Column({required this.label, required this.value, this.strong = false});

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: AppTypography.textTheme.bodySmall!.copyWith(
            color: AppColors.creamMuted,
            fontSize: 11,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTypography.textTheme.bodySmall!.copyWith(
            color: strong ? AppColors.brassSoft : AppColors.cream,
            fontWeight: strong ? FontWeight.w800 : FontWeight.w400,
            fontSize: strong ? 17 : 13.5,
            height: 1.2,
          ),
        ),
      ],
    );
  }
}

class _OfferFacts {
  const _OfferFacts({
    required this.from,
    required this.to,
    required this.megabytes,
    this.publishedAt,
    this.notes,
  });

  final String from;
  final String to;
  final int megabytes;
  final DateTime? publishedAt;
  final String? notes;
}

_OfferFacts? _factsOf(UpdateView view, UpdateAvailable? offer) {
  switch (view) {
    case UpdateOffer(:final available):
      return _fromOffer(available);
    case UpdateDownloading() || UpdatePaused():
      return offer == null ? null : _fromOffer(offer);
    case UpdateReady(:final version):
      return offer == null
          ? _OfferFacts(from: 'نسختك', to: version.toString(), megabytes: 0)
          : _fromOffer(offer);
    case UpdateInstallFailed(:final version):
      return offer == null
          ? _OfferFacts(from: 'نسختك', to: version.toString(), megabytes: 0)
          : _fromOffer(offer);
    case UpdateFailed():
      return offer == null ? null : _fromOffer(offer);
    case _:
      return null;
  }
}

_OfferFacts _fromOffer(UpdateAvailable offer) => _OfferFacts(
  from: offer.current.toString(),
  to: offer.latest.toString(),
  megabytes: offer.megabytes,
  publishedAt: offer.publishedAt,
  notes: offer.notes?.line,
);

/// The bar, the percentage, the speed and the time left: real numbers from the
/// transfer, never a filled-in animation.
class _Progress extends StatelessWidget {
  const _Progress({required this.view});

  final UpdateView view;

  @override
  Widget build(BuildContext context) {
    if (view case UpdateDownloading(verifying: true)) {
      return const SizedBox.shrink();
    }
    final double? fraction = switch (view) {
      UpdateDownloading(:final double fraction) => fraction,
      UpdatePaused(:final double fraction) => fraction,
      _ => null,
    };
    // The message above already names the bytes and where they stopped, so this
    // line carries only what it does not: the rate and the time left.
    final String line = switch (view) {
      UpdateDownloading(:final int? bytesPerSecond, :final Duration? eta) =>
        _speedLine(bytesPerSecond, eta),
      _ => '',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: fraction,
                  minHeight: 8,
                  backgroundColor: AppColors.surfaceHigh,
                  color: AppColors.brass,
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 44,
              child: Text(
                fraction == null ? '' : '${(fraction * 100).round()}%',
                textAlign: TextAlign.end,
                style: AppTypography.textTheme.bodySmall!.copyWith(
                  color: AppColors.brassSoft,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
        if (line.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            line,
            style: AppTypography.textTheme.bodySmall!.copyWith(
              color: AppColors.creamMuted,
              fontSize: 11.5,
            ),
          ),
        ],
      ],
    );
  }
}

String _speedLine(int? bytesPerSecond, Duration? eta) {
  if (bytesPerSecond == null || bytesPerSecond <= 0) {
    return '';
  }
  final String speed = '${(bytesPerSecond / (1024 * 1024)).toStringAsFixed(1)} ميجا في الثانية';
  final Duration? left = eta;
  if (left == null) {
    return 'بننزّل بـ $speed';
  }
  final int seconds = left.inSeconds;
  if (seconds <= 0) {
    return 'بننزّل بـ $speed · فاضل لحظات';
  }
  if (seconds < 60) {
    return 'بننزّل بـ $speed · فاضل $seconds ثواني';
  }
  final int minutes = (seconds / 60).ceil();
  if (minutes == 1) {
    return 'بننزّل بـ $speed · فاضل دقيقة';
  }
  if (minutes == 2) {
    return 'بننزّل بـ $speed · فاضل دقيقتين';
  }
  return 'بننزّل بـ $speed · فاضل $minutes دقايق';
}

String _clock(DateTime at) {
  final DateTime local = at.toLocal();
  final int hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final String minute = local.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${local.hour < 12 ? 'ص' : 'م'}';
}

const List<String> _months = <String>[
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

String _date(DateTime at) {
  final DateTime local = at.toLocal();
  return '${local.day} ${_months[local.month - 1]} ${local.year}';
}
