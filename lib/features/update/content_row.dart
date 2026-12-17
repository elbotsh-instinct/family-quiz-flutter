import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/features/update/content_updater.dart';
import 'package:material_ui/material_ui.dart';

/// The content line: visible only while there is something to say.
///
/// A quiet state renders nothing at all. The row lives in the settings sheet
/// and nowhere else, so it can say that a check failed without putting anything
/// over the game: a person who opens settings and reads an old bank version
/// learns here whether that is because there is nothing newer or because the
/// check never got an answer.
class ContentRow extends StatelessWidget {
  const ContentRow({super.key, required this.controller});

  final ContentUpdater controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) {
        final ContentView view = controller.view;
        if (!view.visible) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(Icons.download_rounded, size: 18, color: AppColors.creamDim),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      view.message,
                      style: AppTypography.textTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (view is ContentDownloading) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                LinearProgressIndicator(
                  value: view.fraction,
                  minHeight: 4,
                  backgroundColor: AppColors.surface,
                  color: AppColors.brass,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
