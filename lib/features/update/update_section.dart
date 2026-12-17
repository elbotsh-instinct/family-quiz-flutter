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
/// Every string here is Egyptian Arabic a family reads without translating, and
/// no line is a placeholder for a better one.
class UpdateSection extends StatelessWidget {
  const UpdateSection({super.key, required this.controller});

  final UpdateController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) {
        final UpdateView view = controller.view;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _Header(lastCheckAt: controller.lastCheckAt),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(_iconFor(view), size: 18, color: _colourFor(view)),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    view.message,
                    style: AppTypography.textTheme.bodySmall!.copyWith(color: AppColors.cream),
                  ),
                ),
              ],
            ),
            if (_showsVersions(view)) ...<Widget>[
              const SizedBox(height: 8),
              _Facts(view: view, offer: controller.offer),
            ],
            if (view is UpdateDownloading || view is UpdatePaused) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              _Bar(view: view),
            ],
            if (_hint(view) case final String hint) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                hint,
                style: AppTypography.textTheme.bodySmall!.copyWith(color: AppColors.creamMuted),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Wrap(spacing: 8, runSpacing: 6, children: _buttons(view)),
          ],
        );
      },
    );
  }

  IconData _iconFor(UpdateView view) => switch (view) {
    UpdateChecking() => Icons.travel_explore_rounded,
    UpdateCurrent() || UpdateInstalled() => Icons.check_circle_outline_rounded,
    UpdateOffer() => Icons.system_update_alt_rounded,
    UpdateDownloading() => Icons.downloading_rounded,
    UpdatePaused() => Icons.pause_circle_outline_rounded,
    UpdateReady() => Icons.install_desktop_rounded,
    UpdateFailed() || UpdateInstallFailed() => Icons.error_outline_rounded,
    UpdateCancelled() => Icons.remove_circle_outline_rounded,
    UpdateIdle() => Icons.system_update_alt_rounded,
  };

  Color _colourFor(UpdateView view) => switch (view) {
    UpdateFailed() || UpdateInstallFailed() => AppColors.clay,
    UpdateInstalled() || UpdateCurrent() => AppColors.success,
    UpdateReady() => AppColors.brassSoft,
    UpdateDownloading() || UpdatePaused() => AppColors.brass,
    _ => AppColors.creamDim,
  };

  /// The versions, the size and what is new only matter once there is something
  /// to install. Before that they would be three lines of noise on a home
  /// screen about a game.
  bool _showsVersions(UpdateView view) =>
      view is UpdateOffer ||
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
        // are all here and the hash is local. Offering "pause" there would be a
        // button that cannot do what it says.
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
          ),
        ),
        const Spacer(),
        Text(
          at == null ? 'لسه ما اتعملش فحص' : 'آخر فحص ${_clock(at)}',
          style: AppTypography.textTheme.bodySmall!.copyWith(color: AppColors.creamMuted),
        ),
      ],
    );
  }
}

/// The facts a person wants before spending data on a download.
///
/// Two columns per line, no separator glyphs and no arrows: the panel is read
/// right to left, and a glyph the font does not carry is a box on a screen
/// nobody can explain.
class _Facts extends StatelessWidget {
  const _Facts({required this.view, this.offer});

  final UpdateView view;

  /// The release being downloaded or installed. The row is offered once and the
  /// facts stay on screen through every step, so a person who looks mid-download
  /// still knows what they are downloading.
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
          children: <Widget>[
            Expanded(child: _line('نسختك ${facts.from}')),
            const SizedBox(width: 10),
            Expanded(child: _line('الجديدة ${facts.to}', strong: true)),
          ],
        ),
        const SizedBox(height: 2),
        Row(
          children: <Widget>[
            Expanded(child: _line('الحجم ${facts.megabytes} ميجا')),
            const SizedBox(width: 10),
            Expanded(
              child: published == null
                  ? const SizedBox.shrink()
                  : _line('نزلت ${_date(published)}'),
            ),
          ],
        ),
        if (facts.notes != null) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            facts.notes!,
            style: AppTypography.textTheme.bodySmall!.copyWith(color: AppColors.creamDim),
          ),
        ],
      ],
    );
  }

  Widget _line(String text, {bool strong = false}) => Text(
    text,
    style: AppTypography.textTheme.bodySmall!.copyWith(
      color: strong ? AppColors.brassSoft : AppColors.creamMuted,
      fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
    ),
  );
}

_OfferFacts _fromOffer(UpdateAvailable offer) => _OfferFacts(
  from: offer.current.toString(),
  to: offer.latest.toString(),
  megabytes: offer.megabytes,
  publishedAt: offer.publishedAt,
  notes: offer.notes,
);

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
      return _OfferFacts(
        from: available.current.toString(),
        to: available.latest.toString(),
        megabytes: available.megabytes,
        publishedAt: available.publishedAt,
        notes: available.notes,
      );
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
    case _:
      return null;
  }
}

/// The bar, the speed and the time left. Real numbers from the transfer, never a
/// filled-in animation.
class _Bar extends StatelessWidget {
  const _Bar({required this.view});

  final UpdateView view;

  @override
  Widget build(BuildContext context) {
    // Nothing to measure while the hash runs: the spinner in the line above is
    // the honest shape, and an empty track would read as a download that died.
    if (view case UpdateDownloading(verifying: true)) {
      return const SizedBox.shrink();
    }
    final double? value = switch (view) {
      UpdateDownloading(:final double fraction) => fraction,
      UpdatePaused(:final double fraction) => fraction,
      _ => null,
    };
    final String? speed = switch (view) {
      // While the file is being proven the message above already says so, and a
      // second identical line is noise.
      UpdateDownloading(:final bool verifying) when verifying => null,
      UpdateDownloading(:final int? bytesPerSecond, :final Duration? eta) =>
        _speedLine(bytesPerSecond, eta),
      // The paused line already says where it stopped; the bar shows it.
      UpdatePaused() => null,
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Indeterminate while the file is being proven: a bar sitting at 100%
        // during the hash reads as finished, and then nothing happens.
        LinearProgressIndicator(
          value: value,
          minHeight: 4,
          backgroundColor: AppColors.surfaceHigh,
          color: AppColors.brass,
        ),
        if (speed != null) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            speed,
            style: AppTypography.textTheme.bodySmall!.copyWith(color: AppColors.creamMuted),
          ),
        ],
      ],
    );
  }
}

String? _speedLine(int? bytesPerSecond, Duration? eta) {
  if (bytesPerSecond == null || bytesPerSecond <= 0) {
    return null;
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
