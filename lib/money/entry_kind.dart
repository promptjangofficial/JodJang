/// What an entry does with money: out, in, or from one wallet to another. A
/// correction makes a wallet match what is really in it. Sums of spending and
/// income only ever take [expense] and [income], so it is in neither.
///
/// The names are stored in the data: never rename one.
enum EntryKind {
  expense,
  income,
  transfer,
  correctionUp,
  correctionDown;

  bool get isCorrection => this == correctionUp || this == correctionDown;
}
