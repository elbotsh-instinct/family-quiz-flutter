import 'package:family_quiz/core/widgets/game_motion.dart';
import 'package:family_quiz/features/millionaire/millionaire_money.dart';
import 'package:family_quiz/features/millionaire/millionaire_rules.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_palette.dart';
import 'package:material_ui/material_ui.dart';

/// The ladder as a column on the side of the screen.
///
/// Variant (c) of the design page, at the width the 1:1 reading test settled:
/// the rungs are bars, the rung the player stands on is a lit amber tab with its
/// money readable at arm's length, the rung above and below carry their value
/// small, and the safe havens and the top prize are gold. Tapping it opens the
/// whole ladder with every value in pounds.
class MillionaireLadderRail extends StatelessWidget {
  const MillionaireLadderRail({
    super.key,
    required this.rung,
    required this.open,
    required this.onTap,
    this.closedWidth = 96,
    this.openWidth = 302,
    this.compact = false,
  });

  /// A narrow phone's rail: the same structure with larger amounts. Six digits
  /// on a 320-wide phone put every digit on ten pixels, and a rung the player
  /// cannot read is a rung that is not there.
  final bool compact;

  final int rung;
  final bool open;
  final VoidCallback onTap;
  final double closedWidth;
  final double openWidth;

  @override
  Widget build(BuildContext context) {
    final int count = kMillionaireRungCount;
    // Every rung carries its amount, so the fifteen rows share the column
    // evenly: a taller row for the current rung left the gaps between rungs
    // uneven (42, 50, 65, 75 px) and made the ladder read as two different
    // lists. The open rail is the exception — there the current rung is a tab
    // among full rows and it can afford the extra height.
    final bool even = !open;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 320),
        curve: const Cubic(0.2, 0.8, 0.2, 1),
        width: open ? openWidth : closedWidth,
        // The ladder is part of the studio, not a panel bolted beside it: the
        // column is a scrim over the same picture the plates sit on, dark enough
        // that a seven-figure amount still reads against the lit wall behind it.
        // An opaque ink panel made the screen two pictures - a black strip and a
        // studio - which is what the phone showed.
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: <Color>[
              MillionairePalette.ink.withValues(alpha: 0.9),
              MillionairePalette.ink.withValues(alpha: 0.82),
              MillionairePalette.ink.withValues(alpha: 0.42),
            ],
            stops: const <double>[0, 0.78, 1],
          ),
          border: const Border(right: BorderSide(color: MillionairePalette.railBorder)),
        ),
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  // The fifteen rows are the column's height, not a fixed 22 px
                  // list floating in the middle of it: a fixed row left ~200 px
                  // of empty column above the top prize and ~180 below the
                  // hundred, on a phone that has no room to waste.
                  final double chrome = open ? 64 : 10;
                  final double room = constraints.maxHeight.isFinite
                      ? constraints.maxHeight - chrome
                      : count * (open ? 34.0 : 22.0);
                  final double fit = room / count;
                  final double rowHeight = fit.clamp(18.0, open ? 34.0 : 44.0);
                  // A tall row may not buy a type size the column cannot hold:
                  // seven figures across a 88 px rail is the widest string the
                  // ladder asks for, and the row's height is not the constraint
                  // on it, the width is. Whichever is smaller wins, so a short
                  // phone gets airy rows with readable digits instead of rows
                  // that fit and digits that shrink.
                  final double widthCap = constraints.maxWidth * (open ? 0.05 : 0.16);
                  final double byHeight = (rowHeight * 0.56).clamp(11.0, 22.0);
                  final double fontSize = open
                      ? (rowHeight * 0.42).clamp(11.0, 14.0)
                      : (byHeight < widthCap ? byHeight : (widthCap < 11.0 ? 11.0 : widthCap));
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      if (open)
                        Padding(
                          padding: const EdgeInsets.only(top: 12, bottom: 8, left: 12, right: 12),
                          child: Text(
                            'السلّم — ${millionaireCount(kMillionaireRungCount)} مستوى',
                            style: const TextStyle(
                              color: MillionairePalette.amber,
                              fontSize: MillionaireType.body,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      for (int level = count; level >= 1; level--)
                        _RailRow(
                          level: level,
                          rung: rung,
                          open: open,
                          compact: compact,
                          fontSize: fontSize,
                          height: level == rung
                              ? rowHeight + (open ? 6 : (even ? 0 : 12))
                              : rowHeight,
                        ),
                      if (open)
                        Padding(
                          padding: const EdgeInsets.only(top: 8, left: 12, right: 12),
                          child: Text(
                            'الآمن القادم: ${millionaireMoneyWithPound(_nextSafe(rung))}',
                            style: const TextStyle(
                              color: MillionairePalette.gold,
                              fontSize: MillionaireType.label,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            // The scrim thins towards the top of the column, and the spotlight
            // bleeding through it read as a grey blot with no meaning. A second,
            // vertical wash over the top of the column holds that light back,
            // where the ladder has no words to be read against.
            Positioned.fill(
              child: IgnorePointer(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: FractionallySizedBox(
                    heightFactor: 0.22,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            MillionairePalette.ink.withValues(alpha: 0.92),
                            MillionairePalette.ink.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static int _nextSafe(int rung) {
    for (final int haven in <int>[5, 10, 15]) {
      if (haven > rung) {
        return kMillionaireAmounts[haven - 1];
      }
    }
    return kMillionaireAmounts.last;
  }
}

class _RailRow extends StatelessWidget {
  const _RailRow({
    required this.level,
    required this.rung,
    required this.open,
    required this.height,
    required this.compact,
    required this.fontSize,
  });

  final int level;
  final int rung;
  final bool open;
  final double height;
  final bool compact;
  final double fontSize;

  bool get _isTop => level == kMillionaireRungCount;
  bool get _isSafe => kMillionaireSafeRungs.contains(level) && !_isTop;
  bool get _isNow => level == rung;
  bool get _isNear => (level - rung).abs() == 1;

  @override
  Widget build(BuildContext context) {
    final int amount = kMillionaireAmounts[level - 1];
    // The closed rail has no number column: a rung number at this size is a
    // number the player has to decode, and a rung number that reads as another
    // rung is worse than no number. The amount identifies the rung — «32,000
    // جنيه» cannot be read as a different rung.
    // The top prize always shows its amount: it is the one number the whole
    // mode is about, and it is excluded from [_isSafe] by its own treatment.
    // The closed rail shows all fifteen amounts on both widths: nine bare bars
    // in the middle of the ladder told the player nothing about what they were
    // playing for, and a column of empty rows is busy space that reads as a bug.
    final bool showValue = !open || _isNow || _isNear || _isSafe || _isTop;

    // The pound lives on the cheque and on the open rail, where there is room
    // for it. A closed rail needs those pixels for the digits, on every width:
    // the two screens must not disagree about what the ladder is.
    final String amountText = open ? millionaireMoneyWithPound(amount) : millionaireMoney(amount);
    final Color valueColor = _isNow
        ? MillionairePalette.onAmber
        : _isTop || _isSafe
        ? MillionairePalette.gold
        : MillionairePalette.cream.withValues(alpha: 0.85);

    return GameMotion(
      event: _isNow,
      onMount: _isNow,
      beat: MotionBeat.pulse,
      child: Container(
        height: height,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: _isNow
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[MillionairePalette.amberLit, MillionairePalette.amber],
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: MillionairePalette.amber.withValues(alpha: 0.55),
                    blurRadius: 16,
                  ),
                ],
              )
            // The top prize is gold text, not a lit tab: a filled row at the
            // million read as «you are here» while the player stood on the
            // hundred, so two rungs claimed to be the current one.
            : null,
        child: Row(
          children: <Widget>[
            if (showValue)
              // The amount is what this rail exists for, so it is never allowed
              // to clip: the seven-figure rungs shrink to fit the closed width
              // instead of losing a digit off the end.
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.center,
                  child: Text(
                    amountText,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: TextStyle(
                      color: valueColor,
                      fontSize: _isNow ? fontSize : fontSize * 0.92,
                      fontWeight: _isNow ? FontWeight.w900 : FontWeight.w800,
                    ),
                  ),
                ),
              )
            else
              Expanded(child: _Bar(color: _barColor)),
            if (_isSafe && !open)
              // The gold diamond marks a safe haven: gold alone read as an
              // accident, a mark reads as a category.
              SizedBox(
                width: 14,
                child: Center(
                  child: Transform.rotate(
                    angle: 0.7854,
                    child: Container(width: 6, height: 6, color: MillionairePalette.gold),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Color get _barColor {
    if (_isTop) {
      return MillionairePalette.amber;
    }
    if (_isSafe) {
      return MillionairePalette.gold.withValues(alpha: 0.85);
    }
    return MillionairePalette.dim.withValues(alpha: 0.26);
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        height: 4,
        margin: const EdgeInsets.only(left: 4),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
      ),
    );
  }
}
