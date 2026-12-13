import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/money/money.dart';

void main() {
  test('groups thousands and hides empty satang', () {
    expect(const Money.baht(0).digits, '0');
    expect(const Money.baht(999).digits, '999');
    expect(const Money.baht(1000).digits, '1,000');
    expect(const Money.baht(1234567).digits, '1,234,567');
  });

  test('always shows two satang digits', () {
    expect(const Money(5).digits, '0.05');
    expect(const Money(123450).digits, '1,234.50');
  });

  test('negative amounts use a minus sign', () {
    expect(const Money(-24500).digits, '−245');
    expect(const Money(-50).digits, '−0.50');
  });

  test('adds exactly', () {
    var sum = Money.zero;
    for (var i = 0; i < 1000; i++) {
      sum += const Money(10);
    }
    expect(sum, const Money.baht(100));
  });

  test('reads typed amounts', () {
    expect(Money.tryParse('1,234.5'), const Money(123450));
    expect(Money.tryParse('.05'), const Money(5));
    expect(Money.tryParse(''), Money.zero);
    expect(Money.tryParse('1.234'), isNull);
    expect(Money.tryParse('-5'), isNull);
    expect(Money.tryParse('abc'), isNull);
  });
}
