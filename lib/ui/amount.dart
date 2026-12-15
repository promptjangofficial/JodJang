import 'package:flutter/material.dart';

import '../l10n/gen/strings.dart';
import '../money/entry_kind.dart';
import '../money/money.dart';
import '../theme/tokens.dart';

/// Says whether amounts are to be shown, for everything below it.
class AmountsHidden extends InheritedWidget {
  const AmountsHidden({super.key, required this.hidden, required super.child});

  final bool hidden;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AmountsHidden>()?.hidden ??
      false;

  @override
  bool updateShouldNotify(AmountsHidden old) => hidden != old.hidden;
}

/// Always as long, so that it says nothing about the amount.
const _dots = '•••';

/// An amount as plain text, for use inside a sentence.
String baht(BuildContext context, Money money) => AmountsHidden.of(context)
    ? '฿$_dots'
    : '${money.isNegative ? '−' : ''}฿${money.abs.digits}';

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
    final hidden = AmountsHidden.of(context);
    final base = style ?? context.type.titleMedium!;
    final color = kind == null ? base.color ?? c.text : c.kind(kind!);
    final sign =
        this.sign ??
        switch (kind) {
          EntryKind.income || EntryKind.correctionUp || EntryKind.debtIn => '+',
          EntryKind.expense ||
          EntryKind.correctionDown ||
          EntryKind.debtOut => '−',
          EntryKind.transfer => '',
          null => money.isNegative && !hidden ? '−' : '',
        };
    return Text.rich(
      TextSpan(
        children: [
          if (sign.isNotEmpty) TextSpan(text: sign),
          TextSpan(
            text: '฿',
            style: TextStyle(color: color.withValues(alpha: 0.6)),
          ),
          TextSpan(text: hidden ? _dots : money.abs.digits),
        ],
      ),
      semanticsLabel: hidden ? Strings.of(context).amountHidden : null,
      style: base.copyWith(color: color),
      maxLines: 1,
      softWrap: false,
    );
  }
}
