import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../art/pictures.dart';
import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../theme/tokens.dart';
import '../../ui/chip.dart';
import '../../ui/effects.dart';
import '../../ui/names.dart';
import '../../ui/press.dart';
import '../wallets/wallet_editor.dart';

/// The wallets to show as chosen: what the user picked as far as it is there,
/// else [otherwise], else the first ones. Never the same one twice.
({String? from, String? to}) pickWallets(
  List<Wallet> wallets, {
  String? from,
  String? to,
  String? otherwise,
}) {
  if (wallets.isEmpty) return (from: null, to: null);
  final ids = [for (final w in wallets) w.id];
  final first = ids.contains(from)
      ? from!
      : ids.contains(otherwise)
      ? otherwise!
      : ids.first;
  return (
    from: first,
    to: to != first && ids.contains(to)
        ? to
        : ids.where((id) => id != first).firstOrNull,
  );
}

/// One line of wallets, or two for a transfer.
class WalletPicker extends StatelessWidget {
  const WalletPicker({
    super.key,
    required this.wallets,
    required this.transfer,
    required this.from,
    required this.to,
    required this.onFrom,
    required this.onTo,
  });

  final List<Wallet> wallets;
  final bool transfer;
  final String? from;
  final String? to;
  final ValueChanged<String> onFrom;
  final ValueChanged<String> onTo;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    Widget line(String? chosen, ValueChanged<String> onChosen) => ChipLine(
      children: [
        for (final w in wallets)
          ChoiceTile(
            picture: walletPicture(w.row.type),
            label: s.wallet(w.row),
            selected: w.id == chosen,
            onTap: () => onChosen(w.id),
          ),
        ChoiceTile(
          icon: Icons.add_rounded,
          label: wallets.length < 3 ? s.addWallet : '',
          onTap: () => showWalletEditor(context),
        ),
      ],
    );
    if (!transfer) return line(from, onFrom);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Label(s.fromWallet),
        line(from, onFrom),
        _Label(s.toWallet),
        if (wallets.length < 2)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.s),
            child: Text(
              s.needTwoWallets,
              style: context.type.bodyMedium!.copyWith(
                color: context.colors.textSoft,
              ),
            ),
          ),
        line(to, onTo),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, Space.s),
    child: Text(text, style: context.type.bodySmall),
  );
}

/// Expense, income or transfer, in one groove with a sliding marker.
class KindSwitch extends StatelessWidget {
  const KindSwitch({super.key, required this.kind, required this.onChanged});

  final EntryKind kind;
  final ValueChanged<EntryKind> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = Strings.of(context);
    const all = [EntryKind.expense, EntryKind.income, EntryKind.transfer];
    return Container(
      height: 46,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(23),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: Effects.span(context, Motion.move),
            curve: Motion.curve,
            alignment: Alignment(-1 + all.indexOf(kind).toDouble(), 0),
            child: FractionallySizedBox(
              widthFactor: 1 / all.length,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: switch (kind) {
                    EntryKind.expense => Dye.coral,
                    EntryKind.income => Dye.sky,
                    _ => Dye.yellow,
                  },
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          Row(
            children: [
              for (final k in all)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: k == kind,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(k),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            s.kind(k),
                            style: context.type.labelLarge!.copyWith(
                              color: k == kind ? Dye.navy : c.textSoft,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The categories of one kind, as pictures with a name.
class CategoryGrid extends StatelessWidget {
  const CategoryGrid({
    super.key,
    required this.categories,
    required this.current,
    required this.chosen,
    required this.onChosen,
  });

  final List<CategoryRow> categories;

  /// The category the entry already has, which may be hidden by now.
  final CategoryRow? current;
  final String? chosen;
  final ValueChanged<String> onChosen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.colors;
    final all = [
      ...categories,
      if (current case final current?
          when current.hidden && current.id == chosen)
        current,
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.m - 3),
      child: LayoutBuilder(
        builder: (context, box) {
          final columns = math.max(4, box.maxWidth ~/ 92);
          final width = box.maxWidth / columns;
          return Wrap(
            children: [
              for (final category in all)
                SizedBox(
                  width: width,
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Press(
                      selected: category.id == chosen,
                      color: category.id == chosen ? c.coralSoft : c.surface,
                      border: category.id == chosen
                          ? c.coral
                          : c.coral.withValues(alpha: 0),
                      onTap: () => onChosen(category.id),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 6,
                          horizontal: 2,
                        ),
                        child: Column(
                          children: [
                            Art(category.icon, size: 38),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                s.category(category),
                                maxLines: 1,
                                style: context.type.labelMedium!.copyWith(
                                  color: category.id == chosen
                                      ? c.text
                                      : c.textSoft,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
