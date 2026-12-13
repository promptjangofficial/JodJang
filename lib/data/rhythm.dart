import 'day.dart';

/// How often something comes back. The names are stored in the data: never
/// rename one.
enum Rhythm {
  week,
  month,
  quarter,
  year;

  /// The [n]th day after [first]. Always counted from the first one: what
  /// falls on the 31st is on the last day of a shorter month, and on the 31st
  /// again in the next long one.
  Day nth(Day first, int n) {
    final d = first.date;
    final months = switch (this) {
      Rhythm.week => 0,
      Rhythm.month => n,
      Rhythm.quarter => 3 * n,
      Rhythm.year => 12 * n,
    };
    if (this == Rhythm.week) return first.plusDays(7 * n);
    final last = DateTime(d.year, d.month + months + 1, 0);
    return Day.of(
      DateTime(last.year, last.month, d.day < last.day ? d.day : last.day),
    );
  }

  /// The days from [from] on, without end. [first] is the earliest possible.
  Iterable<Day> daysFrom(Day first, Day from) sync* {
    final a = first.date;
    final b = from.date;
    final months = (b.year - a.year) * 12 + b.month - a.month;
    // A little too early is fine: what is before [from] is passed over.
    final guess = switch (this) {
      Rhythm.week => b.difference(a).inDays ~/ 7,
      Rhythm.month => months,
      Rhythm.quarter => months ~/ 3,
      Rhythm.year => months ~/ 12,
    };
    for (var n = guess > 1 ? guess - 1 : 0; ; n++) {
      final day = nth(first, n);
      if (day.number >= from.number) yield day;
    }
  }

  /// The first day after [day].
  Day after(Day first, Day day) => daysFrom(first, day.plusDays(1)).first;
}
