import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/features/entry/amount_input.dart';
import 'package:jodjang/money/money.dart';

AmountInput type(String keys) =>
    keys.split('').fold(const AmountInput(), (a, k) => a.press(k));

void main() {
  test('plain numbers', () {
    expect(type('65').value, const Money.baht(65));
    expect(type('1234.5').value, const Money(123450));
    expect(type('1234.5').shown, '1,234.5');
    expect(type('.5').text, '0.5');
    expect(type('0.05').value, const Money(5));
    expect(type('').value, Money.zero);
  });

  test('sums', () {
    expect(type('65+20.5').value, const Money(8550));
    expect(type('100−30').value, const Money.baht(70));
    expect(type('65+').value, const Money.baht(65));
    expect(type('1000+20').shown, '1,000+20');
  });

  test('keys that make no sense are ignored', () {
    expect(type('+').text, '');
    expect(type('1..2').text, '1.2');
    expect(type('1.234').text, '1.23');
    expect(type('007').text, '7');
    expect(type('5+−2').text, '5−2');
    expect(type('5.+2').text, '5+2');
    expect(type('12345678901').text, '123456789');
  });

  test('00 and back', () {
    expect(type('5').press('00').text, '500');
    expect(const AmountInput().press('00').text, '0');
    expect(type('12').back.text, '1');
    expect(const AmountInput().back.text, '');
  });

  test('an existing amount can be edited', () {
    expect(AmountInput.of(const Money(123450)).value, const Money(123450));
    expect(AmountInput.of(const Money.baht(5000)).text, '5000');
  });
}
