import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/installment.dart';
import 'package:jodjang/money/money.dart';

int sum(List<Piece> pieces, Money Function(Piece) of) =>
    pieces.fold(0, (s, p) => s + of(p).satang);

void main() {
  test('0% is the price in equal pieces, the last takes the rest', () {
    final pieces = schedule(const Terms(principal: Money(1000000), months: 3));
    expect(
      [for (final p in pieces) p.payment.satang],
      [333334, 333334, 333332],
    );
    expect(sum(pieces, (p) => p.interest), 0);
    expect(pieces.last.left, Money.zero);
    expect([for (final p in pieces) p.number], [1, 2, 3]);
  });

  test("the Bank of Thailand's table: 8% flat is 14.45% effective", () {
    // Notice 51/2569: 100,000 baht for 12 months at 8% flat.
    const terms = Terms(
      principal: Money.baht(100000),
      months: 12,
      interest: Interest.flat,
      rate: 8 * ratePerCent,
    );
    final pieces = schedule(terms);
    expect(pieces.length, 12);
    expect(pieces.every((p) => p.payment == const Money.baht(9000)), isTrue);
    expect(sum(pieces, (p) => p.interest), 800000);
    expect(sum(pieces, (p) => p.principal), 10000000);
    // Interest falls as the price is paid off, not 1/12 every month.
    expect(pieces.first.interest.satang, closeTo(120400, 100));
    expect(pieces.last.interest.satang, closeTo(10700, 100));
    expect(effectiveRate(terms) / ratePerCent, closeTo(14.45, 0.01));
  });

  test('a flat payment from the contract sets the interest', () {
    final pieces = schedule(
      const Terms(
        principal: Money.baht(10000),
        months: 10,
        interest: Interest.flat,
        rate: 9 * ratePerCent,
        payment: Money.baht(1080),
      ),
    );
    expect(pieces.length, 10);
    expect(sum(pieces, (p) => p.interest), 80000);
    expect(pieces.last.left, Money.zero);
  });

  test('a down payment lowers the interest of a flat rate', () {
    Money interestOn(int baht) =>
        flatInterest(Money.baht(baht), 9 * ratePerCent, 12);
    expect(interestOn(20000), const Money.baht(1800));
    expect(interestOn(10000), const Money.baht(900));
  });

  test('a reducing rate pays less interest every month', () {
    const terms = Terms(
      principal: Money.baht(100000),
      months: 12,
      interest: Interest.reducing,
      rate: 12 * ratePerCent,
    );
    final pieces = schedule(terms);
    expect(pieces.length, 12);
    // 1% a month on 100,000 is 1,000 the first time.
    expect(pieces.first.interest, const Money.baht(1000));
    // The usual annuity: 8,884.88 a month.
    expect(pieces.first.payment.satang, closeTo(888488, 2));
    expect(
      pieces.last.payment.satang,
      lessThanOrEqualTo(pieces.first.payment.satang),
    );
    expect(sum(pieces, (p) => p.principal), 10000000);
    expect(pieces.last.left, Money.zero);
    expect(effectiveRate(terms) / ratePerCent, closeTo(12, 0.01));
  });

  test('a bigger payment on a reducing rate ends sooner', () {
    final pieces = schedule(
      const Terms(
        principal: Money.baht(100000),
        months: 12,
        interest: Interest.reducing,
        rate: 12 * ratePerCent,
        payment: Money.baht(20000),
      ),
      first: 4,
    );
    expect(pieces.length, 6);
    expect(pieces.first.number, 4);
    expect(pieces.last.left, Money.zero);
  });

  test('what cannot be paid off has no schedule', () {
    expect(
      schedule(
        const Terms(
          principal: Money.baht(100000),
          months: 12,
          interest: Interest.reducing,
          rate: 24 * ratePerCent,
          payment: Money.baht(2000),
        ),
      ),
      isEmpty,
    );
    expect(schedule(const Terms(principal: Money(5), months: 12)), isEmpty);
    expect(
      schedule(const Terms(principal: Money.baht(100), months: 0)),
      isEmpty,
    );
  });

  test('paying off early takes off interest that is not due yet', () {
    const flat = Terms(
      principal: Money.baht(100000),
      months: 12,
      interest: Interest.flat,
      rate: 8 * ratePerCent,
    );
    final pieces = schedule(flat);
    Money left(int done) =>
        Money(pieces.skip(done).fold(0, (s, p) => s + p.payment.satang));
    Money unearned(int done) =>
        Money(pieces.skip(done).fold(0, (s, p) => s + p.interest.satang));
    // 3 of 12 paid: at most a third, so 60% of the interest is taken off.
    expect(rebatePercent(3, 12), 60);
    expect(rebatePercent(4, 12), 60);
    expect(rebatePercent(5, 12), 70);
    expect(rebatePercent(9, 12), 100);
    final after3 = payoff(pieces, 3, Interest.flat);
    expect((left(3) - after3).satang, closeTo(unearned(3).satang * 0.6, 1));
    expect(payoff(pieces, 9, Interest.flat), left(9) - unearned(9));
    expect(payoff(pieces, 12, Interest.flat), Money.zero);

    final zero = schedule(const Terms(principal: Money.baht(9000), months: 3));
    expect(payoff(zero, 1, Interest.none), const Money.baht(6000));
  });

  test(
    "the Student Loan Fund's table: a share a year, no interest at first",
    () {
      expect(studentShares.fold(0, (s, n) => s + n), 1000);
      const terms = Terms(
        principal: Money.baht(100000),
        months: 15,
        interest: Interest.student,
        rate: ratePerCent,
      );
      final pieces = schedule(terms);
      expect(pieces.length, 15);
      expect(pieces[0].principal, const Money.baht(1500));
      expect(pieces[0].interest, Money.zero);
      // 1% a year of what is left at the start of the year.
      expect(pieces[1].principal, const Money.baht(2500));
      expect(pieces[1].interest, const Money.baht(985));
      expect(pieces.last.principal, const Money.baht(13000));
      expect(pieces.last.interest, const Money.baht(130));
      expect(pieces.last.left, Money.zero);
      expect(sum(pieces, (p) => p.principal), 10000000);
      expect(effectiveRate(terms), ratePerCent);
    },
  );

  test('after paying extra, the rest of the table gets smaller', () {
    // Five years paid, 10,000 baht extra: what is left keeps its shares.
    final rest = schedule(
      const Terms(
        principal: Money.baht(75000),
        months: 10,
        interest: Interest.student,
        rate: ratePerCent,
      ),
      first: 6,
    );
    expect(rest.first.number, 6);
    expect(rest.length, 10);
    expect(sum(rest, (p) => p.principal), 7500000);
    // 45 of the 855 tenths that are left, of 75,000 baht.
    expect(rest.first.principal.satang, (7500000 * 45 / 855).round());
    expect(rest.first.interest, const Money.baht(750));
  });
}
