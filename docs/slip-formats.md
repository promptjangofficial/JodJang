# What payment slips contain

Looked at on 20 December 2026: 132 real slips from 2025 and 2026, read on a PC with the same QR and text libraries the app will use. No slip, name or number from them is in this repo, and none may be added: tests use made-up ones.

**Seen** means it was in those slips. **Reported** means only a search or other people's code said so.

## The apps

| App | Picture | Name of the file | Checking QR | Reference |
|---|---|---|---|---|
| BAAC Mobile | PNG, 728 wide, a picture behind the text | `transaction-slip-`, `transfer-slip-` or `payment-slip-` and the time in milliseconds | on all 39 | 25 characters, see below |
| Krungthai NEXT | JPEG, 990 wide, text smaller on newer ones | the time in milliseconds | on 39 of 40 | 17 characters, or `C` and 20 digits |
| K PLUS | JPEG, 830 wide, a dark drawing behind the text | the reference | on the only one | 20 characters |
| TrueMoney | PNG, 1080 wide; an older kind is JPEG | `invoice_` and the date and time | on 38 of 43 | see below |
| True App, for bills | JPEG, 1560 wide, in English | the time in milliseconds | never | 20 digits |

K PLUS was tried with one slip only. PaoTang was looked at later and works differently, see [below](#paotang).

## The QR

It is made of parts: two digits for which part, two for its length, then the value. `00` holds more parts, `51` is the country and `91` the checksum, CRC-16 with 0x1021 and 0xFFFF at the start, over everything up to and including `9104`. All 117 were right. The letters in it can be small or large.

- **Bank slip:** `00` has `00` = `000001`, `01` = the bank that sent it, `02` = the reference. BAAC is 034, Krungthai 006, Kasikorn 004.
- **TrueMoney to a person:** `00` has `00` = `01`, `01` = `01`, `02` = `P2P`, `03` = the reference, `04` = the date as ddmmyyyy, not Buddhist. There is no `51`.
- **TrueMoney to a shop:** like a bank slip, with bank **025, Krungsri**. So the bank in the QR does not say which wallet paid. All 18 references began with `APF`, which the app takes for TrueMoney; there was no slip of Krungsri's own app to compare.
- **No slip:** a QR to receive money starts with `00` = `01` on its own and ends with `63`. Two such pictures lay among the slips.

The QR **never has the amount**. That comes from the text.

A right checksum means the QR was read well, not that the money was sent: only the bank can say that, and the app asks nobody.

The copy the app keeps (WebP, quality 80, at most 1280 wide) reads the same as the original, on all 174 pictures. So a slip is read again whenever it is shown.

## The text

Read with Tesseract and its small Thai and English models (`tessdata_fast`, LSTM), page mode 4.

- **Amount:** right on all 132, compared with the pictures by eye. It stands after จำนวนเงิน or จำนวน, before บาท or THB, or after ฿. On K PLUS the drawing hid it until the contrast was raised; what was found first was the fee, 0.00. So: never take the fee (ค่าธรรมเนียม) or what is left in the wallet (คงเหลือ), never take 0, and try again with more contrast.
- **Day, year and time:** read on every slip, and they fit the time the file was saved. Years are Buddhist (2569 or 69), on True App not.
- **Month:** often wrong, as the small Thai letters look like Latin ones. ก.ย. was read as `n.A.` or `ก.ุย.`. Never guess it from what it looks like. In this order:
  1. from the reference: BAAC has the last digit of the year and the day of the year after `MTI` or `MPI` and 10 digits; Krungthai has `Cyyyymmdd`. Only if the day is the same as the one read, as some other references start with `C` too.
  2. as it was read, if it is exactly a month
  3. the last month in which that day and time had come when the file was saved
  4. the user says it
- With these, all 132 got a date that fits when the file was saved. They were not compared by eye one by one, as the amounts were. The first never disagreed with a month that was read.
- **Names** are not read well enough to rely on.

| | From the reference | As read | From when it was saved |
|---|---|---|---|
| BAAC | 38 | 1 | 0 |
| Krungthai NEXT | 16 | 17 | 7 |
| K PLUS | 0 | 1 | 0 |
| TrueMoney | 0 | 24 | 19 |
| True App | 0 | 9 | 0 |

### In the app

The parser in `lib/data/slip_text.dart` was tried on the copies the app keeps of all these pictures, on a PC with Tesseract 5.5.5; the app has 5.5.1. All amounts and dates came out as above, PaoTang included. It reads up to three times, in the order of `ReadingWay`, until amount and date are there. The first was enough for all but three slips: K PLUS, one of TrueMoney, and one of PaoTang without a readable date, which has it in the name of the file.

When a number could belong to more than one label, none is taken. A fee, seen on one slip, is added to the amount as a sum that can be seen.

## PaoTang

Looked at the same day with 40 more real pictures, of payments where the government pays a share (คนละครึ่งพลัส, ไทยช่วยไทยพลัส 60/40). They are not counted in the numbers above.

- **Picture:** PNG, 1080 × 2400, named `PaoTang_yyyy_MM_dd HH_mm_ss.png`, so the name has the day and time too.
- **No QR at all.** The reference is 32 characters, 0 to 9 and a to f, and was read whole on only 11 of 40. It cannot be relied on to find duplicates.
- **Date:** like `18 พ.ย. 2568 18:04 น.`, right on 39 of 40 and not found on one.
- **Three amounts**, often without decimals: the price (ค่าสินค้า/บริการ), the share of the government (สิทธิ…, with a minus) and what was paid (จำนวนเงินที่ชำระ). **Only what was paid is an expense.**
- Price − share = paid, so the three check each other. They fitted on 30 of 40 as long as บาท had to be readable behind the number, which is often read as `un` or `บยาท`. Going by the label alone they fit on all 40. An amount that does not fit is left to the user.

## Which wallet it was paid from

`lib/data/slip_source.dart` tells only the bank or app, and the user's wallet for it is remembered from the last such slip. In this order:

1. a name that starts with `PaoTang_`
2. the QR: TrueMoney as above, else the number of the bank
3. a name that starts with `TMN_`, which is TrueMoney
4. the words. TrueMoney and Krungthai have their name in the first two lines. Further down it can be who got the money. True App says `Payment Method`, which was TrueMoney on all 9. PaoTang has `G-Wallet` together with a share or a price.

It was right on all 172 slips, and the two QRs to receive money give nothing. A bank slip without a QR gives nothing either, other than one of Krungthai. Two accounts at the same bank cannot be told apart.

## One payment, two slips

A bill paid in True App with TrueMoney can have a slip in both. The True App number is `20` and 18 digits; the TrueMoney order number (หมายเลขการสั่งซื้อ) is `T0` and the same 18. Seen on the one payment that had both. `T0` was read as `10` there.

The 18 digits begin with the time as yymmddhhmmss, so the number can be told from others. It was found on all 9 bills and on that one slip of TrueMoney, and nowhere else.

## Written down twice

- **For sure:** the same picture (SHA-256 of the file as it came), the same reference in the QR, or the same bill number. All 117 references in the QRs were different.
- **Maybe:** the same amount within 10 minutes. Among the 172 slips that was so for two pairs: the bill above, in the same minute, and two payments through TrueMoney 4 minutes apart. Those have different references in their QRs, which means two payments, so they give no warning.

The reference is saved with the picture of the slip. Entries from before that are only known by their picture, amount and time.

## Libraries

| | License | Adds | Checked |
|---|---|---|---|
| [zxing-cpp](https://github.com/zxing-cpp/zxing-cpp) 3.1.1, Maven Central | Apache 2.0 | 1.7 MB for arm64 | no permissions, 16 KB pages. Brings in `camera-core`, which is left out. From 3.2.0 on it is half as large but wants compileSdk 37 |
| [Tesseract4Android](https://github.com/adaptech-cz/Tesseract4Android) 4.9.0, JitPack | Apache 2.0 | 7.5 MB for arm64 | no permissions, 16 KB pages |
| [tessdata_fast](https://github.com/tesseract-ocr/tessdata_fast), Thai and English | Apache 2.0 | 5.2 MB | |

Turned down: ML Kit does not read Thai, its license is not open and it adds the internet permission (reported). PaddleOCR with ONNX Runtime may read Thai better (reported), but is larger, and there was nothing left for it to get right.
