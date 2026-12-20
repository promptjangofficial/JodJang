import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'day.dart';

/// What the QR on a picture says. It never has the amount, and a right
/// checksum only means it was read well: nobody was asked whether the money
/// was really sent. See docs/slip-formats.md.
@immutable
sealed class SlipCode {
  const SlipCode();

  /// The most telling one of all the [texts] found on a picture. Null when
  /// there are none, as on the slips of some apps.
  static SlipCode? best(Iterable<String> texts) {
    SlipCode? best;
    for (final text in texts) {
      final code = SlipCode.parse(text);
      if (best == null || code._weight > best._weight) best = code;
    }
    return best;
  }

  factory SlipCode.parse(String text) {
    final parts = _parts(text);
    if (parts == null) return const OtherCode();
    final head = parts['00'];
    // To receive money it only says which version it is, and ends with `63`.
    if (head == '01') {
      return parts.containsKey('63') ? const AskingCode() : const OtherCode();
    }
    final inner = head == null ? null : _parts(head);
    if (inner == null) return const OtherCode();
    final paid = switch (inner) {
      {'00': '000001', '01': final bank, '02': final reference}
          when _digits.hasMatch(bank) &&
              bank.length == 3 &&
              // Other countries number their banks in their own way.
              (parts['51'] ?? 'TH') == 'TH' =>
        PaidCode(
          bank: bank,
          reference: reference,
          trueMoney: bank == '025' && reference.startsWith('APF'),
        ),
      {'00': '01', '01': '01', '02': 'P2P', '03': final reference} => PaidCode(
        reference: reference,
        trueMoney: true,
        day: _day(inner['04']),
      ),
      _ => null,
    };
    if (paid == null || paid.reference.trim().isEmpty) return const OtherCode();
    return _sealed(text, parts) ? paid : const BrokenCode();
  }

  int get _weight;
}

/// A slip: money was sent.
class PaidCode extends SlipCode {
  const PaidCode({
    required this.reference,
    required this.trueMoney,
    this.bank,
    this.day,
  });

  /// Three digits. It is the bank that sent the money, and not always where
  /// the user has it: TrueMoney pays shops through Krungsri.
  final String? bank;
  final String reference;
  final bool trueMoney;

  /// When, if it says so.
  final Day? day;

  @override
  int get _weight => 3;
}

/// Made like a slip, but its checksum is wrong. A QR that was only printed or
/// photographed badly is not read at all, so someone made it like that.
class BrokenCode extends SlipCode {
  const BrokenCode();

  @override
  int get _weight => 2;
}

/// Asks for money instead.
class AskingCode extends SlipCode {
  const AskingCode();

  @override
  int get _weight => 1;
}

/// Anything else, such as a link.
class OtherCode extends SlipCode {
  const OtherCode();

  @override
  int get _weight => 0;
}

final _digits = RegExp(r'^[0-9]+$');

/// Two digits for which part, two for how long it is, then the part itself.
/// Null when [text] is not made like that.
Map<String, String>? _parts(String text) {
  final parts = <String, String>{};
  var at = 0;
  while (at < text.length) {
    if (at + 4 > text.length) return null;
    final head = text.substring(at, at + 4);
    if (!_digits.hasMatch(head)) return null;
    final end = at + 4 + int.parse(head.substring(2));
    if (end > text.length) return null;
    final part = head.substring(0, 2);
    if (parts.containsKey(part)) return null;
    parts[part] = text.substring(at + 4, end);
    at = end;
  }
  return parts.isEmpty ? null : parts;
}

/// Whether the checksum, which has to come last, is right.
bool _sealed(String text, Map<String, String> parts) {
  final seal = parts['91'];
  if (seal == null || seal.length != 4 || parts.keys.last != '91') return false;
  final sum = _crc(utf8.encode(text.substring(0, text.length - 4)));
  return sum.toRadixString(16).padLeft(4, '0') == seal.toLowerCase();
}

/// CRC-16 with 0x1021, starting at 0xFFFF.
int _crc(List<int> bytes) {
  var sum = 0xFFFF;
  for (final byte in bytes) {
    sum ^= byte << 8;
    for (var bit = 0; bit < 8; bit++) {
      sum = (sum & 0x8000 != 0 ? (sum << 1) ^ 0x1021 : sum << 1) & 0xFFFF;
    }
  }
  return sum;
}

/// Like 20122026. Null when there is no such day.
Day? _day(String? text) {
  if (text == null || text.length != 8 || !_digits.hasMatch(text)) return null;
  final day = int.parse(text.substring(0, 2));
  final month = int.parse(text.substring(2, 4));
  final date = DateTime.utc(int.parse(text.substring(4)), month, day);
  if (date.day != day || date.month != month) return null;
  return Day.of(date);
}
