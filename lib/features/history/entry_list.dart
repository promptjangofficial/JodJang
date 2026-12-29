import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/parrot_stage.dart';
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
import '../../ui/panel.dart';
import '../../ui/press.dart';
import '../../ui/toast.dart';
import '../entry/open_entry.dart';

/// Entries grouped into a card per day, newest first. Loads more while
/// scrolling, so years of entries open as fast as a week of them.
///
/// Holding one starts choosing several, to delete them at once.
class EntryList extends ConsumerStatefulWidget {
  const EntryList({super.key, required this.filter, this.empty, this.head});

  final EntryFilter filter;

  /// Where the parrot goes while entries are being chosen on a phone, where
  /// the bar would be in front of it.
  static const perch = 'bar';

  /// Shown when nothing fits, instead of how to get started.
  final Empty? empty;

  /// Scrolls along above the entries.
  final Widget? head;

  @override
  ConsumerState<EntryList> createState() => _EntryListState();
}

class _EntryListState extends ConsumerState<EntryList> {
  static const _step = 80;

  final _scroll = ScrollController();
  int _limit = _step;

  /// The chosen entries. Choosing goes on as long as there are any.
  Set<String> _picked = const {};
  bool _deleting = false;
  bool _wasPicking = false;

  /// What is on screen. Stays there while a longer list or another filter is
  /// being read, so that searching does not flicker.
  List<Entry>? _entries;
  Map<Day, Totals> _sums = const {};

  @override
  void didUpdateWidget(EntryList old) {
    super.didUpdateWidget(old);
    if (old.filter != widget.filter) {
      _limit = _step;
      _picked = const {};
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

  void _pick(String id) => setState(() {
    _picked = _picked.contains(id)
        ? _picked.difference({id})
        : {..._picked, id};
  });

  /// Lets go of what was deleted or changed elsewhere, so that nothing is
  /// deleted that cannot be seen in this list.
  Future<void> _prune() async {
    if (_picked.isEmpty) return;
    final filter = widget.filter;
    final all = await ref.read(ledgerProvider).entryIds(filter);
    if (!mounted || filter != widget.filter) return;
    final left = _picked.intersection(all);
    if (left.length != _picked.length) setState(() => _picked = left);
  }

  /// All that fit, also those not read yet. Once more lets go of them.
  Future<void> _pickAll() async {
    final filter = widget.filter;
    final all = await ref.read(ledgerProvider).entryIds(filter);
    if (!mounted || _picked.isEmpty || filter != widget.filter) return;
    setState(() => _picked = _picked.containsAll(all) ? const {} : all);
  }

  Future<void> _delete() async {
    if (_deleting) return;
    _deleting = true;
    final s = Strings.of(context);
    final ledger = ref.read(ledgerProvider);
    final place = context.getInheritedWidgetOfExactType<EntryPlace>();
    try {
      final gone = await ledger.deleteEntries(_picked);
      place?.onDeleted(gone.toSet());
      if (gone.isNotEmpty) {
        showToast(
          s.entriesDeleted(gone.length),
          action: s.undo,
          onAction: () => ledger.restoreEntries(gone),
        );
      }
      if (mounted) setState(() => _picked = const {});
    } on Object {
      showToast(s.saveFailed);
    }
    _deleting = false;
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final picking = _picked.isNotEmpty;
    if (picking != _wasPicking) {
      _wasPicking = picking;
      // The bar is a place for the parrot, which looks once it is there.
      ref.read(parrotStageProvider).moved();
    }
    final query = (filter: widget.filter, limit: _limit);
    ref.listen(entriesProvider(query), (_, _) => _prune());
    final read = ref.watch(entriesProvider(query));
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
    final head = widget.head == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(bottom: CardPage.gap),
            child: widget.head,
          );
    if (entries == null) return const SizedBox.shrink();
    if (entries.isEmpty) {
      return ListView(
        padding: pageInsets(context),
        children: [
          ?head,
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
    final room = pageInsets(context);
    final list = NotificationListener<ScrollNotification>(
      onNotification: _more,
      child: ListView.builder(
        controller: _scroll,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: picking
            ? room + const EdgeInsets.only(bottom: _PickBar.height + Space.s)
            : room,
        itemCount: days.length + (head == null ? 0 : 1),
        itemBuilder: (context, i) {
          if (head != null && i == 0) return head;
          final (day, list) = days[head == null ? i : i - 1];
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
                    EntryRowTile(
                      e,
                      walletId: widget.filter.walletId,
                      picked: picking ? _picked.contains(e.row.id) : null,
                      onPick: () {
                        if (!picking) HapticFeedback.mediumImpact();
                        _pick(e.row.id);
                      },
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
    return PopScope(
      canPop: !picking,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _picked = const {});
      },
      child: Stack(
        children: [
          Positioned.fill(child: list),
          if (picking)
            Positioned(
              left: Space.m,
              right: Space.m,
              bottom: room.bottom - Space.s,
              child: Perch(
                name: MediaQuery.sizeOf(context).width < Breakpoints.rail
                    ? EntryList.perch
                    : null,
                fixed: true,
                size: 54,
                along: 0.4,
                child: _PickBar(
                  count: _picked.length,
                  onClose: () => setState(() => _picked = const {}),
                  onAll: _pickAll,
                  onDelete: _delete,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// How many are chosen, and what to do with them.
class _PickBar extends StatelessWidget {
  const _PickBar({
    required this.count,
    required this.onClose,
    required this.onAll,
    required this.onDelete,
  });

  final int count;
  final VoidCallback onClose;
  final VoidCallback onAll;
  final VoidCallback onDelete;

  static const double height = 58;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.colors;
    Widget button(String label, VoidCallback onTap, Color color, Color ink) =>
        Press(
          onTap: onTap,
          color: color,
          radius: 21,
          child: Container(
            height: 42,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: Space.m),
            child: Text(
              label,
              textScaler: MediaQuery.textScalerOf(context)
                  .clamp(maxScaleFactor: 1.3),
              style: context.type.labelLarge!.copyWith(color: ink),
            ),
          ),
        );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: Space.s),
          decoration: BoxDecoration(
            color: c.main,
            borderRadius: BorderRadius.circular(height / 2),
          ),
          child: Row(
            children: [
              RoundButton(
                icon: Icons.close_rounded,
                label: s.cancel,
                onTap: onClose,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    s.picked(count),
                    style: context.type.titleMedium!.copyWith(
                      color: AppColors.night.text,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: Space.s),
              button(s.tabAll, onAll, c.surface, c.text),
              const SizedBox(width: Space.s),
              button(s.delete, onDelete, c.coral, c.onCoral),
            ],
          ),
        ),
      ),
    );
  }
}

/// One entry. Tapping opens it, or chooses it while several are being chosen.
class EntryRowTile extends StatelessWidget {
  const EntryRowTile(
    this.entry, {
    super.key,
    this.walletId,
    this.picked,
    this.onPick,
    this.day,
    this.today,
  });

  final Entry entry;

  /// The name of its day, said instead of the category and wallet where the
  /// list itself does not say it.
  final String? day;

  /// Where the days are mixed: an entry of another day than this one says
  /// which, instead of its time.
  final Day? today;

  /// The wallet this list is about. A transfer then shows which way the money
  /// went for that wallet.
  final String? walletId;

  /// Whether it is one of the chosen ones. Null while none are being chosen.
  final bool? picked;

  /// What holding it does. Null for nothing.
  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final sign = switch (entry.toWallet) {
      null => null,
      _ when walletId == null => null,
      final to => to.id == walletId ? '+' : '−',
    };
    final made = Day(entry.row.day);
    final when = switch (today) {
      final today? when today != made => s.dayName(made, today),
      _ => switch (entry.at) {
        final at? => s.clock(at),
        null => null,
      },
    };
    final detail = [?when, s.entryDetail(entry)].join(' · ');
    return Press(
      onTap: picked == null ? () => openEntry(context, entry: entry) : onPick,
      onLongPress: onPick,
      style: picked == null ? PressStyle.marks : PressStyle.wave,
      selected: picked,
      radius: Corner.s,
      child: AmountRow(
        mark: picked ?? false
            ? const _Check()
            : Art(entryPicture(entry), size: 42, tinted: true),
        title: s.entryTitle(entry),
        detail: day ?? detail,
        badge: entry.attached
            ? Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Icon(
                  entry.slip
                      ? Icons.receipt_long_rounded
                      : Icons.attach_file_rounded,
                  size: 15,
                  color: context.colors.textSoft,
                  semanticLabel: entry.slip ? s.withSlip : s.withPictures,
                ),
              )
            : null,
        amount: Amount(entry.amount, kind: entry.row.kind, sign: sign),
      ),
    );
  }
}

/// Takes the place of the picture of a chosen entry.
class _Check extends StatelessWidget {
  const _Check();

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: context.colors.coral,
    ),
    child: Icon(Icons.check_rounded, size: 24, color: context.colors.onCoral),
  );
}
