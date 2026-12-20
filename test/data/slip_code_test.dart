import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/day.dart';
import 'package:jodjang/data/slip_code.dart';

/// All made up, with checksums worked out by another program.
const krungthai = '0041000600000101030060220C20261220123456789015102TH91043029';
const trueShop =
    '0046000600000101030250225APF1234567890123ABCDEF1235102TH91044E42';
const truePerson =
    '00490002010102010203P2P03141234567890123404082012202691042B20';
const promptPay =
    '00020101021129370016A0000006770101110113006680000000053037645802TH63046547';

void main() {
  test('a bank slip has the bank and the reference', () {
    final code = SlipCode.parse(krungthai) as PaidCode;
    expect(code.bank, '006');
    expect(code.reference, 'C2026122012345678901');
    expect(code.trueMoney, isFalse);
    expect(code.day, isNull);
  });

  test('the letters of the checksum can be small', () {
    const code = '0041000600000101030040220012345678901ABC123455102TH9104';
    expect(SlipCode.parse('${code}5BAD'), isA<PaidCode>());
    expect(SlipCode.parse('${code}5bad'), isA<PaidCode>());
  });

  test('TrueMoney is known although a shop gets it through Krungsri', () {
    final shop = SlipCode.parse(trueShop) as PaidCode;
    expect(shop.trueMoney, isTrue);
    expect(shop.reference, 'APF1234567890123ABCDEF123');

    final person = SlipCode.parse(truePerson) as PaidCode;
    expect(person.trueMoney, isTrue);
    expect(person.bank, isNull);
    expect(person.reference, '12345678901234');
    expect(person.day, const Day(20261220));
  });

  test('a changed one is no slip', () {
    expect(
      SlipCode.parse(krungthai.replaceFirst('2026', '2025')),
      isA<BrokenCode>(),
    );
    // Without a checksum, or with something after it.
    expect(
      SlipCode.parse(krungthai.substring(0, krungthai.length - 8)),
      isA<BrokenCode>(),
    );
    expect(SlipCode.parse('${krungthai}9901X'), isA<BrokenCode>());
  });

  test('a QR to receive money is told apart', () {
    expect(SlipCode.parse(promptPay), isA<AskingCode>());
  });

  test('anything else does no harm', () {
    for (final text in [
      '',
      ' ',
      '0',
      '00',
      '0099',
      '000201',
      '0000',
      '9104ABCD',
      'https://example.com',
      'สวัสดี',
      '00๐๔ABCD',
      '00-1ABCD',
      '00020100020163040000',
      // Another country.
      '0023000600000101030040202X15102LA91040000',
      // No reference.
      '0021000600000101030060200',
    ]) {
      expect(SlipCode.parse(text), isA<OtherCode>(), reason: text);
    }
  });

  test('the slip counts when there are several', () {
    const link = 'https://example.com';
    expect(SlipCode.best([]), isNull);
    expect(SlipCode.best([link]), isA<OtherCode>());
    expect(SlipCode.best([link, promptPay]), isA<AskingCode>());
    expect(SlipCode.best([promptPay, krungthai, link]), isA<PaidCode>());
  });
}
