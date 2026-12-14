import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/features/summary/comparison.dart';
import 'package:jodjang/money/money.dart';

void main() {
  test('a chart has at most four round steps', () {
    for (final (largest, step, count) in [
      (Money.zero, 1, 1),
      (const Money(1), 1, 1),
      (const Money.baht(4), 1, 4),
      (const Money(401), 2, 3),
      (const Money.baht(29500), 10000, 3),
      (const Money.baht(40000), 10000, 4),
      (const Money(4000001), 20000, 3),
      (const Money.baht(999999999999), 500000000000, 2),
    ]) {
      expect(scaleFor(largest), (step: Money.baht(step), count: count));
    }
  });

  test('categories of both months are put side by side', () {
    expect(
      compareCategories(
        [(category: null, total: const Money.baht(50))],
        [(category: null, total: const Money.baht(80))],
      ),
      [
        (
          category: null,
          now: const Money.baht(50),
          before: const Money.baht(80),
        ),
      ],
    );
    expect(
      compareCategories(const [], [
        (category: null, total: const Money.baht(80)),
      ]).single,
      (category: null, now: Money.zero, before: const Money.baht(80)),
    );
  });
}
