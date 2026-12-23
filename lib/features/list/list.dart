import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/amount_field.dart';
import '../../ui/big_button.dart';
import '../../ui/card.dart';
import '../../ui/empty.dart';
import '../../ui/page_list.dart';
import '../../ui/panel.dart';
import '../../ui/press.dart';
import '../../ui/toast.dart';
import '../../ui/wheel.dart';
import '../entry/entry_form.dart';
import 'item_editor.dart';

/// The known prices of [items] together.
Money priceOf(Iterable<ItemRow> items) =>
    Money(items.fold(0, (sum, i) => sum + (i.price ?? 0)));

/// Things to buy or to remember. What is ticked waits below, to be written
/// down as one expense.
class ListTab extends ConsumerWidget {
  const ListTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final items = ref.watch(itemsProvider).value;
    // The form picks one right when it opens, so they have to be there.
    ref.watch(categoriesProvider(EntryKind.expense));
    if (items == null) return const SizedBox.shrink();
    final open = [
      for (final i in items)
        if (i.tickedAt == null) i,
    ];
    final ticked = [
      for (final i in items)
        if (i.tickedAt != null) i,
    ];
    return CardPage(
      wide: [
        const _AddItem(),
        if (items.isEmpty)
          FlatCard(
            child: Empty(
              picture: 'basket',
              title: s.listEmptyTitle,
              body: s.listEmptyBody,
            ),
          ),
      ],
      cards: [
        if (open.isNotEmpty)
          FlatCard(
            title: s.list,
            trailing: _total(context, open),
            child: Column(children: [for (final i in open) ItemLine(i)]),
          ),
        if (ticked.isNotEmpty)
          FlatCard(
            title: s.ticked,
            trailing: _total(context, ticked),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final i in ticked) ItemLine(i),
                const SizedBox(height: Space.s),
                BigButton(
                  label: s.saveAsExpense,
                  onTap: () => _buy(context, ticked),
                ),
                const SizedBox(height: Space.xs),
                Press(
                  onTap: () => removeItems(context, ref, ticked),
                  radius: 22,
                  child: Container(
                    height: 44,
                    alignment: Alignment.center,
                    child: Text(
                      s.clearTicked,
                      style: context.type.labelLarge!.copyWith(
                        color: context.colors.textSoft,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget? _total(BuildContext context, List<ItemRow> items) {
    final total = priceOf(items);
    if (total.isZero) return null;
    return Amount(
      total,
      style: context.type.titleMedium!.copyWith(color: context.colors.textSoft),
    );
  }

  void _buy(BuildContext context, List<ItemRow> items) => showPanel<void>(
    context,
    (context) => EntryForm(
      items: items,
      onClose: () => Navigator.pop(context),
      onDone: () => Navigator.pop(context),
    ),
  );
}

/// Takes things off the list, with a way back.
Future<bool> removeItems(
  BuildContext context,
  WidgetRef ref,
  List<ItemRow> items,
) async {
  final s = Strings.of(context);
  final ledger = ref.read(ledgerProvider);
  final ids = [for (final i in items) i.id];
  try {
    await ledger.deleteItems(ids);
  } on Object {
    showToast(s.saveFailed);
    return false;
  }
  showToast(
    s.itemsRemoved(ids.length),
    action: s.undo,
    onAction: () => ledger.restoreItems(ids),
  );
  return true;
}

/// One thing on the list. The circle ticks it, the rest opens it.
class ItemLine extends ConsumerWidget {
  const ItemLine(this.item, {super.key});

  final ItemRow item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final c = context.colors;
    final ticked = item.tickedAt != null;
    void tick() => ref.read(ledgerProvider).tickItem(item.id, ticked: !ticked);
    return WheelHold(
      key: ValueKey(item.id),
      title: item.name,
      picture: 'list',
      actions: [
        WheelAction(
          picture: 'edit',
          label: s.editItem,
          onChosen: () => showItemEditor(context, item),
        ),
        WheelAction(
          picture: ticked ? 'untick' : 'tick',
          label: ticked ? s.untick : s.tick,
          onChosen: tick,
        ),
        WheelAction(
          picture: 'bin',
          label: s.delete,
          onChosen: () => removeItems(context, ref, [item]),
        ),
      ],
      child: Row(
        children: [
          Press(
            label: '${ticked ? s.untick : s.tick}: ${item.name}',
            selected: ticked,
            radius: 22,
            onTap: tick,
            child: SizedBox(
              width: 40,
              height: 44,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Icon(
                  ticked ? Icons.check_circle_rounded : Icons.circle_outlined,
                  size: 26,
                  color: ticked ? c.coral : c.textSoft,
                ),
              ),
            ),
          ),
          Expanded(
            child: Press(
              onTap: () => showItemEditor(context, item),
              style: PressStyle.marks,
              radius: Corner.s,
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.name,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.bodyLarge!.copyWith(
                          color: ticked ? c.textSoft : c.text,
                          decoration: ticked
                              ? TextDecoration.lineThrough
                              : null,
                          decorationColor: c.textSoft,
                        ),
                      ),
                    ),
                    if (item.price case final price?)
                      Padding(
                        padding: const EdgeInsets.only(left: Space.m),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 110),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Amount(
                              Money(price),
                              style: context.type.titleMedium!.copyWith(
                                color: ticked ? c.textSoft : c.text,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Writes one thing down, and is ready for the next one right away.
class _AddItem extends ConsumerStatefulWidget {
  const _AddItem();

  @override
  ConsumerState<_AddItem> createState() => _AddItemState();
}

class _AddItemState extends ConsumerState<_AddItem> {
  final _name = TextEditingController();
  final _price = TextEditingController();
  final _nameFocus = FocusNode();

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final price = Money.tryParse(_price.text) ?? Money.zero;
    final s = Strings.of(context);
    // Emptied before saving, so a second tap does not add it twice.
    _name.clear();
    _price.clear();
    _nameFocus.requestFocus();
    setState(() {});
    try {
      await ref
          .read(ledgerProvider)
          .addItem(name, price: price.isZero ? null : price);
    } on Object {
      if (mounted && _name.text.isEmpty) _name.text = name;
      showToast(s.saveFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.colors;
    final ready = _name.text.trim().isNotEmpty;
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _name,
            focusNode: _nameFocus,
            maxLength: itemLength,
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            // Instead of closing the keyboard.
            onEditingComplete: _add,
            decoration: InputDecoration(hintText: s.listHint, counterText: ''),
          ),
        ),
        const SizedBox(width: Space.s),
        SizedBox(
          width: 96,
          child: AmountField(controller: _price, hint: s.price, onDone: _add),
        ),
        const SizedBox(width: Space.s),
        Tooltip(
          message: s.addToList,
          excludeFromSemantics: true,
          child: Press(
            label: s.addToList,
            color: ready ? c.coral : c.surface,
            radius: 24,
            onTap: ready ? _add : null,
            child: SizedBox.square(
              dimension: 48,
              child: Icon(
                Icons.add_rounded,
                color: ready ? c.onCoral : c.textSoft,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The newest things on the list, on the home page.
class ListCard extends ConsumerWidget {
  const ListCard({super.key, this.onTap});

  static const _most = 4;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final items = ref.watch(itemsProvider).value ?? const <ItemRow>[];
    final open = [
      for (final i in items)
        if (i.tickedAt == null) i,
    ];
    final ticked = items.length - open.length;
    final more = open.length - _most;
    return FlatCard(
      title: s.list,
      trailing: Press(
        onTap: onTap,
        style: PressStyle.marks,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            s.seeAll,
            style: context.type.labelLarge!.copyWith(
              color: context.colors.coralStrong,
            ),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final i in open.take(_most)) ItemLine(i),
          if (more > 0 || ticked > 0)
            Padding(
              padding: const EdgeInsets.only(top: Space.xs),
              child: Text(
                [
                  if (more > 0) s.listMore(more),
                  if (ticked > 0) s.listTicked(ticked),
                ].join(', '),
                style: context.type.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}
