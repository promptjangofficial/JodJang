import 'package:flutter/foundation.dart';

/// The cards on the home page, in the order they come at first. They are saved
/// by name.
enum HomeCard {
  /// Always on top, as it takes the full width.
  scene,
  due,
  bills,
  month,
  worth,
  list,
  budgets,
  goals,
  spending,
  latest,
}

/// The order of the home page, and what is left out of it.
@immutable
class HomeLayout {
  const HomeLayout([this.order = HomeCard.values, this.hidden = const {}]);

  /// Reads what [encode] wrote. Names it does not know are skipped. Cards it
  /// does not mention, because they are newer, go behind the one they follow
  /// at first.
  factory HomeLayout.decode(String? saved) {
    if (saved == null) return const HomeLayout();
    final byName = HomeCard.values.asNameMap();
    final order = <HomeCard>[];
    final hidden = <HomeCard>{};
    for (final part in saved.split(',')) {
      final off = part.startsWith('-');
      final card = byName[off ? part.substring(1) : part];
      if (card == null || order.contains(card)) continue;
      order.add(card);
      if (off) hidden.add(card);
    }
    order
      ..remove(HomeCard.scene)
      ..insert(0, HomeCard.scene);
    for (final card in HomeCard.values) {
      if (order.contains(card)) continue;
      order.insert(order.indexOf(HomeCard.values[card.index - 1]) + 1, card);
    }
    return HomeLayout(List.unmodifiable(order), Set.unmodifiable(hidden));
  }

  /// Every card, hidden ones too.
  final List<HomeCard> order;
  final Set<HomeCard> hidden;

  Iterable<HomeCard> get shown => order.where((c) => !hidden.contains(c));

  /// Those that can change places.
  List<HomeCard> get movable => order.sublist(1);

  bool get isFirst => hidden.isEmpty && listEquals(order, HomeCard.values);

  /// Null while nothing was changed, so that the order may still get better.
  String? encode() => isFirst
      ? null
      : [for (final c in order) '${hidden.contains(c) ? '-' : ''}${c.name}']
            .join(',');

  HomeLayout show(HomeCard card, {required bool on}) => HomeLayout(order, {
    for (final c in hidden)
      if (c != card) c,
    if (!on) card,
  });

  /// Moves a card within [movable]. [to] is its place once it was taken out.
  HomeLayout move(int from, int to) {
    final cards = movable.toList();
    cards.insert(to, cards.removeAt(from));
    return HomeLayout([HomeCard.scene, ...cards], hidden);
  }
}
