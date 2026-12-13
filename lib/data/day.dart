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
