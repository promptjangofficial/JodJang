/// What something counts as for income tax: a kind of income, or something
/// that may be deducted. See `docs/thai-tax-rules.md`.
///
/// The names are stored in the data: never rename one.
enum TaxKind {
  // Income, by the section of the Revenue Code it falls under.
  salary('40(1)'),
  work('40(2)'),
  rights('40(3)'),
  interest('40(4)'),
  dividends('40(4)'),
  rent('40(5)'),
  profession('40(6)'),
  contract('40(7)'),
  business('40(8)'),

  // What may be deducted.
  social,
  lifeInsurance,
  healthInsurance,
  parentsHealth,
  pensionInsurance,
  providentFund,
  stateFund,
  savingsFund,
  rmf,
  thaiEsg,
  homeLoan,
  birth,
  socialEnterprise,
  art,
  solar,
  floodHome,
  floodVehicle,
  politics,
  donationDouble,
  donation,

  /// Tax that was already taken off before the money arrived.
  withheld,

  /// Not for tax, although its category is.
  none;

  const TaxKind([this.section]);

  /// The section of the Revenue Code. Only income has one.
  final String? section;

  bool get isIncome => section != null;
  bool get isDeduction => !isIncome && this != withheld && this != none;

  static final incomes = [
    for (final k in values)
      if (k.isIncome) k,
  ];
  static final deductions = [
    for (final k in values)
      if (k.isDeduction) k,
  ];
}
