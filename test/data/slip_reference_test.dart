import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/slip_code.dart';
import 'package:jodjang/data/slip_reference.dart';

void main() {
  test('the QR has it', () {
    final found = SlipReference.of(
      code: const PaidCode(reference: 'abc123', trueMoney: false, bank: '034'),
      words: '20261220101112123456',
    );
    expect(found?.text, 'abc123');
    expect(found?.exact, isTrue);
  });

  test('a bill has the same number in both apps', () {
    for (final words in [
      'Transaction ID 20261220101112123456',
      'x\n~20261220101112123456\ny',
      'หมายเลขการสั่งซื้อ   T0261220101112123456',
      // As it is mostly read.
      'หมายเลขการสั่งซื้อ 10261220101112123456',
      '๐261220101112123456',
      'การสั่งซื้อT0261220101112123456',
    ]) {
      final found = SlipReference.of(words: words);
      expect(found?.text, 'bill:261220101112123456', reason: words);
      expect(found?.exact, isFalse);
    }
  });

  test('other numbers are none', () {
    for (final words in [
      '',
      // There is no month 13, and no hour 25.
      '20261320101112123456',
      '20261220251112123456',
      'T026122010111212AB12C',
      '202612201011121234567',
      '1202612201011121234569',
      '2026122010111212345',
      'A20261220101112123456',
    ]) {
      expect(SlipReference.of(words: words), isNull, reason: words);
    }
    expect(SlipReference.of(code: const OtherCode()), isNull);
  });
}
