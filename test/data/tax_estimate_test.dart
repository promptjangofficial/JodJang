import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/database.dart';
import 'package:jodjang/data/ledger.dart';
import 'package:jodjang/data/tax.dart';
import 'package:jodjang/data/tax_estimate.dart';
import 'package:jodjang/data/tax_kind.dart';
import 'package:jodjang/data/tax_profile.dart';
import 'package:jodjang/money/money.dart';

void main() {
  final now = DateTime(2026, 12, 19);

  TaxItemRow item(TaxKind kind, int baht, {TaxKind? from}) => TaxItemRow(
    id: '$kind$baht$from',
    kind: kind,
    amount: baht * 100,
    year: 2026,
    takenFrom: from,
    note: '',
    createdAt: now,
    updatedAt: now,
  );

  TaxEstimate estimate(
    Map<TaxKind, int> amounts, {
    TaxProfile profile = const TaxProfile(),
    List<TaxItemRow> more = const [],
  }) => TaxEstimate.of(
    TaxYear.of(2026, const [], [
      for (final MapEntry(:key, :value) in amounts.entries) item(key, value),
      ...more,
    ], profile: profile),
    profile,
  );

  int baht(Money m) {
    expect(m.satang % 100, 0);
    return m.satang ~/ 100;
  }

  // https://www.rd.go.th/fileadmin/download/insight_pasi/personalincome_61.pdf
  test('the example of the Revenue Department', () {
    final e = estimate(
      const {
        TaxKind.salary: 1200000,
        TaxKind.work: 50000,
        TaxKind.rent: 180000,
        TaxKind.profession: 680000,
        TaxKind.social: 9000,
        TaxKind.lifeInsurance: 50000,
        TaxKind.donation: 30000,
        TaxKind.withheld: 200000,
      },
      profile: const TaxProfile(
        spouse: true,
        spouseLife: Money.baht(20000),
        children: 2,
      ),
    );
    expect(
      [for (final x in e.expenses) baht(x.amount)],
      [100000, 54000, 204000],
    );
    expect(baht(e.afterExpenses), 1752000);
    expect(baht(e.afterAllowances), 1503000);
    expect(baht(e.donation), 30000);
    expect(baht(e.net), 1473000);
    expect(
      [for (final s in e.steps) baht(s.tax)],
      [0, 7500, 20000, 37500, 50000, 118250],
    );
    expect(baht(e.byNet), 233250);
    expect((baht(e.otherIncome), baht(e.byIncome)), (910000, 4550));
    expect(e.usesByIncome, isFalse);
    expect(baht(e.due), 33250);
    expect(e.mustFile, isTrue);
  });

  test('a small salary pays nothing, and gets back what was taken off', () {
    final e = estimate(const {TaxKind.salary: 300000, TaxKind.withheld: 900});
    expect(baht(e.net), 140000);
    expect(e.tax, Money.zero);
    expect(baht(e.due), -900);
    expect(e.mustFile, isTrue);
    expect(estimate(const {TaxKind.salary: 120000}).mustFile, isFalse);
    expect(estimate(const {TaxKind.work: 60001}).mustFile, isTrue);
  });

  test('each step has its own rate, up to the last', () {
    final e = estimate(const {TaxKind.salary: 10000000});
    expect(baht(e.net), 9840000);
    expect(
      [for (final s in e.steps) baht(s.tax)],
      [0, 7500, 20000, 37500, 50000, 250000, 900000, 1694000],
    );
    expect(e.steps.last.to, isNull);
    expect(baht(e.tax), 2959000);
  });

  test('0.5% of the income counts when it is more, and above 5,000', () {
    TaxEstimate shop(int income, int spent) => estimate(
      {TaxKind.business: income},
      profile: TaxProfile(
        expenses: {TaxKind.business: TaxExpense.real(Money.baht(spent))},
      ),
    );
    expect(baht(shop(1200000, 1150000).tax), 6000);
    expect(baht(shop(1000000, 990000).tax), 0);
    expect(baht(shop(1000000, 990000).byIncome), 5000);
    // 480,000 after the usual share: 19,500 is more than 6,000.
    final usual = estimate(const {TaxKind.business: 1200000});
    expect((baht(usual.tax), usual.usesByIncome), (19500, false));
    expect(baht(shop(119999, 0).byIncome), 0);
    // Spending more than was earned is not taken off other income.
    expect(shop(100000, 300000).afterExpenses, Money.zero);
  });

  test('the first 10,000 of a provident fund is an allowance', () {
    final e = estimate(const {
      TaxKind.salary: 180000,
      TaxKind.providentFund: 20000,
    });
    expect(baht(e.funds), 10000);
    expect(baht(e.expenses.single.amount), 85000);
    expect(baht(e.net), 15000);
    final state = estimate(const {
      TaxKind.salary: 180000,
      TaxKind.stateFund: 20000,
    });
    expect(baht(state.funds), 20000);
    expect(baht(state.net), 20000);
  });

  test('from 65 years 190,000 are free, where it helps the most', () {
    const old = TaxProfile(senior: true);
    final salary = estimate(const {TaxKind.salary: 500000}, profile: old);
    expect(baht(salary.net), 150000);
    final mixed = estimate(const {
      TaxKind.work: 300000,
      TaxKind.rent: 100000,
    }, profile: old);
    // 100,000 of the work above its limit, then 90,000 of the rent.
    expect([for (final x in mixed.expenses) baht(x.amount)], [100000, 3000]);
    expect(baht(mixed.net), 47000);
    final little = estimate(const {TaxKind.rent: 50000}, profile: old);
    expect((baht(little.senior), baht(little.net)), (50000, 0));
  });

  test('what is free comes off the others when that saves the 0.5%', () {
    final e = estimate(
      const {
        TaxKind.salary: 300000,
        TaxKind.business: 1100000,
        TaxKind.interest: 40000,
      },
      profile: const TaxProfile(
        senior: true,
        spouse: true,
        interest: true,
        expenses: {TaxKind.business: TaxExpense.real(Money.baht(1050000))},
      ),
    );
    expect((baht(e.otherIncome), baht(e.byIncome)), (950000, 4750));
    expect(baht(e.net), 80000);
    expect(e.tax, Money.zero);
  });

  test('the limits are a share of the income that is taxed', () {
    Money? limit(TaxKind kind, TaxEstimate e) =>
        e.allowances.firstWhere((a) => a.kind == kind).amount;
    // 40,000 fill the life insurance, then 15% of 890,000.
    final e = estimate(const {
      TaxKind.salary: 800000,
      TaxKind.work: 150000,
      TaxKind.dividends: 50000,
      TaxKind.providentFund: 120000,
      TaxKind.lifeInsurance: 40000,
      TaxKind.healthInsurance: 20000,
      TaxKind.pensionInsurance: 180000,
    });
    expect(baht(e.funds), 110000);
    expect(limit(TaxKind.pensionInsurance, e), const Money.baht(173500));
    // Dividends are not what the free 190,000 comes off.
    final old = estimate(const {
      TaxKind.work: 100000,
      TaxKind.dividends: 300000,
      TaxKind.rmf: 200000,
    }, profile: const TaxProfile(senior: true));
    expect(limit(TaxKind.rmf, old), const Money.baht(90000));
    // A provident fund needs wages.
    final none = estimate(const {
      TaxKind.work: 500000,
      TaxKind.providentFund: 5000,
    });
    expect(none.allowances.map((a) => a.kind), [null]);
  });

  test('only a couple has four parents', () {
    int parents({required bool spouse}) => baht(
      estimate(
        const {TaxKind.salary: 900000},
        profile: TaxProfile(spouse: spouse, parents: 4),
      ).allowances.firstWhere((a) => a.person == TaxPerson.parents).amount,
    );
    expect((parents(spouse: false), parents(spouse: true)), (60000, 120000));
  });

  test('interest is left out with its tax, unless the user takes it in', () {
    final tax = [
      item(TaxKind.withheld, 1500, from: TaxKind.interest),
      item(TaxKind.withheld, 1000, from: TaxKind.dividends),
    ];
    const amounts = {
      TaxKind.salary: 500000,
      TaxKind.interest: 8500,
      TaxKind.dividends: 9000,
    };
    final out = estimate(amounts, more: tax);
    expect(out.leftOut, [TaxKind.interest, TaxKind.dividends]);
    expect((baht(out.net), baht(out.withheld)), (340000, 0));
    final taken = estimate(
      amounts,
      more: tax,
      profile: const TaxProfile(interest: true),
    );
    expect(taken.leftOut, [TaxKind.dividends]);
    expect((baht(taken.net), baht(taken.withheld)), (350000, 1500));
  });

  test('donations come last, one after the other', () {
    final e = estimate(const {
      TaxKind.salary: 500000,
      TaxKind.donationDouble: 20000,
      TaxKind.donation: 50000,
    });
    expect(baht(e.donationDouble), 34000);
    expect(baht(e.donation), 30600);
    expect(baht(e.net), 275400);
  });

  test('the expenses each kind of income may have', () {
    int off(TaxKind kind, int income, [int? percent]) => baht(
      estimate(
        {kind: income},
        profile: TaxProfile(
          expenses: {if (percent != null) kind: TaxExpense.share(percent)},
        ),
      ).expenses.fold(Money.zero, (sum, x) => sum + x.amount),
    );
    expect(off(TaxKind.rights, 300000), 100000);
    expect(off(TaxKind.rent, 100000), 30000);
    expect(off(TaxKind.rent, 100000, 15), 15000);
    expect(off(TaxKind.profession, 100000), 30000);
    expect(off(TaxKind.profession, 100000, 60), 60000);
    expect(off(TaxKind.contract, 100000), 60000);
    expect(off(TaxKind.business, 100000), 60000);
    expect(off(TaxKind.business, 400000, TaxExpense.performer), 220000);
    expect(off(TaxKind.business, 2000000, TaxExpense.performer), 600000);
  });

  test('allowances for the family', () {
    final e = estimate(
      const {TaxKind.salary: 1000000},
      profile: const TaxProfile(
        spouse: true,
        children: 3,
        laterChildren: 1,
        parents: 2,
        disabled: 1,
      ),
    );
    expect(
      {for (final a in e.allowances) a.person: baht(a.amount)},
      {
        TaxPerson.self: 60000,
        TaxPerson.spouse: 60000,
        TaxPerson.children: 120000,
        TaxPerson.parents: 60000,
        TaxPerson.disabled: 60000,
      },
    );
  });

  group('what the user said', () {
    const profile = TaxProfile(
      senior: true,
      spouse: true,
      spouseLife: Money.baht(5000),
      children: 2,
      laterChildren: 1,
      parents: 1,
      disabled: 1,
      interest: true,
      halfYear: Money.baht(700),
      expenses: {
        TaxKind.rent: TaxExpense.share(15),
        TaxKind.business: TaxExpense.real(Money.baht(90)),
      },
    );

    test('is the same after it was stored', () {
      final again = TaxProfile.decode(profile.encode());
      expect(again.encode(), profile.encode());
      expect(again.expenses, profile.expenses);
    });

    test('is refused when it cannot be', () {
      for (final bad in [
        '{"children": -1}',
        '{"children": 1, "laterChildren": 2}',
        '{"parents": 5}',
        '{"expenses": {"salary": {"percent": 60}}}',
        '{"expenses": {"rent": {"percent": 60}}}',
        '[]',
      ]) {
        expect(() => TaxProfile.decode(bad), throwsA(anything), reason: bad);
      }
    });

    test('starts with the people of the closest other year', () async {
      final ledger = Ledger(AppDatabase(NativeDatabase.memory()));
      addTearDown(ledger.db.close);
      expect(await ledger.watchTaxProfile(2026).first, isNull);
      await ledger.setTaxProfile(2026, profile);
      expect(
        (await ledger.watchTaxProfile(2026).first)!.encode(),
        profile.encode(),
      );
      final next = (await ledger.watchTaxProfile(2027).first)!;
      expect((next.children, next.spouse, next.senior), (2, true, true));
      expect((next.halfYear, next.spouseLife), (Money.zero, Money.zero));
      expect(next.interest, isFalse);
      expect(next.expenses.keys, [TaxKind.rent]);
      await ledger.setTaxProfile(2027, const TaxProfile());
      expect((await ledger.watchTaxProfile(2027).first)!.children, 0);
      expect((await ledger.watchTaxProfile(2026).first)!.children, 2);
    });
  });
}
