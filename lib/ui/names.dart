import 'package:intl/intl.dart';

import '../art/marks.dart';
import '../art/pictures.dart';
import '../data/database.dart';
import '../data/day.dart';
import '../data/ledger.dart';
import '../data/rhythm.dart';
import '../data/tax_estimate.dart';
import '../data/tax_kind.dart';
import '../data/tax_profile.dart';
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

  String pictureGroup(PictureGroup group) => switch (group) {
    PictureGroup.food => pictureFood,
    PictureGroup.travel => pictureTravel,
    PictureGroup.home => pictureHome,
    PictureGroup.shopping => pictureShopping,
    PictureGroup.health => pictureHealth,
    PictureGroup.fun => pictureFun,
    PictureGroup.family => pictureFamily,
    PictureGroup.money => pictureMoney,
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
          'delivery' => catDelivery,
          'snacks' => catSnacks,
          'rent' => catRent,
          'clothes' => catClothes,
          'insurance' => catInsurance,
          'taxi' => catTaxi,
          'vehicle' => catVehicle,
          'water' => catWater,
          'internet' => catInternet,
          'household' => catHousehold,
          'medicine' => catMedicine,
          'sport' => catSport,
          'children' => catChildren,
          'merit' => catMerit,
          'occasions' => catOccasions,
          'lottery' => catLottery,
          'allowance' => catAllowance,
          'overtime' => catOvertime,
          'dividends' => catDividends,
          'rental' => catRental,
          'support' => catSupport,
          'cashback' => catCashback,
          _ => catOther,
        };
  }

  String taxKind(TaxKind kind) => switch (kind) {
    TaxKind.salary => taxSalary,
    TaxKind.work => taxWork,
    TaxKind.rights => taxRights,
    TaxKind.interest => taxInterest,
    TaxKind.dividends => taxDividends,
    TaxKind.rent => taxRent,
    TaxKind.profession => taxProfession,
    TaxKind.contract => taxContract,
    TaxKind.business => taxBusiness,
    TaxKind.social => taxSocial,
    TaxKind.lifeInsurance => taxLife,
    TaxKind.healthInsurance => taxHealth,
    TaxKind.parentsHealth => taxParentsHealth,
    TaxKind.pensionInsurance => taxPension,
    TaxKind.providentFund => taxProvident,
    TaxKind.stateFund => taxStateFund,
    TaxKind.savingsFund => taxSavingsFund,
    // Both are called that in either language.
    TaxKind.rmf => 'RMF',
    TaxKind.thaiEsg => 'Thai ESG',
    TaxKind.homeLoan => taxHomeLoan,
    TaxKind.birth => taxBirth,
    TaxKind.socialEnterprise => taxSocialEnterprise,
    TaxKind.art => taxArt,
    TaxKind.solar => taxSolar,
    TaxKind.floodHome => taxFloodHome,
    TaxKind.floodVehicle => taxFloodVehicle,
    TaxKind.politics => taxPolitics,
    TaxKind.donationDouble => taxDonationDouble,
    TaxKind.donation => taxDonation,
    TaxKind.withheld => taxWithheld,
    TaxKind.none => taxNone,
  };

  /// What has to be known about it. Null when the name says it all.
  String? taxHint(TaxKind kind) => switch (kind) {
    TaxKind.salary => taxHintSalary,
    TaxKind.interest => taxHintInterest,
    TaxKind.dividends => taxHintDividends,
    TaxKind.lifeInsurance => taxHintLife,
    TaxKind.pensionInsurance => taxHintPension,
    TaxKind.rmf || TaxKind.thaiEsg => taxHintEsg,
    TaxKind.birth => taxHintBirth,
    TaxKind.art => taxHintArt,
    TaxKind.solar => taxHintSolar,
    TaxKind.floodHome || TaxKind.floodVehicle => taxHintFlood,
    TaxKind.donationDouble => taxHintDonationDouble,
    TaxKind.donation => taxHintDonation,
    TaxKind.withheld => taxHintWithheld,
    _ => null,
  };

  String taxPerson(TaxPerson person) => switch (person) {
    TaxPerson.self => taxSelf,
    TaxPerson.spouse => taxSpouseRow,
    TaxPerson.spouseLife => taxSpouseLife,
    TaxPerson.children => taxChildren,
    TaxPerson.parents => taxParents,
    TaxPerson.disabled => taxDisabled,
  };

  /// How [expense] for [kind] is worked out, or for a salary without one.
  String taxExpense(TaxKind kind, TaxExpense? expense) {
    if (expense == null || kind == TaxKind.rights && expense.percent != null) {
      return taxHalf('฿100,000');
    }
    final share = expense.percent;
    if (share == null) return taxReal;
    final what = switch ((kind, share)) {
      (TaxKind.rent, 30) => taxRentBuilding,
      (TaxKind.rent, 20) => taxRentFarm,
      (TaxKind.rent, 15) => taxRentLand,
      (TaxKind.rent, _) => taxRentOther,
      (TaxKind.profession, 60) => taxProfessionMedicine,
      (TaxKind.profession, _) => taxProfessionMost,
      (TaxKind.business, TaxExpense.performer) => taxBusinessPerformer,
      (TaxKind.business, _) => taxBusinessListed,
      _ => null,
    };
    final rate = kind == TaxKind.business && share == TaxExpense.performer
        ? '60% / 40%'
        : percent(share / 100);
    return what == null ? rate : '$what, $rate';
  }

  /// A calendar year, counted the Thai way in Thai.
  String yearName(int year) => '${localeName == 'th' ? year + 543 : year}';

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

  /// The day of an entry and its time, as far as that is known.
  String dayAndTime(Entry e, Day today) => [
    dayName(Day(e.row.day), today),
    if (e.at case final at?) clock(at),
  ].join(' ');

  /// The time of day, as on slips: `12:42`.
  String clock(DateTime at) => DateFormat('HH:mm', 'en').format(at);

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

/// The mark of a wallet's bank or app, or else the picture of its type.
String walletPicture(WalletRow w) => switch (w.brand) {
  final brand? => markOf(brand),
  null => walletTypePicture(w.type),
};

/// Pictures from `lib/art/pictures.dart`.
String walletTypePicture(WalletType type) => switch (type) {
  WalletType.cash => 'cash',
  WalletType.bank => 'bank',
  WalletType.eWallet => 'eWallet',
  WalletType.savings => 'savings',
  WalletType.credit => 'credit',
  WalletType.investment => 'investment',
  WalletType.other => 'wallet',
};

String taxPicture(TaxKind kind) => switch (kind) {
  TaxKind.salary => 'payments',
  TaxKind.work => 'work',
  TaxKind.rights => 'book',
  TaxKind.interest => 'percent',
  TaxKind.dividends => 'investment',
  TaxKind.rent => 'home',
  TaxKind.profession => 'medicine',
  TaxKind.contract => 'tools',
  TaxKind.business => 'store',
  TaxKind.social => 'health',
  TaxKind.lifeInsurance => 'family',
  TaxKind.healthInsurance => 'medicine',
  TaxKind.parentsHealth => 'family',
  TaxKind.pensionInsurance => 'savings',
  TaxKind.providentFund => 'savings',
  TaxKind.stateFund => 'bank',
  TaxKind.savingsFund => 'savings',
  TaxKind.rmf => 'investment',
  TaxKind.thaiEsg => 'plant',
  TaxKind.homeLoan => 'home',
  TaxKind.birth => 'baby',
  TaxKind.socialEnterprise => 'store',
  TaxKind.art => 'star',
  TaxKind.solar => 'bolt',
  TaxKind.floodHome => 'tools',
  TaxKind.floodVehicle => 'car',
  TaxKind.politics => 'receipt',
  TaxKind.donationDouble => 'school',
  TaxKind.donation => 'gift',
  TaxKind.withheld => 'tax',
  TaxKind.none => 'other',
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
