import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/strings.dart';
import '../../theme/tokens.dart';
import '../../ui/arrange.dart';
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
    final layout = ref.watch(homeLayoutProvider);
    final change = ref.read(settingsProvider.notifier).setHomeLayout;
    final cards = layout.movable;

    Widget row(HomeCard card, {String? body, Widget? leading}) => SwitchCard(
      leading: leading,
      title: _name(s, card),
      body: body,
      on: !layout.hidden.contains(card),
      onChanged: (on) => change(layout.show(card, on: on)),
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
          child: ArrangeList(
            header: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s.arrangeHint, style: context.type.bodySmall),
                const SizedBox(height: Space.s),
                row(HomeCard.scene, body: s.arrangeSceneBody),
                const SizedBox(height: ArrangeList.gap),
              ],
            ),
            count: cards.length,
            keyOf: (i) => cards[i],
            nameOf: (i) => _name(s, cards[i]),
            onMove: (from, to) => change(layout.move(from, to)),
            rowOf: (i, handle) => row(cards[i], leading: handle),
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
