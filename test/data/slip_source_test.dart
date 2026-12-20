import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/slip_code.dart';
import 'package:jodjang/data/slip_source.dart';

void main() {
  PaidCode paid({String? bank, bool trueMoney = false}) =>
      PaidCode(reference: '1', bank: bank, trueMoney: trueMoney);

  test('the QR tells the bank', () {
    expect(SlipSource.of(code: paid(bank: '034'))?.key, '034');
    expect(SlipSource.of(code: paid(bank: '006')), SlipSource.krungthai);
    // It pays shops through Krungsri.
    expect(
      SlipSource.of(code: paid(bank: '025', trueMoney: true)),
      SlipSource.trueMoney,
    );
    expect(SlipSource.of(code: paid(trueMoney: true)), SlipSource.trueMoney);
    // Whatever else is on it.
    expect(
      SlipSource.of(
        code: paid(bank: '034'),
        words: 'truemoney',
      )?.key,
      '034',
    );
  });

  test('without a QR the name or the words do', () {
    for (final (name, words, source) in [
      ('PaoTang_2026_12_20 10_11_12.png', '', SlipSource.paoTang),
      ('TMN_20261220.jpg', '', SlipSource.trueMoney),
      (null, 'true money\nร้านค้า\n฿ 10.00', SlipSource.trueMoney),
      (null, 'Bill\nPaid\nPayment Method\nTrueMoney 0 0', SlipSource.trueMoney),
      (null, 'Bill\nPaid\nPayment Method\nVisa\nTrueMoney', null),
      (null, 'a\nb\nG-Wallet\nค่าสินค้า/บริการ 100', SlipSource.paoTang),
      (null, ', Krungthai\nกรุงไทย', SlipSource.krungthai),
      // Where the money went says nothing.
      (null, 'โอนเงินสำเร็จ\nจาก A\nไปยัง\nTrueMoney', null),
      (null, 'เติมเงินสำเร็จ\nจาก A\nG-Wallet', null),
      ('slip.png', '', null),
    ]) {
      expect(
        SlipSource.of(name: name, words: words),
        source,
        reason: '$name $words',
      );
    }
    expect(SlipSource.of(code: const AskingCode(), words: 'truemoney'), isNull);
  });
}
