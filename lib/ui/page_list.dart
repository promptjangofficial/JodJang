import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Room around the content of a page, and above whatever floats at the end.
EdgeInsets pageInsets(BuildContext context) => EdgeInsets.fromLTRB(
  Space.m,
  Space.s,
  Space.m,
  MediaQuery.paddingOf(context).bottom + Space.m,
);

/// Cards under each other, in two columns where they fit. [wide] cards always
/// take the full width and come first.
class CardPage extends StatelessWidget {
  const CardPage({
    super.key,
    required this.cards,
    this.wide = const [],
    this.end,
  });

  final List<Widget> wide;
  final List<Widget> cards;

  /// Below all of them.
  final Widget? end;

  static const double gap = 14;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      Widget column(Iterable<Widget> children) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final child in children)
            Padding(
              // A card with a key is kept when it changes places.
              key: child.key,
              padding: const EdgeInsets.only(bottom: gap),
              child: child,
            ),
        ],
      );
      final two = box.maxWidth >= 560 && cards.length > 1;
      return SingleChildScrollView(
        padding: pageInsets(context),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            column(wide),
            if (two)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: column([
                      for (final (i, card) in cards.indexed)
                        if (i.isEven) card,
                    ]),
                  ),
                  const SizedBox(width: gap),
                  Expanded(
                    child: column([
                      for (final (i, card) in cards.indexed)
                        if (i.isOdd) card,
                    ]),
                  ),
                ],
              )
            else
              column(cards),
            ?end,
          ],
        ),
      );
    },
  );
}
