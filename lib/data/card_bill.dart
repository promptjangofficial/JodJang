import 'package:flutter/foundation.dart' show immutable;

import '../money/money.dart';
import 'day.dart';

/// What belongs to a credit card and to no other wallet.
typedef CardTerms = ({
  Money? limit,
  int? statementDay,
  int? dueDay,
  int? remindDays,
});

const CardTerms noTerms = (
  limit: null,
  statementDay: null,
  dueDay: null,
  remindDays: null,
);

/// The [day]th of [month], or its last day when it is shorter.
Day dayOfMonth(Month month, int day) {
  final last = month.range.to;
  final wanted = Day(month.number * 100 + day);
  return wanted.number < last.number ? wanted : last;
}

/// The last day whose bill is made up. Everything on that day is still in it,
/// so today never counts.
Day lastStatement(int statementDay, Day today) {
  final month = Month.of(today);
  final day = dayOfMonth(month, statementDay);
  return day.number < today.number
      ? day
      : dayOfMonth(month.plus(-1), statementDay);
}

/// When the bill of [statement] has to be paid. Whether that is in the same
/// month follows from the days as they are in a long month, or two bills
/// could fall on one day.
Day dueAfter(Day statement, {required int statementDay, required int dueDay}) =>
    dayOfMonth(Month.of(statement).plus(dueDay > statementDay ? 0 : 1), dueDay);

/// The least that has to be paid of a card bill, in per cent. The Bank of
/// Thailand keeps it at 8 until the end of 2028; its rule is 10.
/// See docs/thai-debt-rules.md.
int minimumPercent(Day due) => due.number <= 20281231 ? 8 : 10;

/// The bill of a credit card that was made up last.
@immutable
class CardBill {
  const CardBill({
    required this.walletId,
    required this.statement,
    required this.due,
    required this.billed,
    required this.paid,
    required this.owed,
  });

  final String walletId;
  final Day statement;
  final Day due;

  /// What was owed at the end of [statement].
  final Money billed;

  /// What was moved onto the card since then, until today. A refund is not a
  /// payment: it makes the next bill smaller.
  final Money paid;

  /// Everything that is owed today.
  final Money owed;

  /// Never more than is owed, as after a refund of everything.
  Money get left {
    final open = billed.satang - paid.satang;
    if (open <= 0) return Money.zero;
    return open < owed.satang ? Money(open) : owed;
  }

  /// What will be on the next bill.
  Money get later => owed.satang > left.satang ? owed - left : Money.zero;

  /// When the bill after this one is due.
  Day? next(CardTerms card) {
    final (:statementDay, :dueDay, limit: _, remindDays: _) = card;
    if (statementDay == null || dueDay == null) return null;
    final month = Month.of(statement).plus(1);
    return dueAfter(
      dayOfMonth(month, statementDay),
      statementDay: statementDay,
      dueDay: dueDay,
    );
  }

  /// About the least that still has to be paid. Zero once it is.
  Money get minimum {
    final least = (billed.satang * minimumPercent(due) + 99) ~/ 100;
    final open = least - paid.satang;
    if (open <= 0) return Money.zero;
    return open < left.satang ? Money(open) : left;
  }
}
