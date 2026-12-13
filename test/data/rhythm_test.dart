import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/day.dart';
import 'package:jodjang/data/rhythm.dart';

void main() {
  List<int> days(Rhythm rhythm, int first, {int? from, int count = 4}) => [
    for (final d in rhythm.daysFrom(Day(first), Day(from ?? first)).take(count))
      d.number,
  ];

  test('the 31st is the last day of shorter months, then the 31st again', () {
    expect(days(Rhythm.month, 20261231, count: 5), [
      20261231,
      20270131,
      20270228,
      20270331,
      20270430,
    ]);
    expect(days(Rhythm.quarter, 20261130), [
      20261130,
      20270228,
      20270530,
      20270830,
    ]);
  });

  test('29 February is on the 28th in other years', () {
    expect(days(Rhythm.year, 20280229, count: 5), [
      20280229,
      20290228,
      20300228,
      20310228,
      20320229,
    ]);
  });

  test('weeks go on over the end of a year', () {
    expect(days(Rhythm.week, 20261221), [
      20261221,
      20261228,
      20270104,
      20270111,
    ]);
  });

  test('starting later gives the same days', () {
    for (final rhythm in Rhythm.values) {
      for (final first in [20240229, 20251231, 20260115, 20261130]) {
        final all = days(rhythm, first, count: 60);
        for (final from in all) {
          final day = Day(from);
          expect(days(rhythm, first, from: from, count: 1), [from]);
          if (from == all.last) continue;
          expect(
            rhythm.after(Day(first), day).number,
            all[all.indexOf(from) + 1],
          );
          expect(days(rhythm, first, from: day.plusDays(1).number, count: 1), [
            all[all.indexOf(from) + 1],
          ]);
        }
      }
    }
  });

  test('never before the first day', () {
    expect(days(Rhythm.month, 20261215, from: 20200101, count: 1), [20261215]);
  });
}
