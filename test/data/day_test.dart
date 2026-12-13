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

  test('adding days crosses months and years', () {
    expect(const Day(20261231).plusDays(1), const Day(20270101));
    expect(const Day(20260301).plusDays(-1), const Day(20260228));
  });
}
