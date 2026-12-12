import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../core/app_info.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/modes/game_mode.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/warm_background.dart';
import 'widgets/bank_footer.dart';
import 'widgets/home_header.dart';
import 'widgets/mode_card.dart';

/// Where the family lands: three modes on the table, a warm room behind them,
/// and one line telling you which bank you are playing.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: AppMotion.entrance,
  );

  @override
  void initState() {
    super.initState();
    _entrance.forward();
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final List<GameMode> modes = state.registry.modes;

    return Scaffold(
      backgroundColor: AppColors.ink,
      body: WarmBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter,
                  AppSpacing.lg,
                  AppSpacing.gutter,
                  AppSpacing.xl,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight - 44),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const Spacer(flex: 2),
                        _Entrance(
                          animation: _entrance,
                          interval: const Interval(0, 0.55, curve: AppMotion.standard),
                          child: const HomeHeader(versionLabel: AppInfo.versionLabel),
                        ),
                        const SizedBox(height: AppSpacing.xxl),
                        _Entrance(
                          animation: _entrance,
                          interval: const Interval(0.15, 0.65, curve: AppMotion.standard),
                          child: Text(AppStrings.chooseMode, style: AppTypography.overline),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        for (int i = 0; i < modes.length; i++) ...<Widget>[
                          _Entrance(
                            animation: _entrance,
                            interval: Interval(
                              0.22 + i * 0.12,
                              (0.72 + i * 0.12).clamp(0.0, 1.0),
                              curve: AppMotion.emphasized,
                            ),
                            child: ModeCard(
                              mode: modes[i],
                              onTap: () => AppRoutes.openMode(context, modes[i]),
                            ),
                          ),
                          if (i != modes.length - 1) const SizedBox(height: AppSpacing.md),
                        ],
                        const Spacer(flex: 2),
                        const SizedBox(height: AppSpacing.xl),
                        _Entrance(
                          animation: _entrance,
                          interval: const Interval(0.5, 1, curve: AppMotion.standard),
                          child: BankFooter(state: state),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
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
