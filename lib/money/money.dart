/// An amount in satang, the smallest unit. Never a floating point number, so
/// adding up thousands of entries stays exact.
extension type const Money(int satang) {
  const Money.baht(int baht) : satang = baht * 100;

  static const zero = Money(0);

  /// Reads `1,234.50`. Null when it is not an amount with at most two
  /// decimals.
  static Money? tryParse(String text) {
    final m = RegExp(r'^(\d{0,12})(?:\.(\d{0,2}))?$')
        .firstMatch(text.replaceAll(',', '').trim());
    if (m == null) return null;
    final whole = int.tryParse(m[1]!) ?? 0;
    final part = int.parse((m[2] ?? '').padRight(2, '0'));
    return Money(whole * 100 + part);
  }

  bool get isZero => satang == 0;
  bool get isNegative => satang < 0;
  Money get abs => Money(satang.abs());

  Money operator +(Money other) => Money(satang + other.satang);
  Money operator -(Money other) => Money(satang - other.satang);
  Money operator -() => Money(-satang);

  /// `1,234` or `1,234.50`. Satang only show when there are any. Negative
  /// amounts get a real minus sign.
  String get digits {
    final whole = (satang.abs() ~/ 100).toString();
    final part = satang.abs() % 100;
    final out = StringBuffer(isNegative ? '−' : '');
    for (var i = 0; i < whole.length; i++) {
      if (i > 0 && (whole.length - i) % 3 == 0) out.write(',');
      out.write(whole[i]);
    }
    if (part != 0) out.write('.${part.toString().padLeft(2, '0')}');
    return out.toString();
  }
}
