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
  });

  final Widget mark;
  final String title;
  final String? detail;
  final Amount amount;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          SizedBox(width: 22, child: mark),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.type.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (detail case final detail?)
                  Text(
                    detail,
                    style: context.type.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          const SizedBox(width: Space.m),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth * 0.45),
            child: FittedBox(fit: BoxFit.scaleDown, child: amount),
          ),
        ],
      ),
    ),
  );
}
