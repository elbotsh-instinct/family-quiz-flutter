import 'package:family_quiz/core/l10n/app_strings.dart';
import 'package:family_quiz/core/l10n/numbers.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/dismiss_control.dart';
import 'package:family_quiz/core/widgets/game_motion.dart';
import 'package:material_ui/material_ui.dart';

class ReviewEntry {
  const ReviewEntry({required this.heading, required this.detail, required this.success});
  final String heading;
  final String detail;
  final bool success;
}

/// Only completed plays enter this sheet. It never reads a live game or deck.
class RoundReview extends StatelessWidget {
  const RoundReview({super.key, required this.entries});
  final List<ReviewEntry> entries;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      // 40 px of ink in a footer row: the floor is a floor on every screen.
      style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
      onPressed: entries.isEmpty
          ? null
          : () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              backgroundColor: AppColors.surface,
              builder: (BuildContext context) =>
                  FractionallySizedBox(heightFactor: .78, child: _ReviewList(entries: entries)),
            ),
      icon: const Icon(Icons.history_rounded, size: 19),
      label: const FittedBox(child: Text('مراجعة الجولة')),
    );
  }
}

class _ReviewList extends StatefulWidget {
  const _ReviewList({required this.entries});
  final List<ReviewEntry> entries;

  @override
  State<_ReviewList> createState() => _ReviewListState();
}

class _ReviewListState extends State<_ReviewList> {
  bool _missesOnly = false;

  @override
  Widget build(BuildContext context) {
    final List<(int, ReviewEntry)> rows = widget.entries.indexed
        .where(((int, ReviewEntry) row) => !_missesOnly || !row.$2.success)
        .toList();
    final int right = widget.entries.where((ReviewEntry item) => item.success).length;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: Column(
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'صح  ${arabicDigits('$right')} من ${arabicDigits('${widget.entries.length}')}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                DismissControl(
                  tooltip: AppStrings.back,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            // The switch and its words are one control, so they sit together at
            // the leading edge. Split to the two ends of the row, the switch read
            // as belonging to nothing.
            InkWell(
              onTap: () => setState(() => _missesOnly = !_missesOnly),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: <Widget>[
                    Switch(
                      value: _missesOnly,
                      onChanged: (bool value) => setState(() => _missesOnly = value),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text('اعرض اللي فاتنا بس', style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
              ),
            ),
            if (rows.isEmpty)
              const Expanded(child: Center(child: Text('كل الإجابات صح!')))
            else
              Expanded(
                child: ListView.separated(
                  key: ValueKey<bool>(_missesOnly),
                  itemCount: rows.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (BuildContext context, int index) {
                    final (int number, ReviewEntry item) = rows[index];
                    return GameMotion(
                      event: number,
                      delay: Duration(milliseconds: index.clamp(0, 5) * 28),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          item.success ? Icons.check_circle_outline : Icons.cancel_outlined,
                          color: item.success ? AppColors.teal : AppColors.clay,
                        ),
                        title: Text('${arabicDigits('${number + 1}')}  ·  ${item.heading}'),
                        subtitle: Text(
                          item.detail,
                          style: const TextStyle(color: AppColors.creamDim, height: 1.6),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
