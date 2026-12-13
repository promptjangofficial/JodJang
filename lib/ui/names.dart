import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/database.dart';
import '../data/day.dart';
import '../data/ledger.dart';
import '../data/wallet_type.dart';
import '../l10n/gen/strings.dart';
import '../money/entry_kind.dart';

/// Words and icons for records, in the language of the app.
extension Names on Strings {
  String wallet(WalletRow w) => w.name ?? typeCash;

  String walletTypeName(WalletType type) => switch (type) {
    WalletType.cash => typeCash,
    WalletType.bank => typeBank,
    WalletType.eWallet => typeEWallet,
    WalletType.savings => typeSavings,
    WalletType.credit => typeCredit,
    WalletType.investment => typeInvestment,
    WalletType.other => typeOther,
  };

  String category(CategoryRow? c) {
    if (c == null) return noCategory;
    return c.name ??
        switch (c.seedKey) {
          'food' => catFood,
          'drinks' => catDrinks,
          'groceries' => catGroceries,
          'transport' => catTransport,
          'fuel' => catFuel,
          'shopping' => catShopping,
          'bills' => catBills,
          'home' => catHome,
          'phone' => catPhone,
          'health' => catHealth,
          'fun' => catFun,
          'subscriptions' => catSubscriptions,
          'beauty' => catBeauty,
          'education' => catEducation,
          'family' => catFamily,
          'pets' => catPets,
          'travel' => catTravel,
          'gifts' => catGifts,
          'fees' => catFees,
          'salary' => catSalary,
          'freelance' => catFreelance,
          'business' => catBusiness,
          'selling' => catSelling,
          'bonus' => catBonus,
          'interest' => catInterest,
          'received' => catReceived,
          'refund' => catRefund,
          _ => catOther,
        };
  }

  String kind(EntryKind kind) => switch (kind) {
    EntryKind.expense => expense,
    EntryKind.income => income,
    EntryKind.transfer => transfer,
  };

  /// The line an entry is recognised by.
  String entryTitle(Entry e) {
    if (e.row.note.isNotEmpty) return e.row.note;
    return e.toWallet == null ? category(e.category) : transfer;
  }

  String entryDetail(Entry e) {
    if (e.toWallet case final to?) return '${wallet(e.wallet)} → ${wallet(to)}';
    return e.row.note.isEmpty
        ? wallet(e.wallet)
        : '${category(e.category)}, ${wallet(e.wallet)}';
  }

  /// Today, yesterday, or the date. The year shows when it is another one,
  /// counted the Thai way in Thai.
  String dayName(Day day, Day today) {
    if (day == today) return this.today;
    if (day == today.plusDays(-1)) return yesterday;
    final date = DateFormat('EEE d MMM', localeName).format(day.date);
    if (day.date.year == today.date.year) return date;
    return '$date ${localeName == 'th' ? day.date.year + 543 : day.date.year}';
  }

  String percent(double share) =>
      NumberFormat.percentPattern(localeName).format(share);
}

IconData walletIcon(WalletType type) => switch (type) {
  WalletType.cash => Icons.payments_outlined,
  WalletType.bank => Icons.account_balance_outlined,
  WalletType.eWallet => Icons.phone_android_rounded,
  WalletType.savings => Icons.savings_outlined,
  WalletType.credit => Icons.credit_card_rounded,
  WalletType.investment => Icons.show_chart_rounded,
  WalletType.other => Icons.wallet_rounded,
};

/// Icons a category can have. Stored by key: never rename or remove one.
const categoryIcons = <String, IconData>{
  'food': Icons.restaurant_rounded,
  'cafe': Icons.local_cafe_outlined,
  'basket': Icons.shopping_basket_outlined,
  'train': Icons.directions_transit_rounded,
  'fuel': Icons.local_gas_station_outlined,
  'bag': Icons.shopping_bag_outlined,
  'bolt': Icons.bolt_rounded,
  'home': Icons.home_outlined,
  'phone': Icons.smartphone_rounded,
  'health': Icons.favorite_border_rounded,
  'game': Icons.sports_esports_outlined,
  'repeat': Icons.autorenew_rounded,
  'spa': Icons.spa_outlined,
  'school': Icons.school_outlined,
  'family': Icons.family_restroom_rounded,
  'pet': Icons.pets_rounded,
  'flight': Icons.flight_rounded,
  'gift': Icons.card_giftcard_rounded,
  'receipt': Icons.receipt_long_outlined,
  'payments': Icons.payments_outlined,
  'work': Icons.work_outline_rounded,
  'store': Icons.storefront_rounded,
  'sell': Icons.sell_outlined,
  'star': Icons.star_border_rounded,
  'percent': Icons.percent_rounded,
  'undo': Icons.undo_rounded,
  'car': Icons.directions_car_outlined,
  'bike': Icons.two_wheeler_rounded,
  'taxi': Icons.local_taxi_outlined,
  'movie': Icons.movie_outlined,
  'music': Icons.music_note_rounded,
  'book': Icons.menu_book_rounded,
  'sport': Icons.fitness_center_rounded,
  'medicine': Icons.medication_outlined,
  'baby': Icons.child_friendly_outlined,
  'tools': Icons.build_outlined,
  'plant': Icons.local_florist_outlined,
  'computer': Icons.computer_rounded,
  'drink': Icons.local_bar_outlined,
  'tax': Icons.account_balance_outlined,
  'other': Icons.more_horiz_rounded,
};

IconData categoryIcon(CategoryRow? c) =>
    categoryIcons[c?.icon] ?? Icons.more_horiz_rounded;

IconData entryIcon(Entry e) =>
    e.toWallet == null ? categoryIcon(e.category) : Icons.swap_horiz_rounded;
