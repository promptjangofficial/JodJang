import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../money/money.dart';

/// What was spent on one category in two stretches of time.
typedef Change = ({CategoryRow? category, Money now, Money before});

/// Puts both next to each other, what costs most now first. What was only
/// spent on before is there too.
List<Change> compareCategories(
  List<CategoryTotal> now,
  List<CategoryTotal> before,
) {
  final old = {for (final t in before) t.category?.id: t.total};
  final here = {for (final t in now) t.category?.id};
  // Both are sorted already.
  return [
    for (final t in now)
      (
        category: t.category,
        now: t.total,
        before: old[t.category?.id] ?? Money.zero,
      ),
    for (final t in before)
      if (!here.contains(t.category?.id))
        (category: t.category, now: Money.zero, before: t.total),
  ];
}

/// The lines behind a chart: [count] steps of [step], the top one at or above
/// the largest amount.
typedef Scale = ({Money step, int count});

/// Round steps of 1, 2 or 5, and at most four of them.
Scale scaleFor(Money largest) {
  for (var ten = 100; ; ten *= 10) {
    for (final n in const [1, 2, 5]) {
      final step = n * ten;
      final count = (largest.satang + step - 1) ~/ step;
      if (count <= 4) return (step: Money(step), count: count < 1 ? 1 : count);
    }
  }
}
