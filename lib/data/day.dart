/// A calendar day where the user is, as the number yyyymmdd. Entries keep the
/// day they were made on, so travelling never moves them to another day.
extension type const Day(int number) {
  factory Day.of(DateTime local) =>
      Day(local.year * 10000 + local.month * 100 + local.day);

  DateTime get date =>
      DateTime(number ~/ 10000, number ~/ 100 % 100, number % 100);

  Day plusDays(int days) =>
      Day.of(DateTime(date.year, date.month, date.day + days));
}

/// A calendar month, as the number yyyymm.
extension type const Month(int number) {
  factory Month.of(Day day) => Month(day.number ~/ 100);

  int get _months => number ~/ 100 * 12 + number % 100 - 1;

  Month plus(int months) {
    final all = _months + months;
    return Month(all ~/ 12 * 100 + all % 12 + 1);
  }

  /// How many months [other] lies before this one.
  int since(Month other) => _months - other._months;

  DayRange get range => Period.month.around(Day(number * 100 + 1));
}

/// What to hold [month] against: the one before it. While it is still running
/// only the same days of both count, or a month that has just begun would
/// always look cheap.
({DayRange now, DayRange before}) comparedSpans(Month month, Day today) {
  final now = month.range;
  final before = month.plus(-1).range;
  if (today.number < now.from.number || today.number >= now.to.number) {
    return (now: now, before: before);
  }
  final sameDay = Day(month.plus(-1).number * 100 + today.number % 100);
  return (
    now: (from: now.from, to: today),
    before: (
      from: before.from,
      to: sameDay.number < before.to.number ? sameDay : before.to,
    ),
  );
}

/// The stretches of time the app sums up.
enum Period { day, week, month, year, all }

/// From [from] to [to], both included.
typedef DayRange = ({Day from, Day to});

const DayRange allDays = (from: Day(0), to: Day(99991231));

extension PeriodRange on Period {
  /// The whole period that contains [today]. Weeks start on Monday.
  DayRange around(Day today) {
    final d = today.date;
    return switch (this) {
      Period.day => (from: today, to: today),
      Period.week => (
        from: today.plusDays(1 - d.weekday),
        to: today.plusDays(7 - d.weekday),
      ),
      Period.month => (
        from: Day.of(DateTime(d.year, d.month)),
        to: Day.of(DateTime(d.year, d.month + 1, 0)),
      ),
      Period.year => (
        from: Day.of(DateTime(d.year)),
        to: Day.of(DateTime(d.year, 12, 31)),
      ),
      Period.all => allDays,
    };
  }
}
