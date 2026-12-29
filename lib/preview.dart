/// The app filled with made-up data, for judging the design:
/// `tool/tablet run preview`. Keeps nothing and never touches real data.
///
/// `tool/tablet run first` is the very first start, with nothing in it.
///
/// `tool/tablet run stress` adds 10,000 entries and writes how long frames
/// take to the log.
library;

import 'dart:ui' show FrameTiming;

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'data/asset_kind.dart';
import 'data/card_bill.dart';
import 'data/database.dart';
import 'data/day.dart';
import 'data/goal_kind.dart';
import 'data/installment.dart';
import 'data/ledger.dart';
import 'data/rhythm.dart';
import 'data/seed.dart';
import 'data/tax_kind.dart';
import 'data/tax_profile.dart';
import 'data/wallet_brand.dart';
import 'data/wallet_type.dart';
import 'features/attachments/attachment_files.dart';
import 'money/entry_kind.dart';
import 'money/money.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = AppDatabase(NativeDatabase.memory());
  final ledger = Ledger(db);
  if (!_first) await fillWithEverything(ledger);
  if (_stress) {
    await _fillWithThousands(ledger);
    _logFrames();
  }
  await startApp(db, attachments: const AndroidAttachmentFiles.preview());
}

/// Something for every page to show.
Future<void> fillWithEverything(Ledger ledger) async {
  await fillWithSamples(ledger);
  await _fillMonthsBefore(ledger);
  await _addCard(ledger);
  await _addTax(ledger);
}

/// A credit card with an open bill.
Future<void> _addCard(Ledger ledger) async {
  final now = DateTime.now();
  final card = await ledger.addWallet(
    name: 'KTC',
    type: WalletType.credit,
    brand: WalletBrand.ktc,
    terms: (
      limit: const Money.baht(45000),
      statementDay: now.subtract(const Duration(days: 4)).day,
      dueDay: now.add(const Duration(days: 11)).day,
      remindDays: 3,
    ),
  );
  // An air conditioner at 0% on the card, two pieces billed already.
  final statement = now.subtract(const Duration(days: 4));
  await ledger.addPlan(
    PlanDraft(
      name: 'แอร์ห้องนอน',
      walletId: card,
      categoryId: 'seed-home',
      price: const Money.baht(18900),
      terms: const Terms(principal: Money.baht(18900), months: 10),
      firstDay: dayOfMonth(Month.of(Day.of(statement)).plus(-2), statement.day),
      done: 2,
    ),
  );
  for (final (daysAgo, baht, category, note) in [
    (16, 4290, 'shopping', 'Shopee'),
    (9, 1350, 'fuel', 'PTT'),
    (6, 890, 'food', 'ชาบู'),
    (2, 640, 'groceries', 'Lotus'),
  ]) {
    await ledger.addEntry(
      EntryDraft(
        kind: EntryKind.expense,
        amount: Money.baht(baht),
        walletId: card,
        categoryId: 'seed-$category',
        note: note,
        happenedAt: DateTime(now.year, now.month, now.day - daysAgo, 12),
      ),
    );
  }
}

/// What counts for the tax of this year, besides the salary.
Future<void> _addTax(Ledger ledger) async {
  final now = DateTime.now();
  for (final (kind, baht, tax, note) in [
    (EntryKind.expense, 24000, TaxKind.lifeInsurance, 'AIA'),
    (EntryKind.expense, 31000, TaxKind.healthInsurance, 'เมืองไทยประกันสุขภาพ'),
    (EntryKind.expense, 20000, TaxKind.rmf, 'K-RMF'),
    (EntryKind.expense, 2000, TaxKind.donationDouble, 'โรงพยาบาลศิริราช'),
  ]) {
    await ledger.addEntry(
      EntryDraft(
        kind: kind,
        amount: Money.baht(baht),
        walletId: 'seed-cash',
        note: note,
        tax: tax,
        happenedAt: DateTime(now.year, 1, 20, 12),
      ),
    );
  }
  await ledger.addEntry(
    EntryDraft(
      kind: EntryKind.income,
      amount: const Money.baht(87300),
      walletId: 'seed-cash',
      categoryId: 'seed-freelance',
      note: 'ทำเว็บ',
      withheld: const Money.baht(2700),
      happenedAt: DateTime(now.year, 1, 18, 12),
    ),
  );
  await ledger.setTaxProfile(
    now.year,
    const TaxProfile(children: 1, parents: 1),
  );
  for (final (kind, baht) in [
    (TaxKind.salary, 360000),
    (TaxKind.rent, 96000),
    (TaxKind.withheld, 4200),
    (TaxKind.social, 10500),
  ]) {
    await ledger.addTaxItem(
      TaxItemDraft(
        kind: kind,
        amount: Money.baht(baht),
        year: now.year,
        takenFrom: kind.isIncome ? null : TaxKind.salary,
      ),
    );
  }
}

/// A year of older months, so that there is something to look back at.
Future<void> _fillMonthsBefore(Ledger ledger) =>
    ledger.db.transaction(() async {
      final now = DateTime.now();
      const monthly = [
        ('home', 4500, 1),
        ('bills', 870, 6),
        ('phone', 599, 8),
        ('food', 3100, 12),
        ('groceries', 1900, 17),
        ('transport', 940, 20),
        ('shopping', 1600, 24),
      ];
      for (var back = 14; back >= 2; back--) {
        Future<void> add(EntryKind kind, int baht, String category, int day) =>
            ledger.addEntry(
              EntryDraft(
                kind: kind,
                amount: Money.baht(baht),
                walletId: 'seed-cash',
                categoryId: 'seed-$category',
                happenedAt: DateTime(now.year, now.month - back, day, 12),
              ),
            );
        await add(EntryKind.income, 16000 + back * 5 % 4 * 900, 'salary', 4);
        if (back % 5 == 0) await add(EntryKind.income, 6400, 'freelance', 15);
        if (back % 4 == 0) await add(EntryKind.expense, 5200, 'travel', 22);
        for (final (i, (category, baht, day)) in monthly.indexed) {
          final more = (back * 7 + i * 3) % 5;
          await add(EntryKind.expense, baht + baht * more ~/ 10, category, day);
        }
      }
    });

const _stress = bool.fromEnvironment('JODJANG_STRESS');
const _first = bool.fromEnvironment('JODJANG_FIRST');

Future<void> _fillWithThousands(Ledger ledger) =>
    ledger.db.transaction(() async {
      final now = DateTime.now();
      for (var i = 0; i < 10000; i++) {
        await ledger.addEntry(
          EntryDraft(
            kind: EntryKind.expense,
            amount: Money(100 + i * 37 % 50000),
            walletId: 'seed-cash',
            categoryId: 'seed-${seedExpense[i % seedExpense.length].$1}',
            note: i.isEven ? 'รายการ $i' : '',
            happenedAt: now.subtract(Duration(hours: 3 * i)),
          ),
        );
      }
    });

/// Every 120 drawn frames, one line with the usual and the slow ones.
void _logFrames() {
  final times = <int>[];
  WidgetsBinding.instance.addTimingsCallback((frames) {
    for (final FrameTiming f in frames) {
      times.add(
        f.buildDuration.inMicroseconds > f.rasterDuration.inMicroseconds
            ? f.buildDuration.inMicroseconds
            : f.rasterDuration.inMicroseconds,
      );
    }
    if (times.length < 120) return;
    times.sort();
    String ms(double part) =>
        (times[(times.length * part).floor()] / 1000).toStringAsFixed(1);
    debugPrint(
      'jodjang-frames n=${times.length} half=${ms(0.5)}ms 90%=${ms(0.9)}ms '
      '99%=${ms(0.99)}ms worst=${(times.last / 1000).toStringAsFixed(1)}ms',
    );
    times.clear();
  });
}

Future<void> fillWithSamples(Ledger ledger, {DateTime? now}) async {
  final today = now ?? DateTime.now();
  await ledger.setPreference('started', 'yes');
  await ledger.changeWallet('seed-cash', opening: const Money.baht(2100));
  final kbank = await ledger.addWallet(
    name: 'KBank',
    type: WalletType.bank,
    brand: WalletBrand.kbank,
    opening: const Money(1582500),
  );
  final next = await ledger.addWallet(
    name: 'NEXT',
    type: WalletType.bank,
    brand: WalletBrand.krungthai,
    opening: const Money.baht(12919),
  );
  final baac = await ledger.addWallet(
    name: 'BAAC',
    type: WalletType.savings,
    brand: WalletBrand.baac,
    opening: const Money.baht(8000),
  );
  final trueMoney = await ledger.addWallet(
    name: 'TrueMoney',
    type: WalletType.eWallet,
    brand: WalletBrand.trueMoney,
    opening: const Money(342750),
  );

  Future<void> add(
    int daysAgo,
    int hour,
    EntryKind kind,
    int satang,
    String wallet, {
    String? category,
    String? to,
    String note = '',
    String? person,
  }) => ledger.addEntry(
    EntryDraft(
      kind: kind,
      amount: Money(satang),
      walletId: wallet,
      toWalletId: to,
      categoryId: category == null ? null : 'seed-$category',
      note: note,
      personId: person,
      happenedAt: DateTime(
        today.year,
        today.month,
        today.day - daysAgo,
        hour,
        satang ~/ 100 % 60,
      ),
    ),
  );

  const out = EntryKind.expense;
  const cash = 'seed-cash';
  await ledger.setBudget(null, const Money.baht(12000));
  await ledger.setBudget('seed-food', const Money.baht(3000));
  await ledger.setBudget('seed-shopping', const Money.baht(1000));
  await ledger.setBudget('seed-transport', const Money.baht(800));

  Future<void> comesBack(
    int inDays,
    EntryKind kind,
    int satang,
    String wallet,
    String category,
    String note, {
    Rhythm rhythm = Rhythm.month,
    int? remindDays = 0,
  }) => ledger.addRepeat(
    RepeatDraft(
      kind: kind,
      amount: Money(satang),
      walletId: wallet,
      categoryId: 'seed-$category',
      note: note,
      rhythm: rhythm,
      next: Day.of(today).plusDays(inDays),
      remindDays: remindDays,
    ),
  );
  await comesBack(-1, out, 59900, kbank, 'phone', 'เน็ตบ้าน');
  await comesBack(0, out, 14900, next, 'subscriptions', 'Spotify');
  await comesBack(2, out, 91200, kbank, 'bills', 'ค่าไฟ', remindDays: 3);
  await comesBack(17, EntryKind.income, 2800000, kbank, 'salary', 'เงินเดือน');
  await comesBack(
    140,
    out,
    1250000,
    kbank,
    'fees',
    'ประกันรถ',
    rhythm: Rhythm.year,
    remindDays: null,
  );

  // A phone with a down payment and a flat rate, the next piece due today.
  await ledger.addPlan(
    PlanDraft(
      name: 'iPhone',
      walletId: kbank,
      categoryId: 'seed-phone',
      price: const Money.baht(32900),
      down: const Money.baht(10000),
      terms: const Terms(
        principal: Money.baht(22900),
        months: 12,
        interest: Interest.flat,
        rate: 79 * 12 * ratePerCent ~/ 100,
      ),
      firstDay: dayOfMonth(Month.of(Day.of(today)).plus(-3), today.day),
      done: 3,
      remindDays: 0,
    ),
  );

  // A car loan from before the app, and a student loan paid once a year.
  await ledger.addPlan(
    PlanDraft(
      kind: PlanKind.vehicle,
      name: 'Yaris',
      walletId: kbank,
      categoryId: 'seed-fees',
      price: const Money.baht(450000),
      terms: Terms(
        principal: const Money.baht(450000),
        months: 60,
        interest: Interest.flat,
        rate: 279 * ratePerCent ~/ 100,
      ),
      firstDay: dayOfMonth(Month.of(Day.of(today)).plus(-17), 25),
      done: 17,
      remindDays: 3,
    ),
  );
  await ledger.addPlan(
    PlanDraft(
      kind: PlanKind.student,
      name: 'กยศ.',
      walletId: kbank,
      categoryId: 'seed-fees',
      price: const Money.baht(168000),
      terms: const Terms(
        principal: Money.baht(168000),
        months: 15,
        interest: Interest.student,
        rate: ratePerCent,
      ),
      // Two years paid, the third due next 5 July.
      firstDay: Day.of(
        DateTime(
          today.year - (DateTime(today.year, 7, 5).isAfter(today) ? 2 : 1),
          7,
          5,
        ),
      ),
      done: 2,
      remindDays: 7,
    ),
  );

  // A friend paying back part of a loan and sharing a bill, money owed to a
  // brother, and a cousin who owed from before the app and has paid it all.
  const lent = EntryKind.debtOut;
  const back = EntryKind.debtIn;
  final ann = await ledger.addPerson('แอน');
  await add(12, 19, lent, 300000, kbank, person: ann, note: 'ให้ แอน ยืม');
  await add(3, 12, back, 100000, kbank, person: ann, note: 'แอน คืนเงิน');
  final brother = await ledger.addPerson('พี่โอ๊ต');
  await add(5, 18, back, 50000, cash, person: brother, note: 'ยืม พี่โอ๊ต');
  // Concert tickets for two, split with Ann.
  await add(2, 21, out, 150000, kbank, category: 'fun', note: 'ตั๋วคอนเสิร์ต');
  await add(
    2,
    21,
    lent,
    150000,
    kbank,
    person: ann,
    note: 'ส่วนของ แอน: ตั๋วคอนเสิร์ต',
  );
  final cousin = await ledger.addPerson('มุก', opening: const Money.baht(1500));
  await add(20, 10, back, 150000, kbank, person: cousin, note: 'มุก คืนเงิน');

  // Two goals, one with a wallet of its own, and three wishes: one that is
  // all there, and one that was bought.
  Future<String> goal(
    GoalKind kind,
    String name,
    String icon,
    int baht, {
    int saved = 0,
    String? walletId,
    int? months,
  }) => ledger.addGoal(
    GoalDraft(
      kind: kind,
      name: name,
      icon: icon,
      target: Money.baht(baht),
      saved: Money.baht(saved),
      walletId: walletId,
      due: months == null
          ? null
          : dayOfMonth(Month.of(Day.of(today)).plus(months), 15),
    ),
  );
  await goal(
    GoalKind.saving,
    'เที่ยวญี่ปุ่น',
    'flight',
    45000,
    saved: 12000,
    months: 8,
  );
  await goal(
    GoalKind.saving,
    'เงินสำรองฉุกเฉิน',
    'health',
    50000,
    walletId: baac,
  );
  await goal(GoalKind.wish, 'หูฟัง', 'music', 6990, saved: 6990);
  await goal(GoalKind.wish, 'PlayStation 5', 'game', 17990, saved: 4000);
  await ledger.finishGoal(
    await goal(GoalKind.wish, 'กระเป๋าเป้', 'bag', 1290, saved: 1290),
  );

  await ledger.addAsset(
    'Yaris',
    kind: AssetKind.vehicle,
    value: const Money.baht(385000),
  );
  await ledger.addAsset(
    'สร้อยทอง 1 บาท',
    kind: AssetKind.gold,
    value: const Money.baht(62000),
  );

  for (final (name, price, ticked) in [
    ('โทรหาธนาคารเรื่องบัตร', null, false),
    ('ผงซักฟอก', 129, false),
    ('ผลไม้', null, false),
    ('ไข่ไก่ 10 ฟอง', 65, true),
    ('นมสด', 47, true),
  ]) {
    final id = await ledger.addItem(
      name,
      price: price == null ? null : Money.baht(price),
    );
    if (ticked) await ledger.tickItem(id, ticked: true);
  }

  await add(40, 9, EntryKind.income, 2800000, kbank, category: 'salary');
  await add(38, 12, out, 450000, kbank, category: 'home', note: 'ค่าห้อง');
  await add(11, 9, EntryKind.income, 2800000, kbank, category: 'salary');
  await add(10, 10, out, 450000, kbank, category: 'home', note: 'ค่าห้อง');
  await add(
    8,
    20,
    out,
    41900,
    next,
    category: 'subscriptions',
    note: 'Netflix',
  );
  await add(6, 18, out, 91275, kbank, category: 'bills', note: 'ค่าไฟ');
  await add(5, 21, EntryKind.correctionDown, 2000, cash);
  await add(4, 13, out, 129000, kbank, category: 'shopping', note: 'รองเท้า');
  await add(3, 19, EntryKind.income, 150000, kbank, category: 'freelance');
  await add(2, 8, out, 4500, cash, category: 'drinks', note: 'กาแฟ');
  await add(2, 17, out, 32000, next, category: 'groceries');
  await add(1, 12, out, 8500, cash, category: 'food', note: 'ก๋วยเตี๋ยวเรือ');
  await add(1, 18, EntryKind.transfer, 100000, kbank, to: trueMoney);
  await add(0, 7, out, 4700, trueMoney, category: 'transport', note: 'BTS');
  await add(
    0,
    8,
    out,
    6500,
    cash,
    category: 'food',
    note: 'ข้าวกะเพราไก่ไข่ดาว',
  );
}
