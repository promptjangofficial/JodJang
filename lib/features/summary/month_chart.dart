import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/day.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/effects.dart';
import '../../ui/names.dart';
import '../../ui/press.dart';
import 'comparison.dart';

/// The colours of income and spending in charts. Checked to be told apart by
/// everyone, on the light and the dark card.
const incomeBar = Dye.blue;
const expenseBar = Dye.coralDeep;

/// Income and spending of some months next to each other. A month is chosen
/// by tapping it.
class MonthChart extends StatelessWidget {
  const MonthChart({
    super.key,
    required this.months,
    required this.totals,
    required this.first,
    required this.chosen,
    required this.onChosen,
  });

  final List<Month> months;
  final Map<Month, Totals> totals;

  /// There is nothing before this one, so it is the last to go back to.
  final Month first;
  final Month chosen;
  final ValueChanged<Month> onChosen;

  static const double _plot = 160;
  static const double _names = 28;
  static const double _side = 36;

  /// Room above the top line for half of its label.
  static const double _top = 8;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.colors;
    final shown = [for (final m in months) totals[m] ?? noTotals];
    final scale = scaleFor(
      Money(
        shown.fold(
          0,
          (most, t) =>
              math.max(most, math.max(t.income.satang, t.expense.satang)),
        ),
      ),
    );
    final most = scale.step.satang * scale.count;
    // The lines say how much the bars stand for, so they go as well.
    final hidden = AmountsHidden.of(context);
    final small = context.type.bodySmall!;
    double height(Money m) =>
        m.isZero ? 0 : math.max(2, _plot * m.satang / most);

    return SizedBox(
      height: _top + _plot + _names,
      child: Stack(
        children: [
          for (var i = 0; i <= scale.count; i++)
            Positioned(
              left: 0,
              right: 0,
              bottom: _names + _plot * i / scale.count - 8,
              height: 16,
              child: ExcludeSemantics(
                child: Row(
                  children: [
                    if (!hidden)
                      SizedBox(
                        width: _side,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            s.roundAmount(Money(scale.step.satang * i)),
                            style: small,
                          ),
                        ),
                      ),
                    Expanded(child: Container(height: 1, color: c.border)),
                  ],
                ),
              ),
            ),
          Positioned.fill(
            left: hidden ? 0 : _side,
            child: LayoutBuilder(
              builder: (context, box) {
                final slot = box.maxWidth / months.length;
                final width = ((slot - 10) / 2).clamp(3, 18).toDouble();
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, m) in months.indexed)
                      Expanded(
                        key: ValueKey(m),
                        child: Press(
                          style: PressStyle.wave,
                          selected: m == chosen,
                          color: m == chosen ? c.bg : null,
                          radius: Corner.s,
                          onTap: m.number < first.number
                              ? null
                              : () => onChosen(m),
                          label: s.monthInWords(
                            s.monthName(m),
                            hidden
                                ? s.amountHidden
                                : baht(context, shown[i].income),
                            hidden
                                ? s.amountHidden
                                : baht(context, shown[i].expense),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  _Bar(
                                    width: width,
                                    height: height(shown[i].income),
                                    color: incomeBar,
                                  ),
                                  const SizedBox(width: 2),
                                  _Bar(
                                    width: width,
                                    height: height(shown[i].expense),
                                    color: expenseBar,
                                  ),
                                ],
                              ),
                              SizedBox(
                                height: _names,
                                child: Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      s.shortMonth(m),
                                      style: m == chosen
                                          ? small.copyWith(color: c.text)
                                          : small,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Grows from the line it stands on.
class _Bar extends StatelessWidget {
  const _Bar({required this.width, required this.height, required this.color});

  final double width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween<double>(begin: 0, end: height),
    duration: Effects.span(context, Motion.long),
    curve: Motion.curve,
    builder: (_, h, _) => Container(
      width: width,
      height: h,
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
      ),
    ),
  );
}

/// What a colour in a chart stands for.
class ChartKey extends StatelessWidget {
  const ChartKey({super.key, required this.entries});

  final List<(Color, String)> entries;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: Space.m,
    runSpacing: Space.xs,
    children: [
      for (final (color, label) in entries)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(child: Text(label, style: context.type.bodySmall)),
          ],
        ),
    ],
  );
}
