import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/l10n/app_strings.dart';
import 'package:family_quiz/core/l10n/numbers.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:material_ui/material_ui.dart';

/// Proof at a glance that the bank actually loaded: version, question count and
/// category count, straight from the parsed bank.
class BankFooter extends StatelessWidget {
  const BankFooter({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final String? error = state.bankError;
    final bank = state.bank;
    return Container(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.hairline)),
      ),
      child: Row(
        children: <Widget>[
          _StatusDot(color: bank == null ? AppColors.danger : AppColors.success),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              bank == null
                  ? '${AppStrings.loadFailedTitle} — ${error ?? AppStrings.loadFailedBody}'
                  : '${AppStrings.bankLabel} ${bank.version} · '
                        '${arabicDigits(formatThousands(bank.totalQuestions)).replaceAll(',', '\u066C')} '
                        '${QuizStrings.questions(bank.totalQuestions)} · '
                        '${QuizStrings.categories(bank.categoryCount)}',
              style: AppTypography.textTheme.labelSmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: <BoxShadow>[BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 8)],
      ),
    );
  }
}
