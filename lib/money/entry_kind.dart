/// What an entry does with money: out, in, or from one wallet to another. A
/// correction makes a wallet match what is really in it. Debts move money that
/// is borrowed or paid back. Sums of spending and income only ever take
/// [expense] and [income], so corrections and debts are in neither.
///
/// The names are stored in the data: never rename one.
enum EntryKind {
  expense,
  income,
  transfer,
  correctionUp,
  correctionDown,

  /// Borrowed money that comes in, or lent money that comes back.
  debtIn,

  /// What is paid back of a debt, or lent. Interest is an [expense] of its own.
  debtOut;

  bool get isCorrection => this == correctionUp || this == correctionDown;
  bool get isDebt => this == debtIn || this == debtOut;

  /// Whether the money comes into its wallet.
  bool get isIn => this == income || this == correctionUp || this == debtIn;
}
