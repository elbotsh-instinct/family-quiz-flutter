import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_image_assets.dart';
import 'package:family_quiz/core/bank/bank_images.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/l10n/app_strings.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// One picture from the bank, drawn the same way on every screen.
///
/// A question stores a ref (`fl/ae`, `lm/sphinx`), never a path, and the app has
/// two places that ref can live: a downloaded content pack, then the bundle.
/// [AppScope] already resolves that pair through [BankImages]; this widget is
/// the only thing that draws the answer, so the quiz card, the mini-games and
/// the Millionaire board cannot drift apart in fit, plate or label.
///
/// Decoded images are cached by Flutter's own [ImageCache], keyed on the
/// provider, so a run of questions that reuses a flag does not decode twice and
/// this widget adds no cache of its own.
///
/// A ref with no picture is drawn as a quiet plate rather than a broken box or a
/// red error widget. In practice the bank is audited at boot (`auditBankImages`)
/// and a question whose picture is missing never reaches a screen; the plate is
/// for the two cases the audit cannot see — a pack that lost a file after the
/// audit, and a file that exists but will not decode.
class BankPicture extends StatelessWidget {
  const BankPicture({
    super.key,
    required this.image,
    this.semanticLabel,
    this.fit = BoxFit.contain,
    this.plate = true,
    this.radius = AppRadius.md,
  });

  /// The picture, as the bank wrote it.
  final BankImage image;

  /// The spoken label. Callers pass a generic one («صورة السؤال»), never the
  /// bank's `alt`: for flags, landmarks and word pictures the alt text is the
  /// answer.
  final String? semanticLabel;

  final BoxFit fit;

  /// Draws the surface and hairline border behind the picture. Off when the
  /// caller already has a plate of its own.
  final bool plate;

  final double radius;

  @override
  Widget build(BuildContext context) {
    final BorderRadius corners = BorderRadius.circular(radius);
    final Widget picture = ClipRRect(borderRadius: corners, child: _drawn(context));
    if (!plate) {
      return picture;
    }
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.7),
        borderRadius: corners,
        border: Border.all(color: AppColors.hairlineStrong),
      ),
      child: picture,
    );
  }

  Widget _drawn(BuildContext context) {
    final BankImages? resolver = AppScope.maybeOf(context)?.images;
    if (resolver == null) {
      // Outside the shell (a widget test, a golden fixture): the bundled copy is
      // the only source there is, and a missing one falls to the same plate.
      return Image.asset(
        BankImageAssets.path(image),
        fit: fit,
        semanticLabel: semanticLabel,
        errorBuilder: _missing,
      );
    }
    if (!resolver.has(image.path)) {
      return const _MissingPicture();
    }
    return Image(
      image: resolver.provider(image.path),
      fit: fit,
      semanticLabel: semanticLabel,
      errorBuilder: _missing,
    );
  }

  Widget _missing(BuildContext context, Object error, StackTrace? stack) {
    return const _MissingPicture();
  }
}

/// A picture that is not there: a quiet plate with an icon, not a broken box and
/// not an exception. It is deliberately visible — a gap in a question should be
/// noticed by whoever is building the bank, not silently skipped at the table.
class _MissingPicture extends StatelessWidget {
  const _MissingPicture();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: AppStrings.pictureMissing,
      child: Container(
        color: AppColors.surfaceHigh.withValues(alpha: 0.6),
        alignment: Alignment.center,
        child: const Icon(
          Icons.image_not_supported_outlined,
          size: 24,
          color: AppColors.creamMuted,
        ),
      ),
    );
  }
}
