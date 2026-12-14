import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/day.dart';

void main() {
  const sunday = Day(20261213);

  test('weeks run from Monday to Sunday', () {
    const week = (from: Day(20261207), to: Day(20261213));
    expect(Period.week.around(sunday), week);
    expect(Period.week.around(const Day(20261207)), week);
    expect(Period.week.around(const Day(20270101)), (
      from: const Day(20261228),
      to: const Day(20270103),
    ));
  });

  test('months end on their own last day', () {
    expect(Period.month.around(const Day(20280210)).to, const Day(20280229));
    expect(Period.month.around(sunday), (
      from: const Day(20261201),
      to: const Day(20261231),
    ));
  });

  test('months are counted across years', () {
    const january = Month(202701);
    expect(Month.of(sunday), const Month(202612));
    expect(january.plus(-1), const Month(202612));
    expect(january.plus(-13), const Month(202512));
    expect(const Month(202612).plus(1), january);
    expect(january.since(const Month(202511)), 14);
    expect(january.range, (from: const Day(20270101), to: const Day(20270131)));
  });

  group('a month is compared', () {
    test('by the same days while it is running', () {
      expect(comparedSpans(const Month(202612), const Day(20261215)), (
        now: (from: const Day(20261201), to: const Day(20261215)),
        before: (from: const Day(20261101), to: const Day(20261115)),
      ));
    });

    test('with all of a shorter one near its end', () {
      expect(
        comparedSpans(const Month(202703), const Day(20270330)).before,
        const Month(202702).range,
      );
    });

    test('as a whole when it is over, or on its last day', () {
      for (final today in const [Day(20261130), Day(20261215)]) {
        expect(comparedSpans(const Month(202611), today), (
          now: const Month(202611).range,
          before: const Month(202610).range,
        ));
      }
    });
  });

  test('adding days crosses months and years', () {
    expect(const Day(20261231).plusDays(1), const Day(20270101));
    expect(const Day(20260301).plusDays(-1), const Day(20260228));
  });
}
