import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'card.dart';
import 'page_list.dart';

/// Rows that can be dragged into another order, by their handle or by holding
/// them.
class ArrangeList extends StatelessWidget {
  const ArrangeList({
    super.key,
    required this.count,
    required this.keyOf,
    required this.nameOf,
    required this.rowOf,
    required this.onMove,
    this.header,
  });

  final int count;
  final Object Function(int i) keyOf;

  /// Read out together with the ways to move the row.
  final String Function(int i) nameOf;

  /// Builds a row around its handle.
  final Widget Function(int i, Widget handle) rowOf;

  /// The place it had, and the one it has now.
  final void Function(int from, int to) onMove;

  /// Above the rows. Scrolls along, but cannot be moved.
  final Widget? header;

  /// Below every row.
  static const double gap = Space.s;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ReorderableListView.builder(
      padding: pageInsets(context),
      buildDefaultDragHandles: false,
      // Flat, as everything else: a line around it instead of a shadow.
      proxyDecorator: (child, _, _) => Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            child,
            Positioned.fill(
              bottom: gap,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(FlatCard.radius),
                    border: Border.all(color: c.coral, width: 2),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      header: header,
      itemCount: count,
      onReorderItem: onMove,
      itemBuilder: (context, i) => ReorderableDelayedDragStartListener(
        key: ValueKey(keyOf(i)),
        index: i,
        // The list gives a screen reader ways to move it, which need a name
        // too.
        child: Semantics(
          label: nameOf(i),
          child: Padding(
            padding: const EdgeInsets.only(bottom: gap),
            child: rowOf(
              i,
              ReorderableDragStartListener(
                index: i,
                child: GestureDetector(
                  // Can be taken hold of beside the lines too. Touching it
                  // without moving it must not switch the row off.
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: () {},
                  child: SizedBox(
                    width: 56,
                    height: 48,
                    child: Icon(Icons.drag_handle_rounded, color: c.textSoft),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
