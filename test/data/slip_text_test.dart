import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/data/day.dart';
import 'package:jodjang/data/slip_text.dart';
import 'package:jodjang/money/money.dart';

/// Made up, in the way the text of real slips is read, with its mistakes. The
/// sign of "am" is often read as two.
const _baac = '''
-=    ๑   ๐
โอนเงินสําเร็จ
04 ส.ค. 2569 07:31:21
รหัสทํารายการ MTI123456789062161234567
จาก                               นาย ตัวอย่าง
XXXXXXXX0136
จํานวนเงิน                          4,462.00 บาท
ค่าธรรมเนียม                             0.00 บาท
''';

const _next = '''
จ่ายบิลสําเร็จ        ร้านสมมุติ|
C20261220123456789012    of
XXX-X-XX123-4
จํานวนเงิน                               16.00 บาท
ค่าธรรมเนียม                               0.00 บาท
วันที่ทํารายการ               20 O.A. 2569 - 16:08
''';

const _true = '''
true 12345678
(Fo    Bill Payment Summary: SUCCESS
428.00 THB
TrueOnline 123456789
100.00 THB
Payment Completed on
19 December 2026 02:32
Total Amount Paid
528.00 THB
''';

String _paoTang(String price, String share, String paid) =>
    '''
รหัสอ้างอิง e1234afa4dd5678c5c7d6
29 W.Y. 2569 18:02 U.
G-Wallet ID: **** ******* 1234
ค่าสินค้า/บริการ                                 $price
สิทธิแทยช่วยไทยพลัส                         $share
จํานวนเงินที่ชําระ                          $paid
''';

void main() {
  test('BAAC', () {
    final slip = SlipText.parse(_baac);
    expect(slip.amount, const Money.baht(4462));
    expect(slip.fee, isNull);
    expect(slip.at, DateTime(2026, 8, 4, 7, 31));
    expect(slip.complete, isTrue);
  });

  test('a fee is kept apart from the amount', () {
    final slip = SlipText.parse(
      _baac.replaceFirst('   0.00 บาท', '   5.00 บาท'),
    );
    expect(slip.amount, const Money.baht(4462));
    expect(slip.fee, const Money.baht(5));
  });

  test('an unreadable month comes from the reference, or the picture', () {
    expect(SlipText.parse(_next).amount, const Money.baht(16));
    expect(SlipText.parse(_next).at, isNull);
    expect(
      SlipText.parse(_next, reference: 'C20261220123456789012').at,
      DateTime(2026, 12, 20, 16, 8),
    );
    // Another day: it only looks like a date.
    expect(
      SlipText.parse(_next, reference: 'C20261119123456789012').at,
      isNull,
    );
    expect(
      SlipText.parse(_next, saved: DateTime(2026, 12, 20, 16, 8, 30)).at,
      DateTime(2026, 12, 20, 16, 8),
    );
    // Saved two weeks later, in the next year.
    expect(
      SlipText.parse(_next, saved: DateTime(2027, 1, 3)).at,
      DateTime(2026, 12, 20, 16, 8),
    );
    // Day 216 of a year that ends in 6.
    expect(
      SlipText.parse(
        _baac.replaceFirst('ส.ค.', 'd.a.'),
        reference: 'MTI123456789062161234567',
      ).at,
      DateTime(2026, 8, 4, 7, 31),
    );
    expect(
      SlipText.parse(_next, day: const Day(20261220)).at,
      DateTime(2026, 12, 20, 16, 8),
    );
  });

  test('K PLUS: what the drawing hides is not the fee', () {
    const text = '''
19 ส.ค. 69 14:27 น.                      +
จํานวน:     ว    :
ง OS ททร
ค่าธรรมเนียม: -    รกร
0.00 บาท สแกนตรวจสอบสลิป
''';
    final first = SlipText.parse(text);
    expect(first.amount, isNull);
    expect(first.at, DateTime(2026, 8, 19, 14, 27));
    // Looked at again, each on a line of its own.
    final second = SlipText.parse(
      'จำนวน:\n\n100.00 บาท\n\nค่าธรรมเนียม:\n10.00 บาท',
    );
    expect(second.amount, const Money.baht(100));
    expect(second.fee, const Money.baht(10));
    expect(first.or(second).amount, const Money.baht(100));
    expect(first.or(second).fee, const Money.baht(10));
    expect(first.or(second).complete, isTrue);
  });

  test('TrueMoney: not what is left in the wallet', () {
    const text = '''
วันที่-เวลา                                 26/02/2569 10:06:46
เลขที่อ้างอิง                      12345678901234
ยอดเงินรวม                                 6.00 บาท
เงินคงเหลือ                                              83.55 บาท
''';
    final slip = SlipText.parse(text);
    expect(slip.amount, const Money.baht(6));
    expect(slip.at, DateTime(2026, 2, 26, 10, 6));
    expect(SlipText.parse('เงินคงเหลือ\n83.55 บาท').amount, isNull);
  });

  test('True App: the total, not the first bill', () {
    final slip = SlipText.parse(_true);
    expect(slip.amount, const Money.baht(528));
    expect(slip.at, DateTime(2026, 12, 19, 2, 32));
  });

  test('PaoTang: only what was paid, and only if it adds up', () {
    Money? paid(String a, String b, String c) =>
        SlipText.parse(_paoTang(a, b, c)).amount;
    expect(paid('90 บาท', '-54 บาท', '36 บาท'), const Money.baht(36));
    // The word for baht is misread often.
    expect(paid('34 บาท', '-20.40 บาท', '13.60 unin'), const Money(1360));
    expect(paid('1,200 บาท', '-200 บาท', '1,000 บยาท'), const Money.baht(1000));
    expect(
      SlipText.parse(
        _paoTang('90 บาท', '-54 บาท', '36 บาท').replaceAll('เงิน', 'เจิน'),
      ).amount,
      const Money.baht(36),
    );
    // A share of 21 read as 271, or not at all.
    expect(paid('35 บาท', '271 บาท', '14 บาท'), isNull);
    expect(paid('35 บาท', 'บาท', '14 บาท'), isNull);
    expect(paid('35 บาท', '-21 บาท', 'un'), isNull);
  });

  test('what was paid counts alone only with baht and satang', () {
    Money? amount(String text) => SlipText.parse(text).amount;
    expect(amount('จำนวนเงินที่ชำระ 36.00 บาท'), const Money.baht(36));
    expect(amount('จำนวนเงินที่ชำระ 36'), isNull);
    expect(amount('วันที่ชำระ 20 ธ.ค. 2569'), isNull);
  });

  test('no amount when it is not clear what is what', () {
    for (final text in [
      'จำนวนเงิน\nค่าธรรมเนียม\n100.00 บาท\n15.00 บาท',
      'จำนวนเงิน\nค่าธรรมเนียม\nยอดเงินคงเหลือ\n100.00 บาท\n0.00 บาท\n5,000.00 บาท',
      'จำนวนเงิน 100.00 บาท ค่าธรรมเนียม 15.00 บาท',
      '5,000.00 บาท\nยอดเงินคงเหลือ',
      '15.00 บาท\nค่าธรรมเนียม',
      'ยอดเงินคงเหลือ\nBalance\n5,000.00 บาท',
      'Available Balance 5,000.00 THB',
      // The comma was read as a space.
      'จำนวนเงิน 18 500.00 บาท',
      'SCB 15.00',
      '16:08 15.00',
      'เงินที่ชำระ\n21 ธ.ค. 2569 14:30',
    ]) {
      expect(SlipText.parse(text).amount, isNull, reason: text);
    }
  });

  test('names are not labels', () {
    final coffee = SlipText.parse(
      'จำนวนเงิน 100.00 บาท\nบันทึกช่วยจำ: Iced Coffee\n5,000.00 บาท',
    );
    expect(coffee.amount, const Money.baht(100));
    expect(coffee.fee, isNull);
    for (final name in ['สุทธิพงษ์ 0812345678', 'สิทธิชัย 0812345678']) {
      expect(
        SlipText.parse('ผู้รับ: นาย $name\nจำนวนเงิน 500.00 บาท').amount,
        const Money.baht(500),
        reason: name,
      );
    }
    expect(SlipText.parse('ยอดสุทธิ 70.00 บาท').amount, const Money.baht(70));
  });

  test('a fee only goes with its own amount', () {
    const first = SlipText(amount: Money.baht(100));
    const other = SlipText(amount: Money.baht(50), fee: Money.baht(15));
    const same = SlipText(amount: Money.baht(100), fee: Money.baht(5));
    expect(first.or(other).fee, isNull);
    expect(first.or(same).fee, const Money.baht(5));
  });

  test('other ways to write a day', () {
    DateTime? at(String text) =>
        SlipText.parse(text, saved: DateTime(2026, 12, 20)).at;
    expect(at('19 Dec 26 14:27'), DateTime(2026, 12, 19, 14, 27));
    expect(at('19 Dec 2026 02:32 PM'), DateTime(2026, 12, 19, 14, 32));
    expect(at('19 Dec 2026 12:15 am'), DateTime(2026, 12, 19, 0, 15));
    expect(at('15 พฤศจิกายน 2569 10:00'), DateTime(2026, 11, 15, 10));
    expect(at('3 กุมภาพันธ์ 2569 10:00'), DateTime(2026, 2, 3, 10));
    expect(at('12 market 26 14:30'), isNull);
    expect(at('10 รายการ 69 14:30'), isNull);
    // Unreadable, and not from the last weeks.
    expect(at('10 n.A. 2567 14:30'), isNull);
  });

  test('anything else gives nothing', () {
    for (final text in [
      '',
      '\n\n',
      'สวัสดี',
      '32 ม.ค. 2569 10:00',
      '31 ก.พ. 2569 10:00',
      '10 ม.ค. 2569 25:00',
      '99/99/2569 10:00',
      'จำนวนเงิน',
      'จำนวนเงิน 0.00 บาท',
      'จำนวนเงิน 1,23.00 บาท',
      'เบอร์ 0812345678',
    ]) {
      final slip = SlipText.parse(text, saved: DateTime(2026, 12, 20));
      expect(slip.amount, isNull, reason: text);
      expect(slip.at, isNull, reason: text);
    }
  });

  test('the name of a picture has the time', () {
    expect(
      SlipText.timeIn('PaoTang_2026_11_29 18_02_05.png'),
      DateTime(2026, 11, 29, 18, 2, 5),
    );
    expect(
      SlipText.timeIn('invoice_2026-02-26_10.07.01.png'),
      DateTime(2026, 2, 26, 10, 7, 1),
    );
    expect(
      SlipText.timeIn('012345678901234_20260819_142343.jpeg'),
      DateTime(2026, 8, 19, 14, 23, 43),
    );
    final at = DateTime(2026, 12, 20, 16, 8, 30);
    expect(
      SlipText.timeIn('transfer-slip-${at.millisecondsSinceEpoch}.png'),
      at,
    );
    for (final name in [
      null,
      '',
      'slip.png',
      '99999999_999999.png',
      'slip_1100501234567.jpg',
    ]) {
      expect(SlipText.timeIn(name), isNull);
    }
  });
}
