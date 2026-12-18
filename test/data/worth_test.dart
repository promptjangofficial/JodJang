import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/asset_kind.dart';
import 'package:jodjang/data/database.dart';
import 'package:jodjang/data/day.dart';
import 'package:jodjang/data/installment.dart';
import 'package:jodjang/data/ledger.dart';
import 'package:jodjang/data/wallet_type.dart';
import 'package:jodjang/data/worth.dart';
import 'package:jodjang/money/entry_kind.dart';
import 'package:jodjang/money/money.dart';

void main() {
  late Ledger ledger;
  var now = DateTime(2026, 12, 19, 12);

  setUp(() {
    now = DateTime(2026, 12, 19, 12);
    ledger = Ledger(AppDatabase(NativeDatabase.memory()), clock: () => now);
  });
  tearDown(() => ledger.db.close());

  Future<Worth> worth() async => Worth.of(
    wallets: await ledger.watchWallets().first,
    plans: await ledger.watchPlans().first,
    people: await ledger.watchPeople().first,
    assets: await ledger.watchAssets().first,
  );

  Future<String> plan(
    int baht, {
    String walletId = 'seed-cash',
    PlanKind kind = PlanKind.purchase,
    Interest interest = Interest.none,
    int rate = 0,
  }) => ledger.addPlan(
    PlanDraft(
      kind: kind,
      name: 'Plan',
      walletId: walletId,
      price: Money.baht(baht),
      terms: Terms(
        principal: Money.baht(baht),
        months: 10,
        interest: interest,
        rate: rate,
      ),
      firstDay: const Day(20270105),
    ),
  );

  test('nothing is worth nothing', () async {
    final w = await worth();
    expect(w.parts, isEmpty);
    expect(w.net, Money.zero);
    expect(w.beyondWallets, isFalse);
  });

  test('wallets in use are what Home already adds up', () async {
    await ledger.changeWallet('seed-cash', opening: const Money.baht(-50));
    await ledger.addWallet(
      name: 'Bank',
      type: WalletType.bank,
      opening: const Money.baht(1000),
    );
    await ledger.addWallet(
      name: 'Card',
      type: WalletType.credit,
      opening: const Money.baht(-300),
    );
    final w = await worth();
    expect(w.parts, {
      WorthPart.wallets: const Money.baht(1000),
      WorthPart.cards: const Money.baht(300),
      WorthPart.overdrawn: const Money.baht(50),
    });
    expect(w.have, const Money.baht(1000));
    expect(w.owe, const Money.baht(350));
    expect(w.net, const Money.baht(650));
    expect(w.beyondWallets, isFalse);
  });

  test('a hidden wallet still counts, on its own', () async {
    final id = await ledger.addWallet(
      name: 'Old',
      type: WalletType.bank,
      opening: const Money.baht(700),
    );
    final card = await ledger.addWallet(
      name: 'Old card',
      type: WalletType.credit,
      opening: const Money.baht(-200),
    );
    await ledger.setWalletHidden(id, hidden: true);
    await ledger.setWalletHidden(card, hidden: true);
    final w = await worth();
    expect(w.parts, {
      WorthPart.hiddenWallets: const Money.baht(700),
      WorthPart.hiddenOwed: const Money.baht(200),
    });
    expect(w.net, const Money.baht(500));
    expect(w.beyondWallets, isTrue);
  });

  test('a piece paid on a card moves between two debts', () async {
    final card = await ledger.addWallet(name: 'Card', type: WalletType.credit);
    await plan(9000, walletId: card);
    expect((await worth()).parts, {WorthPart.plans: const Money.baht(9000)});
    final p = (await ledger.watchPlans().first).single;
    await ledger.payPiece(p, p.drafts(now, note: 'n', interestNote: 'i'));
    final w = await worth();
    expect(w.parts, {
      WorthPart.cards: const Money.baht(900),
      WorthPart.plans: const Money.baht(8100),
    });
    expect(w.net, const Money.baht(-9000));
  });

  test('a loan owes its principal, so only interest costs anything', () async {
    await ledger.changeWallet('seed-cash', opening: const Money.baht(20000));
    await plan(
      10000,
      kind: PlanKind.personal,
      interest: Interest.reducing,
      rate: 12 * ratePerCent,
    );
    final before = await worth();
    expect(before.parts[WorthPart.loans], const Money.baht(10000));
    final p = (await ledger.watchPlans().first).single;
    await ledger.payPiece(p, p.drafts(now, note: 'n', interestNote: 'i'));
    expect((await worth()).net, before.net - p.next!.interest);
  });

  test('money with people only changes sides', () async {
    await ledger.changeWallet('seed-cash', opening: const Money.baht(1000));
    final ann = await ledger.addPerson('Ann');
    await ledger.addPerson('Bo', opening: const Money.baht(-400));
    await ledger.addEntry(
      EntryDraft(
        kind: EntryKind.debtOut,
        amount: const Money.baht(250),
        walletId: 'seed-cash',
        personId: ann,
        happenedAt: now,
      ),
    );
    final w = await worth();
    expect(w.parts, {
      WorthPart.wallets: const Money.baht(750),
      WorthPart.lent: const Money.baht(250),
      WorthPart.borrowed: const Money.baht(400),
    });
    expect(w.net, const Money.baht(600));
  });

  test('a thing keeps the day of its value until that changes', () async {
    final id = await ledger.addAsset(
      ' House ',
      kind: AssetKind.home,
      value: const Money.baht(2000000),
    );
    Future<Asset> asset() async => (await ledger.watchAssets().first).single;
    expect((await asset()).row.name, 'House');
    expect((await asset()).valuedDay, const Day(20261219));
    expect((await worth()).net, const Money.baht(2000000));

    now = DateTime(2027, 2, 3);
    await ledger.changeAsset(
      (await asset()).row,
      'Home',
      kind: AssetKind.home,
      value: const Money.baht(2000000),
    );
    expect((await asset()).row.name, 'Home');
    expect((await asset()).valuedDay, const Day(20261219));
    await ledger.changeAsset(
      (await asset()).row,
      'Home',
      kind: AssetKind.other,
      value: const Money.baht(2100000),
    );
    expect((await asset()).valuedDay, const Day(20270203));

    await ledger.deleteAsset(id);
    expect((await worth()).parts, isEmpty);
    await ledger.restoreAsset(id);
    expect((await worth()).have, const Money.baht(2100000));
  });
}
