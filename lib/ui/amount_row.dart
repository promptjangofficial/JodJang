import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'amount.dart';

/// One line of a list: a mark, a name, and an amount at the end. The amount
/// shrinks rather than being cut off, because a shortened amount is wrong.
class AmountRow extends StatelessWidget {
  const AmountRow({
    super.key,
    required this.mark,
    required this.title,
    required this.amount,
    this.detail,
    this.badge,
    this.detailLines = 1,
    this.beforeButton = false,
  });

  final Widget mark;
  final String title;
  final String? detail;

  /// A small sign before the detail.
  final Widget? badge;
  final Amount amount;

  /// More than one where the end of the detail matters.
  final int detailLines;

  /// A button follows. Where that leaves little room, the amount goes down to
  /// the detail, and the name gets the whole width.
  final bool beforeButton;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final low = beforeButton && box.maxWidth < 300;
      final amount = ConstrainedBox(
        constraints: BoxConstraints(maxWidth: box.maxWidth * 0.45),
        child: FittedBox(fit: BoxFit.scaleDown, child: this.amount),
      );
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            mark,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.type.titleMedium,
                    maxLines: low ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (detail != null || low)
                    Row(
                      children: [
                        ?badge,
                        Flexible(
                          fit: low ? FlexFit.tight : FlexFit.loose,
                          child: Text(
                            detail ?? '',
                            style: context.type.bodySmall,
                            maxLines: low ? 2 : detailLines,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (low) ...[const SizedBox(width: Space.s), amount],
                      ],
                    ),
                ],
              ),
            ),
            if (!low) ...[const SizedBox(width: Space.m), amount],
          ],
        ),
      );
    },
  );
}
