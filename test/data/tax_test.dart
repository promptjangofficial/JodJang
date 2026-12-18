import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/backup.dart';
import 'package:jodjang/data/database.dart';
import 'package:jodjang/data/day.dart';
import 'package:jodjang/data/entry_filter.dart';
import 'package:jodjang/data/ledger.dart';
import 'package:jodjang/data/tax.dart';
import 'package:jodjang/data/tax_kind.dart';
import 'package:jodjang/data/wallet_type.dart';
import 'package:jodjang/money/entry_kind.dart';
import 'package:jodjang/money/money.dart';

void main() {
  late Ledger ledger;

  setUp(() => ledger = Ledger(AppDatabase(NativeDatabase.memory())));
  tearDown(() => ledger.db.close());

  Future<TaxYear> year([int year = 2026]) async => TaxYear.of(
    year,
    await ledger
        .watchEntries(
          EntryFilter(
            range: (
              from: Day(year * 10000 + 101),
              to: Day(year * 10000 + 1231),
            ),
          ),
          limit: -1,
          taxed: true,
        )
        .first,
    await ledger.watchTaxItems(year).first,
  );

  Future<String> add(
    EntryKind kind,
    int baht, {
    String? category,
    TaxKind? tax,
    int? withheld,
    int year = 2026,
  }) => ledger.addEntry(
    EntryDraft(
      kind: kind,
      amount: Money.baht(baht),
      walletId: 'seed-cash',
      categoryId: category == null ? null : 'seed-$category',
      happenedAt: DateTime(year, 6, 15),
      tax: tax,
      withheld: withheld == null ? null : Money.baht(withheld),
    ),
  );

  Future<String> item(
    TaxKind kind,
    int baht, {
    TaxKind? from,
    int year = 2026,
  }) => ledger.addTaxItem(
    TaxItemDraft(
      kind: kind,
      amount: Money.baht(baht),
      year: year,
      takenFrom: from,
    ),
  );

  Map<String, (int, int?, int?)> lines(List<TaxLine> lines) => {
    for (final l in lines)
      l.kind.name: (
        l.total.satang ~/ 100,
        l.limit == null ? null : l.limit!.satang ~/ 100,
        l.counts == null ? null : l.counts!.satang ~/ 100,
      ),
  };

  test('an entry counts as its category, unless it says so itself', () async {
    await add(EntryKind.income, 20000, category: 'salary');
    await add(EntryKind.income, 500, category: 'salary', tax: TaxKind.none);
    await add(EntryKind.income, 800, category: 'selling');
    await add(EntryKind.income, 900, category: 'selling', tax: TaxKind.rent);
    await add(EntryKind.expense, 300, category: 'food');
    await add(EntryKind.income, 7000, category: 'salary', year: 2025);
    final now = await year();
    expect(lines(now.incomes), {
      'salary': (20000, null, null),
      'rent': (900, null, null),
    });
    expect(now.deductions, isEmpty);
    expect((await year(2025)).income, const Money.baht(7000));
  });

  test('a kind that does not fit the entry is ignored', () async {
    await add(EntryKind.expense, 100, tax: TaxKind.salary);
    await add(EntryKind.income, 100, tax: TaxKind.rmf);
    expect((await year()).isEmpty, isTrue);
  });

  test('a transfer to an investment counts too', () async {
    final fund = await ledger.addWallet(
      name: 'RMF',
      type: WalletType.investment,
    );
    await ledger.addEntry(
      EntryDraft(
        kind: EntryKind.transfer,
        amount: const Money.baht(5000),
        walletId: 'seed-cash',
        toWalletId: fund,
        happenedAt: DateTime(2026, 6, 15),
        tax: TaxKind.rmf,
      ),
    );
    expect(lines((await year()).deductions), {'rmf': (5000, 500000, 5000)});
  });

  test('what was taken off before it arrived was earned too', () async {
    final id = await add(
      EntryKind.income,
      9700,
      category: 'freelance',
      withheld: 300,
    );
    await add(EntryKind.income, 28000, category: 'salary');
    await item(TaxKind.withheld, 1125, from: TaxKind.salary);
    await item(TaxKind.social, 875, from: TaxKind.salary);
    var now = await year();
    expect(lines(now.incomes), {
      'salary': (30000, null, null),
      'work': (10000, null, null),
    });
    expect(now.withheld, const Money.baht(1425));
    expect(lines(now.deductions), {'social': (875, null, 875)});
    expect(now.line(TaxKind.salary)!.items, hasLength(2));

    await ledger.deleteEntry(id);
    now = await year();
    expect(now.withheld, const Money.baht(1125));
    expect(now.line(TaxKind.work), isNull);
    await ledger.restoreEntry(id);
    expect((await year()).withheld, const Money.baht(1425));
  });

  test('tax is only taken off income', () async {
    final id = await add(EntryKind.expense, 100, withheld: 10);
    final row = await (ledger.db.select(
      ledger.db.entries,
    )..where((e) => e.id.equals(id))).getSingle();
    expect(row.withheld, isNull);
  });

  test('life and health insurance share a limit', () async {
    await add(EntryKind.expense, 90000, tax: TaxKind.lifeInsurance);
    await add(EntryKind.expense, 30000, tax: TaxKind.healthInsurance);
    expect(lines((await year()).deductions), {
      'lifeInsurance': (90000, 100000, 90000),
      'healthInsurance': (30000, 25000, 10000),
    });
  });

  test('pension insurance first fills what the others leave', () async {
    await add(EntryKind.income, 400000, category: 'salary');
    await add(EntryKind.expense, 40000, tax: TaxKind.lifeInsurance);
    await add(EntryKind.expense, 150000, tax: TaxKind.pensionInsurance);
    // 60,000 are left of the first limit, and 15% of income is 60,000.
    expect(lines((await year()).deductions)['pensionInsurance'], (
      150000,
      120000,
      120000,
    ));
  });

  test('retirement savings share a limit, and one of income', () async {
    await add(EntryKind.income, 1000000, category: 'salary');
    await add(EntryKind.income, 500000, tax: TaxKind.dividends);
    await add(EntryKind.expense, 160000, tax: TaxKind.providentFund);
    await add(EntryKind.expense, 310000, tax: TaxKind.stateFund);
    await add(EntryKind.expense, 200000, tax: TaxKind.rmf);
    await add(EntryKind.expense, 290000, tax: TaxKind.thaiEsg);
    expect(lines((await year()).deductions), {
      'providentFund': (160000, 150000, 150000),
      'stateFund': (310000, 500000, 310000),
      // 40,000 are left of 500,000.
      // Its limit is 30% of 1,050,000: both funds above are not taxed.
      'rmf': (200000, 315000, 40000),
      // Not one of them. Dividends are part of the income for both.
      'thaiEsg': (290000, 300000, 290000),
    });
  });

  test('a share of income waits until there is some', () async {
    await add(EntryKind.expense, 50000, tax: TaxKind.rmf);
    expect(lines((await year()).deductions), {'rmf': (50000, 500000, 50000)});
  });

  test('some only count in some years', () async {
    for (final y in [2026, 2027]) {
      await item(TaxKind.floodHome, 120000, year: y);
      await item(TaxKind.thaiEsg, 200000, year: y);
      await item(TaxKind.solar, 250000, year: y);
      await item(TaxKind.donation, 5000, year: y);
    }
    expect(lines((await year()).deductions), {
      'thaiEsg': (200000, 300000, 200000),
      'solar': (250000, 200000, 200000),
      'floodHome': (120000, 100000, 100000),
      'donation': (5000, null, null),
    });
    expect(lines((await year(2027)).deductions), {
      'thaiEsg': (200000, 100000, 100000),
      'solar': (250000, 200000, 200000),
      'floodHome': (120000, 0, 0),
      'donation': (5000, null, null),
    });
  });

  test(
    'an amount added by hand is changed, deleted and brought back',
    () async {
      final id = await item(TaxKind.withheld, 100, from: TaxKind.salary);
      await ledger.changeTaxItem(
        id,
        const TaxItemDraft(
          kind: TaxKind.rent,
          amount: Money.baht(5000),
          year: 2026,
          takenFrom: TaxKind.salary,
        ),
      );
      var now = await year();
      expect(lines(now.incomes), {'rent': (5000, null, null)});
      await ledger.deleteTaxItem(id);
      expect((await year()).isEmpty, isTrue);
      await ledger.restoreTaxItem(id);
      now = await year();
      expect(now.income, const Money.baht(5000));
    },
  );

  test('the table has the totals first, and every amount once', () async {
    await add(EntryKind.income, 9700, category: 'freelance', withheld: 300);
    await add(EntryKind.expense, 30000, tax: TaxKind.healthInsurance);
    await item(TaxKind.withheld, 100);
    await item(TaxKind.social, 875, from: TaxKind.salary);
    final csv = utf8.decode(
      writeTaxCsv(await year(), (
        totals: ['Type', 'Total', 'Limit', 'Counts'],
        details: ['Date', 'Type', 'Amount', 'Taken', 'Off', 'Note'],
        withheld: 'Withheld',
        byHand: 'By hand',
        kind: (k) => k.name,
        title: (e) => '=x',
      )),
    );
    expect(csv.split('\r\n').skip(1), [
      'salary,875.00,,',
      'work,10000.00,,',
      'social,875.00,,875.00',
      'healthInsurance,30000.00,25000.00,25000.00',
      'Withheld,400.00,,',
      '',
      'Date,Type,Amount,Taken,Off,Note',
      "2026-06-15,work,9700.00,300.00,,'=x",
      "2026-06-15,healthInsurance,30000.00,,,'=x",
      '2026,withheld,,100.00,,By hand',
      '2026,social,875.00,,salary,By hand',
      '',
    ]);
  });
}
