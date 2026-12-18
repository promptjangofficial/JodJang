import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/strings.dart';
import '../../theme/tokens.dart';
import '../../ui/card.dart';
import '../../ui/page_list.dart';
import '../../ui/panel.dart';
import '../../ui/switch_card.dart';
import '../settings/settings.dart';
import 'home_layout.dart';

void showArrangeHome(BuildContext context) =>
    showPanel<void>(context, (_) => const ArrangeHome());

/// Which cards the home page has, and in which order. Every change shows at
/// once, there is nothing to save.
class ArrangeHome extends ConsumerWidget {
  const ArrangeHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final c = context.colors;
    final layout = ref.watch(homeLayoutProvider);
    final change = ref.read(settingsProvider.notifier).setHomeLayout;
    final cards = layout.movable;

    Widget row(HomeCard card, {String? body, Widget? leading}) => Padding(
      key: ValueKey(card),
      padding: const EdgeInsets.only(bottom: Space.s),
      child: SwitchCard(
        leading: leading,
        title: _name(s, card),
        body: body,
        on: !layout.hidden.contains(card),
        onChanged: (on) => change(layout.show(card, on: on)),
      ),
    );

    return Column(
      children: [
        PanelHeader(
          title: s.arrangeHome,
          onClose: () => Navigator.pop(context),
          actions: [
            if (!layout.isFirst)
              RoundButton(
                label: s.arrangeReset,
                onTap: () => change(const HomeLayout()),
                icon: Icons.restart_alt_rounded,
              ),
          ],
        ),
        Expanded(
          child: ReorderableListView.builder(
            padding: pageInsets(context),
            buildDefaultDragHandles: false,
            // Flat, as everything else: a line around it instead of a shadow.
            proxyDecorator: (child, _, _) => Material(
              type: MaterialType.transparency,
              child: Stack(
                children: [
                  child,
                  Positioned.fill(
                    bottom: Space.s,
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
            header: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s.arrangeHint, style: context.type.bodySmall),
                const SizedBox(height: Space.s),
                row(HomeCard.scene, body: s.arrangeSceneBody),
              ],
            ),
            itemCount: cards.length,
            onReorderItem: (from, to) => change(layout.move(from, to)),
            itemBuilder: (context, i) => ReorderableDelayedDragStartListener(
              key: ValueKey(cards[i]),
              index: i,
              // The list gives a screen reader ways to move it, which need a
              // name too.
              child: Semantics(
                label: _name(s, cards[i]),
                child: row(
                  cards[i],
                  leading: ReorderableDragStartListener(
                    index: i,
                    child: GestureDetector(
                      // Can be taken hold of beside the lines too. Touching it
                      // without moving it must not switch the card off.
                      behavior: HitTestBehavior.opaque,
                      excludeFromSemantics: true,
                      onTap: () {},
                      child: SizedBox(
                        width: 56,
                        height: 48,
                        child: Icon(
                          Icons.drag_handle_rounded,
                          color: c.textSoft,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static String _name(Strings s, HomeCard card) => switch (card) {
    HomeCard.scene => s.arrangeScene,
    HomeCard.due => s.due,
    HomeCard.bills => s.cardBills,
    HomeCard.month => s.thisMonth,
    HomeCard.worth => s.worth,
    HomeCard.list => s.list,
    HomeCard.budgets => s.budgets,
    HomeCard.goals => s.tabGoals,
    HomeCard.spending => s.topSpending,
    HomeCard.latest => s.latest,
  };
}
