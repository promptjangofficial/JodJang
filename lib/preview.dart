/// The app filled with made-up data, for judging the design:
/// `tool/tablet run preview`. Keeps nothing and never touches real data.
library;

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'data/database.dart';
import 'data/ledger.dart';
import 'data/wallet_type.dart';
import 'money/entry_kind.dart';
import 'money/money.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = OnyxDatabase(NativeDatabase.memory());
  await fillWithSamples(Ledger(db));
  await startOnyx(db);
}

Future<void> fillWithSamples(Ledger ledger, {DateTime? now}) async {
  final today = now ?? DateTime.now();
  await ledger.setPreference('started', 'yes');
  await ledger.changeWallet('seed-cash', opening: const Money.baht(2100));
  final kbank = await ledger.addWallet(
    name: 'KBank',
    type: WalletType.bank,
    opening: const Money(1582500),
  );
  final next = await ledger.addWallet(
    name: 'NEXT',
    type: WalletType.bank,
    opening: const Money.baht(12919),
  );
  await ledger.addWallet(
    name: 'BAAC',
    type: WalletType.savings,
    opening: const Money.baht(8000),
  );
  final trueMoney = await ledger.addWallet(
    name: 'TrueMoney',
    type: WalletType.eWallet,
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
  }) => ledger.addEntry(
    EntryDraft(
      kind: kind,
      amount: Money(satang),
      walletId: wallet,
      toWalletId: to,
      categoryId: category == null ? null : 'seed-$category',
      note: note,
      happenedAt: DateTime(today.year, today.month, today.day - daysAgo, hour),
    ),
  );

  const out = EntryKind.expense;
  const cash = 'seed-cash';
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
