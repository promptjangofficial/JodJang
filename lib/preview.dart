/// The app filled with made-up data, for judging the design:
/// `tool/tablet run preview`. Not part of the real app.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'features/home/home_data.dart';
import 'money/entry_kind.dart';
import 'money/money.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(OnyxApp(data: previewData, onAdd: () {}));
}

const previewData = HomeData(
  spentToday: Money.baht(245),
  spentThisMonth: Money(1248050),
  wallets: [
    WalletLine(name: 'KBank', balance: Money(2841275)),
    WalletLine(name: 'NEXT', balance: Money.baht(12500)),
    WalletLine(name: 'TrueMoney', balance: Money(438050)),
    WalletLine(name: 'เงินสด', balance: Money.baht(1860)),
  ],
  entries: [
    EntryLine(
      title: 'ข้าวกะเพราไก่ไข่ดาว',
      detail: 'อาหาร, เงินสด',
      icon: Icons.restaurant_rounded,
      amount: Money.baht(65),
      kind: EntryKind.expense,
    ),
    EntryLine(
      title: 'BTS',
      detail: 'เดินทาง, TrueMoney',
      icon: Icons.directions_transit_rounded,
      amount: Money.baht(47),
      kind: EntryKind.expense,
    ),
    EntryLine(
      title: 'KBank ไป TrueMoney',
      detail: 'โอน',
      icon: Icons.swap_horiz_rounded,
      amount: Money.baht(1000),
      kind: EntryKind.transfer,
    ),
    EntryLine(
      title: 'เงินเดือน',
      detail: 'รายได้, KBank',
      icon: Icons.payments_outlined,
      amount: Money.baht(28000),
      kind: EntryKind.income,
    ),
    EntryLine(
      title: 'ค่าไฟ',
      detail: 'บิล, KBank',
      icon: Icons.bolt_rounded,
      amount: Money(91275),
      kind: EntryKind.expense,
    ),
    EntryLine(
      title: 'Netflix',
      detail: 'ความบันเทิง, NEXT',
      icon: Icons.movie_outlined,
      amount: Money.baht(419),
      kind: EntryKind.expense,
    ),
  ],
);
