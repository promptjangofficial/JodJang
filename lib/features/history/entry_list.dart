import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/day.dart';
import '../../data/entry_filter.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/amount_row.dart';
import '../../ui/card.dart';
import '../../ui/empty.dart';
import '../../ui/names.dart';
import '../../ui/page_list.dart';
import '../../ui/press.dart';
import '../entry/open_entry.dart';

/// Entries grouped into a card per day, newest first. Loads more while
/// scrolling, so years of entries open as fast as a week of them.
class EntryList extends ConsumerStatefulWidget {
  const EntryList({super.key, required this.filter, this.empty});

  final EntryFilter filter;

  /// Shown when nothing fits, instead of how to get started.
  final Empty? empty;

  @override
  ConsumerState<EntryList> createState() => _EntryListState();
}

class _EntryListState extends ConsumerState<EntryList> {
  static const _step = 80;

  final _scroll = ScrollController();
  int _limit = _step;

  /// What is on screen. Stays there while a longer list or another filter is
  /// being read, so that searching does not flicker.
  List<Entry>? _entries;
  Map<Day, Totals> _sums = const {};

  @override
  void didUpdateWidget(EntryList old) {
    super.didUpdateWidget(old);
    if (old.filter != widget.filter) {
      _limit = _step;
      if (_scroll.hasClients) _scroll.jumpTo(0);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool _more(ScrollNotification n) {
    if (n.metrics.extentAfter < 800 && _entries?.length == _limit) {
      setState(() => _limit *= 2);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final read = ref.watch(
      entriesProvider((filter: widget.filter, limit: _limit)),
    );
    // Day sums count income and expense only. They would be wrong for one
    // wallet, where transfers matter too, and empty for transfers.
    final sumsRead =
        widget.filter.walletId != null ||
            widget.filter.kind == EntryKind.transfer
        ? const AsyncData(<Day, Totals>{})
        : ref.watch(daysProvider(widget.filter));
    // Both change together, or a day would show the sum of other entries.
    if ((read.value, sumsRead.value) case (final list?, final sums?)) {
      _entries = list;
      _sums = sums;
    }
    final entries = _entries;
    if (entries == null) return const SizedBox.shrink();
    if (entries.isEmpty) {
      return ListView(
        padding: pageInsets(context),
        children: [
          FlatCard(
            child:
                widget.empty ??
                Empty(title: s.noEntriesTitle, body: s.noEntriesBody),
          ),
        ],
      );
    }
    final days = <(Day, List<Entry>)>[];
    for (final e in entries) {
      final day = Day(e.row.day);
      if (days.isEmpty || days.last.$1 != day) days.add((day, []));
      days.last.$2.add(e);
    }
    final today = ref.watch(todayProvider);
    return NotificationListener<ScrollNotification>(
      onNotification: _more,
      child: ListView.builder(
        controller: _scroll,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: pageInsets(context),
        itemCount: days.length,
        itemBuilder: (context, i) {
          final (day, list) = days[i];
          final sum = _sums[day];
          final net = sum == null ? Money.zero : sum.income - sum.expense;
          return Padding(
            padding: const EdgeInsets.only(bottom: CardPage.gap),
            child: FlatCard(
              title: s.dayName(day, today),
              trailing: net.isZero
                  ? null
                  : Amount(
                      net,
                      sign: net.isNegative ? null : '+',
                      style: context.type.titleMedium!.copyWith(
                        color: context.colors.textSoft,
                      ),
                    ),
              padding: const EdgeInsets.symmetric(
                horizontal: Space.m,
                vertical: 12,
              ),
              child: Column(
                children: [
                  for (final e in list)
                    EntryRowTile(e, walletId: widget.filter.walletId),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// One entry. Tapping opens it.
class EntryRowTile extends StatelessWidget {
  const EntryRowTile(this.entry, {super.key, this.walletId});

  final Entry entry;

  /// The wallet this list is about. A transfer then shows which way the money
  /// went for that wallet.
  final String? walletId;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final sign = switch (entry.toWallet) {
      null => null,
      _ when walletId == null => null,
      final to => to.id == walletId ? '+' : '−',
    };
    return Press(
      onTap: () => openEntry(context, entry: entry),
      style: PressStyle.marks,
      radius: Corner.s,
      child: AmountRow(
        mark: Art(entryPicture(entry), size: 42, tinted: true),
        title: s.entryTitle(entry),
        detail: s.entryDetail(entry),
        amount: Amount(entry.amount, kind: entry.row.kind, sign: sign),
      ),
    );
  }
}
