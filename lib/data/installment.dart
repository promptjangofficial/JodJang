import 'package:flutter/foundation.dart' show immutable;

import '../money/money.dart';

/// What a plan is for. Stored by name: never rename one.
enum PlanKind {
  /// Something bought in instalments: every piece is spending.
  purchase,

  /// Borrowed money. What is borrowed and paid back is neither income nor
  /// spending: only the interest is spending.
  personal,
  vehicle,
  student,
  home,
  other;

  bool get isLoan => this != purchase;
}

/// How a plan charges for the time. Stored by name: never rename one.
enum Interest {
  /// 0%: the price in equal pieces.
  none,

  /// A rate of the whole amount for every month, however much is paid off.
  /// Most shops, finance companies and card plans work like this.
  flat,

  /// A rate of what is still owed, so every piece pays less interest.
  reducing,

  /// The Student Loan Fund's yearly pieces: a set share of the principal each
  /// year, as in [studentShares], and a yearly rate of what is still owed,
  /// none in the first year. See docs/thai-debt-rules.md.
  student;

  /// Whether the pieces come once a year instead of every month.
  bool get yearly => this == student;
}

/// The share of the principal the Student Loan Fund asks for in each of the
/// 15 years, in tenths of a per cent. They add up to 1000.
const studentShares = [
  15, 25, 30, 35, 40, 45, 50, 60, 70, 80, 90, 100, 110, 120, 130, //
];

/// Rates are whole millionths a year, so no money is ever worked out with
/// floating point: 8% is 80000, 0.69% a month is 82800.
const ratePerCent = 10000;

/// Satang × [rate] for one month, rounded to the nearest satang.
int monthOf(int satang, int rate) {
  const year = 12 * 100 * ratePerCent;
  return (satang * rate + year ~/ 2) ~/ year;
}

/// What a plan asks for from one piece on, as the contract says it.
@immutable
class Terms {
  const Terms({
    required this.principal,
    required this.months,
    this.interest = Interest.none,
    this.rate = 0,
    this.payment,
  });

  /// What is still borrowed: the price less the down payment.
  final Money principal;
  final int months;
  final Interest interest;

  /// Millionths a year. Of [principal] when [Interest.flat], of what is left
  /// when [Interest.reducing].
  final int rate;

  /// What every piece is, as in the contract, when it differs from what the
  /// app works out. Contracts often round it to whole baht.
  final Money? payment;
}

/// One monthly piece.
@immutable
class Piece {
  const Piece({
    required this.number,
    required this.payment,
    required this.interest,
    required this.left,
  });

  /// Counted from 1.
  final int number;
  final Money payment;

  /// The part of [payment] that is interest. The rest pays off the price.
  final Money interest;

  /// What is still borrowed after this piece.
  final Money left;

  Money get principal => payment - interest;
}

/// Every piece of [terms], numbered from [first]. Empty when the terms
/// cannot be paid off, such as a payment that does not even cover the
/// interest.
List<Piece> schedule(Terms terms, {int first = 1}) {
  final p = terms.principal.satang;
  final n = terms.months;
  if (p <= 0 || n <= 0) return const [];
  return switch (terms.interest) {
    Interest.none => _equal(p, p, n, terms.payment?.satang, first),
    Interest.flat => _flat(terms, first),
    Interest.reducing => _reducing(terms, first),
    Interest.student => _student(terms, first),
  };
}

/// What is left in shares of [studentShares], from piece [first] on, with a
/// yearly rate on what is left. The rest of the table is spread over what is
/// still owed, so paying extra makes every piece after it smaller.
List<Piece> _student(Terms t, int first) {
  int share(int number) => studentShares[(number - 1).clamp(0, 14)];
  final last = first + t.months - 1;
  var shares = 0;
  for (var n = first; n <= last; n++) {
    shares += share(n);
  }
  final pieces = <Piece>[];
  final principal = t.principal.satang;
  var paid = 0;
  var counted = 0;
  for (var n = first; n <= last; n++) {
    counted += share(n);
    // Rounded from the start, so the pieces always add up to the principal.
    final upTo = n == last
        ? principal
        : (principal * counted + shares ~/ 2) ~/ shares;
    final left = principal - paid;
    final interest = n == 1 ? 0 : (left * t.rate + _year ~/ 2) ~/ _year;
    pieces.add(
      Piece(
        number: n,
        payment: Money(upTo - paid + interest),
        interest: Money(interest),
        left: Money(principal - upTo),
      ),
    );
    paid = upTo;
  }
  return pieces;
}

const _year = 100 * ratePerCent;

/// [total] in [n] equal pieces, the last one taking what is left over. With
/// [interest] the pieces are split as by [effectiveRate], which is how the
/// Bank of Thailand wants flat rates shown.
List<Piece> _equal(int principal, int total, int n, int? fixed, int first) {
  var payment = fixed ?? (total + n - 1) ~/ n;
  // Rounding up could leave nothing for the last piece of a tiny amount.
  if (fixed == null && payment * (n - 1) >= total) payment = total ~/ n;
  if (payment <= 0 || payment * (n - 1) >= total) return const [];
  final payments = [
    for (var i = 1; i < n; i++) payment,
    total - payment * (n - 1),
  ];
  return _split(principal, payments, first);
}

List<Piece> _flat(Terms t, int first) {
  final p = t.principal.satang;
  final n = t.months;
  if (t.payment case final fixed?) {
    // A payment from the contract: all pieces are that, and the interest is
    // what they come to beyond the price.
    if (fixed.satang * n < p) return const [];
    return _split(p, [for (var i = 0; i < n; i++) fixed.satang], first);
  }
  final interest = flatInterest(t.principal, t.rate, n).satang;
  return _equal(p, p + interest, n, null, first);
}

/// The interest of a flat rate over [months].
Money flatInterest(Money principal, int rate, int months) =>
    Money(monthOf(principal.satang * months, rate));

List<Piece> _reducing(Terms t, int first) {
  final p = t.principal.satang;
  final n = t.months;
  final rate = t.rate;
  if (t.payment case final fixed?) {
    return _payDown(p, rate, fixed.satang, first, limit: 1200);
  }
  if (rate == 0) return _equal(p, p, n, null, first);
  // The smallest payment that is paid off in n months.
  var low = (p + n - 1) ~/ n;
  var high = p + monthOf(p, rate) * n;
  while (low < high) {
    final mid = (low + high) ~/ 2;
    if (_lastOf(p, rate, mid, n) <= mid) {
      high = mid;
    } else {
      low = mid + 1;
    }
  }
  return _payDown(p, rate, low, first, limit: n);
}

/// What the last of [n] pieces of [payment] would have to be.
int _lastOf(int p, int rate, int payment, int n) {
  var left = p;
  for (var i = 1; i < n; i++) {
    left += monthOf(left, rate) - payment;
    if (left <= 0) return 0;
  }
  return left + monthOf(left, rate);
}

/// Pieces of [payment] on what is left, until it is paid off. Empty when that
/// takes more than [limit] pieces.
List<Piece> _payDown(
  int p,
  int rate,
  int payment,
  int first, {
  required int limit,
}) {
  final pieces = <Piece>[];
  var left = p;
  while (left > 0) {
    if (pieces.length >= limit) return const [];
    final interest = monthOf(left, rate);
    final pay = left + interest <= payment ? left + interest : payment;
    if (pay <= interest) return const [];
    left -= pay - interest;
    pieces.add(
      Piece(
        number: first + pieces.length,
        payment: Money(pay),
        interest: Money(interest),
        left: Money(left),
      ),
    );
  }
  return pieces;
}

/// Splits [payments] into interest and price at the rate that makes them
/// pay off [principal] exactly. The last one takes the rounding.
List<Piece> _split(int principal, List<int> payments, int first) {
  final rate = _rateOf(principal, payments);
  final pieces = <Piece>[];
  var left = principal;
  for (final (i, pay) in payments.indexed) {
    final last = i == payments.length - 1;
    var interest = last ? pay - left : monthOf(left, rate);
    if (interest > pay) interest = pay;
    if (interest < 0) interest = 0;
    left -= pay - interest;
    pieces.add(
      Piece(
        number: first + i,
        payment: Money(pay),
        interest: Money(interest),
        left: Money(left < 0 ? 0 : left),
      ),
    );
  }
  return pieces;
}

/// The yearly rate on what is left that [payments] pay off [principal] at.
int _rateOf(int principal, List<int> payments) {
  int leftAfter(int rate) {
    var left = principal;
    for (final pay in payments) {
      left += monthOf(left, rate) - pay;
    }
    return left;
  }

  if (leftAfter(0) >= 0) return 0;
  var low = 0;
  var high = 1000 * ratePerCent; // 1000% a year
  while (low < high) {
    final mid = (low + high) ~/ 2;
    if (leftAfter(mid) < 0) {
      low = mid + 1;
    } else {
      high = mid;
    }
  }
  return low;
}

/// The true yearly rate of [terms], interest on what is left, as contracts
/// call the effective rate. The same as the rate for [Interest.reducing] and
/// [Interest.student].
int effectiveRate(Terms terms) {
  if (terms.interest == Interest.student) return terms.rate;
  final pieces = schedule(terms);
  if (pieces.isEmpty) return 0;
  return _rateOf(terms.principal.satang, [
    for (final p in pieces) p.payment.satang,
  ]);
}

/// About what paying everything off at once costs once [done] of [pieces]
/// are paid. The interest that is not due yet is taken off: all of it, or for
/// a flat rate the share the Bank of Thailand asks of hire purchase. A lender
/// may want more or less, so this is only an estimate.
Money payoff(List<Piece> pieces, int done, Interest interest) {
  final rest = pieces.skip(done).toList();
  if (rest.isEmpty) return Money.zero;
  final left = rest.fold(0, (sum, p) => sum + p.principal.satang);
  if (interest != Interest.flat) return Money(left);
  final unearned = rest.fold(0, (sum, p) => sum + p.interest.satang);
  final share = rebatePercent(done, pieces.length);
  return Money(left + unearned - (unearned * share + 99) ~/ 100);
}

/// How much of the interest not due yet hire purchase takes off when
/// everything is paid early: 60% while at most a third is paid, 70% up to two
/// thirds, then all of it. See docs/thai-debt-rules.md.
int rebatePercent(int done, int of) =>
    done * 3 <= of ? 60 : (done * 3 <= of * 2 ? 70 : 100);
