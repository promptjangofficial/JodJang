import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/day.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/amount_row.dart';
import '../../ui/card.dart';
import '../../ui/effects.dart';
import '../../ui/empty.dart';
import '../../ui/names.dart';
import '../../ui/page_list.dart';
import '../../ui/panel.dart';
import '../../ui/press.dart';
import '../history/entry_list.dart';
import '../home/home_cards.dart';
import 'comparison.dart';
import 'month_chart.dart';

/// One month at a glance: what came in and went out among the months around
/// it, where it went compared with the month before, and what cost most.
class SummaryTab extends ConsumerStatefulWidget {
  const SummaryTab({super.key});

  @override
  ConsumerState<SummaryTab> createState() => _SummaryTabState();
}

class _SummaryTabState extends ConsumerState<SummaryTab> {
  /// Null for the current one, whichever that is by then.
  Month? _chosen;

  /// The last month in the chart. It only moves when the chosen one would be
  /// out of sight.
  Month? _end;

  /// Every category, not only the first few.
  bool _all = false;

  /// What is on screen. Stays there while another month is being read.
  ({
    ({DayRange now, DayRange before}) spans,
    List<Change> changes,
    List<Entry> largest,
  })?
  _shown;

  static const _few = 5;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final today = ref.watch(todayProvider);
    final months = ref.watch(monthsProvider).value;
    if (months == null) return const SizedBox.shrink();
    if (months.isEmpty) {
      _shown = null;
      return CardPage(
        wide: [
          FlatCard(
            child: Empty(title: s.noEntriesTitle, body: s.noEntriesBody),
          ),
        ],
        cards: const [],
      );
    }

    // Entries can be dated ahead.
    final current = Month.of(today);
    final first = Month(math.min(months.keys.first.number, current.number));
    final last = Month(math.max(months.keys.last.number, current.number));
    final chosen = Month(
      (_chosen ?? current).number.clamp(first.number, last.number),
    );
    // Forgets a month that went with its last entry.
    if (_chosen != null) _chosen = chosen;
    final totals = months[chosen] ?? noTotals;

    final spans = comparedSpans(chosen, today);
    List<CategoryTotal>? spent(DayRange range) => ref
        .watch(categoryTotalsProvider((kind: EntryKind.expense, range: range)))
        .value;
    final now = spent(spans.now);
    final before = spent(spans.before);
    final largest = ref.watch(largestProvider(chosen.range)).value;
    if (now != null && before != null && largest != null) {
      _shown = (
        spans: spans,
        changes: compareCategories(now, before),
        largest: largest,
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        final count = box.maxWidth >= 520 ? 12 : 6;
        var end = _end ?? current;
        if (end.number > last.number) end = last;
        if (chosen.number > end.number) end = chosen;
        if (end.since(chosen) >= count) end = chosen.plus(count - 1);
        _end = end;
        return CardPage(
          wide: [
            _MonthLine(
              name: s.monthName(chosen),
              onBefore: chosen.number > first.number
                  ? () => setState(() => _chosen = chosen.plus(-1))
                  : null,
              onAfter: chosen.number < last.number
                  ? () => setState(() => _chosen = chosen.plus(1))
                  : null,
            ),
            FlatCard(
              title: s.incomeAndSpending,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    // One may have shrunk to fit.
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (i, (label, money)) in [
                        (s.earned, totals.income),
                        (s.spent, totals.expense),
                        (s.left, totals.income - totals.expense),
                      ].indexed) ...[
                        if (i > 0) const SizedBox(width: Space.m),
                        Expanded(
                          child: Figure(label: label, money: money),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: Space.m),
                  MonthChart(
                    months: [for (var i = count - 1; i >= 0; i--) end.plus(-i)],
                    totals: months,
                    first: first,
                    chosen: chosen,
                    onChosen: (m) => setState(() => _chosen = m),
                  ),
                  const SizedBox(height: Space.s),
                  ChartKey(
                    entries: [
                      (incomeBar, s.income),
                      (expenseBar, s.tabSpending),
                    ],
                  ),
                ],
              ),
            ),
          ],
          cards: [
            if (_shown case (:final spans, :final changes, :final largest)) ...[
              _ChangesCard(
                spans: spans,
                changes: changes,
                limit: _all ? null : _few,
                onAll: () => setState(() => _all = true),
              ),
              if (largest.isNotEmpty)
                FlatCard(
                  title: s.biggest,
                  child: Column(
                    children: [
                      for (final e in largest)
                        EntryRowTile(e, day: s.dayName(Day(e.row.day), today)),
                    ],
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

/// The chosen month, and the way to the ones beside it.
class _MonthLine extends StatelessWidget {
  const _MonthLine({required this.name, this.onBefore, this.onAfter});

  final String name;

  /// Null when there is nothing on that side.
  final VoidCallback? onBefore;
  final VoidCallback? onAfter;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    Widget step(IconData icon, String label, VoidCallback? onTap) =>
        SizedBox.square(
          dimension: 42,
          child: onTap == null
              ? null
              : RoundButton(icon: icon, label: label, onTap: onTap),
        );
    return Row(
      children: [
        step(Icons.chevron_left_rounded, s.monthBefore, onBefore),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(name, style: context.type.titleLarge),
          ),
        ),
        step(Icons.chevron_right_rounded, s.monthAfter, onAfter),
      ],
    );
  }
}

/// Where the money went, next to the month before. It only says how things
/// are: more and less look the same.
class _ChangesCard extends StatelessWidget {
  const _ChangesCard({
    required this.spans,
    required this.changes,
    required this.limit,
    required this.onAll,
  });

  final ({DayRange now, DayRange before}) spans;
  final List<Change> changes;

  /// Null for all.
  final int? limit;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.colors;
    Money sum(Money Function(Change) of) =>
        changes.fold(Money.zero, (sum, x) => sum + of(x));
    final now = sum((x) => x.now);
    final before = sum((x) => x.before);
    final longest = changes.fold(
      1,
      (most, x) => math.max(most, math.max(x.now.satang, x.before.satang)),
    );
    final days = s.daysOfMonth(spans.before);
    // What is dated later this month is not in here, so it says which days are.
    final running = spans.now != Month.of(spans.now.from).range;
    final difference = now - before;
    final amount = baht(context, difference.abs);
    final old = c.textSoft.withValues(alpha: 0.7);

    String change(Change x) {
      // Without a month before, the share says more.
      if (before.isZero) return s.percent(x.now.satang / now.satang);
      final by = x.now - x.before;
      if (by.isZero) return s.noChange;
      final amount = baht(context, by.abs);
      return by.isNegative ? s.less(amount) : s.more(amount);
    }

    return FlatCard(
      title: s.topSpending,
      trailing: limit == null || changes.length <= limit!
          ? null
          : Press(
              onTap: onAll,
              style: PressStyle.marks,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  s.seeAll,
                  style: context.type.labelLarge!.copyWith(
                    color: c.coralStrong,
                  ),
                ),
              ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (changes.isEmpty)
            Text(s.nothingSpent, style: context.type.bodyMedium),
          if (!before.isZero)
            Text(
              difference.isZero
                  ? s.spentSame(days)
                  : difference.isNegative
                  ? s.spentLess(amount, days)
                  : s.spentMore(amount, days),
              style: context.type.bodyMedium,
            ),
          if (running || !before.isZero) ...[
            const SizedBox(height: Space.s),
            ChartKey(
              entries: [
                (expenseBar, s.daysOfMonth(spans.now)),
                if (!before.isZero) (old, days),
              ],
            ),
            const SizedBox(height: Space.xs),
          ],
          for (final x in changes.take(limit ?? changes.length))
            Padding(
              key: ValueKey(x.category?.id),
              padding: const EdgeInsets.only(bottom: Space.s),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AmountRow(
                    mark: Art(
                      x.category?.icon ?? 'other',
                      size: 42,
                      tinted: true,
                    ),
                    title: s.category(x.category),
                    detail: change(x),
                    amount: Amount(x.now),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 54),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Line(x.now.satang / longest, expenseBar),
                        if (!before.isZero) ...[
                          const SizedBox(height: 2),
                          _Line(x.before.satang / longest, old),
                        ],
                      ],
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

/// As long as its share of the longest one.
class _Line extends StatelessWidget {
  const _Line(this.share, this.color);

  final double share;
  final Color color;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween<double>(begin: 0, end: share),
    duration: Effects.span(context, Motion.long),
    curve: Motion.curve,
    builder: (_, v, _) => Align(
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: v,
        child: Container(
          height: 6,
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.horizontal(
              right: Radius.circular(3),
            ),
          ),
        ),
      ),
    ),
  );
}
