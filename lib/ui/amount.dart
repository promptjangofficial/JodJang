import 'package:flutter/material.dart';

import '../money/entry_kind.dart';
import '../money/money.dart';
import '../theme/tokens.dart';

/// An amount in baht. The sign sits before the currency, and the currency is
/// quieter than the digits.
class Amount extends StatelessWidget {
  const Amount(this.money, {super.key, this.style, this.kind, this.sign});

  final Money money;
  final TextStyle? style;

  /// Colours the amount and adds the sign that fits. Leave out for balances.
  final EntryKind? kind;

  /// Replaces the sign that [kind] gives.
  final String? sign;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final base = style ?? context.type.titleMedium!;
    final color = kind == null ? base.color ?? c.text : c.kind(kind!);
    final sign =
        this.sign ??
        switch (kind) {
          EntryKind.income || EntryKind.correctionUp => '+',
          EntryKind.expense || EntryKind.correctionDown => '−',
          EntryKind.transfer => '',
          null => money.isNegative ? '−' : '',
        };
    return Text.rich(
      TextSpan(
        children: [
          if (sign.isNotEmpty) TextSpan(text: sign),
          TextSpan(
            text: '฿',
            style: TextStyle(color: color.withValues(alpha: 0.6)),
          ),
          TextSpan(text: money.abs.digits),
        ],
      ),
      style: base.copyWith(color: color),
      maxLines: 1,
      softWrap: false,
    );
  }
}
