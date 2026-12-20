import 'package:flutter/foundation.dart';

import '../../money/money.dart';

/// What has been typed on the keypad: a number, or numbers joined with + and
/// −, such as 65+20. Worked out in whole satang.
@immutable
class AmountInput {
  const AmountInput([this.text = '']);

  factory AmountInput.of(Money money) =>
      AmountInput(money.digits.replaceAll(',', ''));

  static const plus = '+';
  static const minus = '−';

  /// This and [fee] as a sum, so that both can be seen.
  AmountInput plusFee(Money? fee) =>
      fee == null ? this : AmountInput('$text$plus${AmountInput.of(fee).text}');

  final String text;

  static const _longest = 32;
  static const _mostWholeDigits = 9;

  String get _last => text.split(RegExp('[+$minus]')).last;
  bool get _endsWithSign => text.endsWith(plus) || text.endsWith(minus);
  bool get isSum => text.contains(plus) || text.contains(minus);

  /// [key] is a digit, `00`, `.`, [plus] or [minus]. Keys that make no sense
  /// at this point change nothing.
  AmountInput press(String key) {
    if (text.length + key.length > _longest) return this;
    final last = _last;
    switch (key) {
      case plus || minus:
        if (text.isEmpty) return this;
        if (_endsWithSign) {
          return AmountInput(text.substring(0, text.length - 1) + key);
        }
        return AmountInput(
          (text.endsWith('.') ? text.substring(0, text.length - 1) : text) +
              key,
        );
      case '.':
        if (last.contains('.')) return this;
        return AmountInput('$text${last.isEmpty ? '0' : ''}.');
      case '00':
        return press('0').press('0');
      default:
        final dot = last.indexOf('.');
        if (dot >= 0) {
          return last.length - dot > 2 ? this : AmountInput(text + key);
        }
        if (last == '0') {
          return AmountInput(text.substring(0, text.length - 1) + key);
        }
        if (last.length >= _mostWholeDigits) return this;
        return AmountInput(text + key);
    }
  }

  AmountInput get back =>
      text.isEmpty ? this : AmountInput(text.substring(0, text.length - 1));

  Money get value {
    var total = 0;
    var sign = 1;
    var number = '';
    void take() {
      total += sign * _satang(number);
      number = '';
    }

    for (final c in text.split('')) {
      if (c == plus || c == minus) {
        take();
        sign = c == plus ? 1 : -1;
      } else {
        number += c;
      }
    }
    take();
    return Money(total);
  }

  static int _satang(String number) {
    if (number.isEmpty) return 0;
    final parts = number.split('.');
    final part = parts.length > 1 ? parts[1].padRight(2, '0') : '00';
    return int.parse(parts[0]) * 100 + int.parse(part);
  }

  /// The text with thousands grouped, as it should be shown.
  String get shown => text.splitMapJoin(
    RegExp(r'[0-9.]+'),
    onMatch: (m) {
      final [whole, ...rest] = m[0]!.split('.');
      final grouped = Money.baht(int.parse(whole)).digits;
      return rest.isEmpty ? grouped : '$grouped.${rest.first}';
    },
  );
}
