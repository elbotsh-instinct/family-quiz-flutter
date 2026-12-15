import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:material_ui/material_ui.dart';

/// The update row: one line of truth and one button, wherever it is put.
///
/// It is on the home screen rather than in a debug menu, because a feature a
/// person cannot find is one they will report as broken.
class UpdateSection extends StatelessWidget {
  const UpdateSection({super.key, required this.controller});

  final UpdateController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) {
        final UpdateView view = controller.view;
        final bool downloading = view is UpdateDownloading;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.system_update_alt_rounded, size: 18, color: AppColors.creamDim),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(view.message, style: AppTypography.textTheme.bodySmall)),
              ],
            ),
            if (downloading) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              // Indeterminate while the file is being proven: a bar sitting at
              // 100% during the hash reads as finished, and then nothing happens.
              LinearProgressIndicator(
                value: view.verifying ? null : view.fraction,
                minHeight: 4,
                backgroundColor: AppColors.surface,
                color: AppColors.brass,
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: switch (view) {
                UpdateOffer() => FilledButton(
                  onPressed: controller.download,
                  child: const Text('نزّل التحديث'),
                ),
                UpdateReady() => FilledButton(
                  onPressed: controller.install,
                  child: Text(switch (view.step) {
                    InstallStep.waiting => 'ثبّت التحديث',
                    InstallStep.started => 'افتح شاشة التركيب',
                    InstallStep.needsPermission => 'جرّب ثبّت تاني',
                  }),
                ),
                UpdateInstallFailed() => FilledButton(
                  onPressed: controller.install,
                  child: const Text('جرّب تاني'),
                ),
                _ => OutlinedButton(
                  onPressed: controller.busy ? null : controller.check,
                  child: const Text('تحقق من التحديثات'),
                ),
              },
            ),
          ],
        );
      },
    );
  }
}
