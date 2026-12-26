import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/update/update_store.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:material_ui/material_ui.dart';

/// What is new in the build that just installed, shown once.
///
/// It is a small card over the home screen rather than a screen of its own: the
/// family came to play, and the point of the note is to be read in passing, not
/// to stand between them and the board. The text came with the install, so it
/// works with no network at all, and dismissing it writes the record so it never
/// appears again for the same version.
class _Group extends StatelessWidget {
  const _Group({required this.title, required this.lines});

  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            title,
            style: AppTypography.textTheme.bodySmall!.copyWith(
              color: AppColors.creamMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          for (final String line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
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
                      line,
                      style: AppTypography.textTheme.bodySmall!.copyWith(
                        color: AppColors.creamDim,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class WhatsNewCard extends StatelessWidget {
  const WhatsNewCard({super.key, required this.controller});

  final UpdateController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) {
        final WhatsNew? news = controller.whatsNew;
        if (news == null) {
          return const SizedBox.shrink();
        }
        final bool calm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
        return AnimatedSize(
          duration: calm ? Duration.zero : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.hairlineStrong),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 26,
                      height: 26,
                      decoration: const BoxDecoration(
                        color: AppColors.brassWash,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        size: 15,
                        color: AppColors.brass,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'الجديد في النسخة ${news.version}',
                        style: AppTypography.textTheme.bodySmall!.copyWith(
                          color: AppColors.brassSoft,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ),
                if (news.notes.welcome != null) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    news.notes.welcome!,
                    style: AppTypography.textTheme.bodySmall!.copyWith(
                      color: AppColors.cream,
                      height: 1.4,
                      fontSize: 13.5,
                    ),
                  ),
                ],
                if (news.notes.highlights.isNotEmpty)
                  _Group(title: 'أهم الحاجات', lines: news.notes.highlights),
                if (news.notes.improvements.isNotEmpty)
                  _Group(title: 'تحسينات', lines: news.notes.improvements),
                if (news.notes.fixes.isNotEmpty)
                  _Group(title: 'إصلاحات', lines: news.notes.fixes),
                const SizedBox(height: 12),
                // The action is his word, and it is a button like every other
                // action in the game: filled brass, the same shape as
                // «نزّل التحديث» on the panel.
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: controller.dismissWhatsNew,
                    child: const Text('يلا نلعب'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
