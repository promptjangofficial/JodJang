import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/entry_filter.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';

/// How many entries fit, and what they add up to.
class FoundLine extends ConsumerStatefulWidget {
  const FoundLine(this.filter, {super.key});

  final EntryFilter filter;

  @override
  ConsumerState<FoundLine> createState() => _FoundLineState();
}

class _FoundLineState extends ConsumerState<FoundLine> {
  /// Stays until the next one is known.
  Sum? _sum;

  @override
  Widget build(BuildContext context) {
    _sum = ref.watch(sumProvider(widget.filter)).value ?? _sum;
    final sum = _sum;
    final style = context.type.titleMedium;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.l, 12, Space.l, 0),
      child: Row(
        children: [
          Text(
            sum == null ? '' : Strings.of(context).entryCount(sum.count),
            style: context.type.bodyMedium!.copyWith(
              color: context.colors.textSoft,
            ),
          ),
          const SizedBox(width: Space.m),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Row(
                children: [
                  if (sum != null && !sum.income.isZero)
                    Amount(sum.income, kind: EntryKind.income, style: style),
                  if (sum != null && !sum.income.isZero && !sum.expense.isZero)
                    const SizedBox(width: Space.m),
                  if (sum != null && !sum.expense.isZero)
                    Amount(sum.expense, kind: EntryKind.expense, style: style),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
