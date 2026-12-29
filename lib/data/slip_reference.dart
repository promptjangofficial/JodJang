import 'slip_code.dart';

/// What tells a payment from all others. Two slips of one payment have the
/// same one. It is saved, so it must not change. See docs/slip-formats.md.
extension type const SlipReference(String text) implements String {
  /// The one in the QR, else the number of a True App bill, which is in the
  /// order number of TrueMoney as well. Null when there is neither.
  static SlipReference? of({SlipCode? code, String words = ''}) {
    if (code is PaidCode) return SlipReference(code.reference);
    final number = _bill.firstMatch(words)?[1];
    return number == null ? null : SlipReference('$bill$number');
  }

  /// What the number of a bill begins with here.
  static const bill = 'bill:';

  /// From the QR, so without mistakes: another one is another payment. A
  /// number that was read may be wrong.
  bool get exact => !text.startsWith(bill);

  /// The way it is on the slip.
  String get number => exact ? text : text.substring(bill.length);

  /// `20` in True App and `T0` in TrueMoney, which is often misread. Then the
  /// time down to the second as yymmddhhmmss and six more digits.
  static final _bill = RegExp(
    r'(?:(?<!\S)\S{1,2}|(?<![0-9A-Za-z])(?:20|T0))(\d\d(?:0[1-9]|1[0-2])(?:0[1-9]|[12]\d|3[01])'
    r'(?:[01]\d|2[0-3])[0-5]\d[0-5]\d\d{6})(?![0-9A-Za-z])',
  );
}
