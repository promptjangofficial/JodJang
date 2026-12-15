import 'package:intl/intl.dart';

import '../data/database.dart';
import '../data/day.dart';
import '../data/ledger.dart';
import '../data/rhythm.dart';
import '../data/wallet_type.dart';
import '../l10n/gen/strings.dart';
import '../money/entry_kind.dart';
import '../money/money.dart';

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
    EntryKind.correctionUp => correctionUp,
    EntryKind.correctionDown => correctionDown,
    EntryKind.debtIn => loanMoneyIn,
    EntryKind.debtOut => loanMoneyOut,
  };

  /// The line an entry is recognised by.
  String entryTitle(Entry e) {
    if (e.row.note.isNotEmpty) return e.row.note;
    if (e.row.kind.isCorrection) return correction;
    if (e.row.kind.isDebt) return kind(e.row.kind);
    return e.toWallet == null ? category(e.category) : transfer;
  }

  String entryDetail(Entry e) {
    if (e.toWallet case final to?) return '${wallet(e.wallet)} → ${wallet(to)}';
    return e.row.note.isEmpty || e.row.kind.isDebt
        ? wallet(e.wallet)
        : '${category(e.category)}, ${wallet(e.wallet)}';
  }

  /// The line something that comes back is recognised by.
  String repeatTitle(Repeat r) {
    if (r.row.note.isNotEmpty) return r.row.note;
    return r.category == null ? kind(r.row.kind) : category(r.category);
  }

  String repeatWallets(Repeat r) => switch (r.toWallet) {
    null => wallet(r.wallet),
    final to => '${wallet(r.wallet)} → ${wallet(to)}',
  };

  String rhythm(Rhythm rhythm) => switch (rhythm) {
    Rhythm.week => everyWeek,
    Rhythm.month => everyMonth,
    Rhythm.quarter => everyQuarter,
    Rhythm.year => everyYear,
  };

  /// Today, yesterday, or the date. The year shows when it is another one,
  /// counted the Thai way in Thai.
  String dayName(Day day, Day today) {
    if (day == today) return this.today;
    if (day == today.plusDays(-1)) return yesterday;
    return dateName(day, today);
  }

  /// Only `26 Dec`, where there is little room and the year is clear.
  String shortDate(Day day) => DateFormat('d MMM', localeName).format(day.date);

  /// The date, also when it is today.
  String dateName(Day day, Day today) {
    final date = DateFormat('EEE d MMM', localeName).format(day.date);
    if (day.date.year == today.date.year) return date;
    return '$date ${localeName == 'th' ? day.date.year + 543 : day.date.year}';
  }

  /// The name of a period, or its first and last day.
  String rangeName(DayRange range, Day today) {
    for (final (period, name) in [
      (Period.week, periodWeek),
      (Period.month, periodMonth),
      (Period.year, periodYear),
      (Period.all, periodAll),
    ]) {
      if (range == period.around(today)) return name;
    }
    String name(Day day) {
      final date = DateFormat('d MMM', localeName).format(day.date);
      if (day.date.year == today.date.year) return date;
      return '$date ${localeName == 'th' ? day.date.year + 543 : day.date.year}';
    }

    return range.from == range.to
        ? name(range.from)
        : '${name(range.from)} – ${name(range.to)}';
  }

  /// The month with its year, counted the Thai way in Thai.
  String monthName(Month month) {
    final first = month.range.from.date;
    final year = localeName == 'th' ? first.year + 543 : first.year;
    return '${DateFormat('MMMM', localeName).format(first)} $year';
  }

  String shortMonth(Month month) =>
      DateFormat('MMM', localeName).format(month.range.from.date);

  /// Some or all days of one month: `1–15 Dec` or `December`.
  String daysOfMonth(DayRange range) {
    final whole = range == Month.of(range.from).range;
    final name = DateFormat(
      whole ? 'MMMM' : 'MMM',
      localeName,
    ).format(range.from.date);
    if (whole) return name;
    final (from, to) = (range.from.date.day, range.to.date.day);
    return from == to ? '$from $name' : '$from–$to $name';
  }

  /// Short, for the side of a chart: `20K`.
  String roundAmount(Money money) =>
      NumberFormat.compact(locale: localeName).format(money.satang ~/ 100);

  String percent(double share) =>
      NumberFormat.percentPattern(localeName).format(share);
}

/// Pictures from `lib/art/pictures.dart`.
String walletPicture(WalletType type) => switch (type) {
  WalletType.cash => 'cash',
  WalletType.bank => 'bank',
  WalletType.eWallet => 'eWallet',
  WalletType.savings => 'savings',
  WalletType.credit => 'credit',
  WalletType.investment => 'investment',
  WalletType.other => 'wallet',
};

String repeatPicture(Repeat r) =>
    r.row.kind == EntryKind.transfer ? 'transfer' : r.category?.icon ?? 'other';

String entryPicture(Entry e) => switch (e.row.kind) {
  EntryKind.transfer => 'transfer',
  EntryKind.correctionUp || EntryKind.correctionDown => 'correction',
  EntryKind.debtIn || EntryKind.debtOut when e.row.personId != null => 'person',
  EntryKind.debtIn || EntryKind.debtOut => 'loan',
  EntryKind.expense || EntryKind.income => e.category?.icon ?? 'other',
};
