import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/entry_filter.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/card.dart';
import '../../ui/chip.dart';
import '../../ui/names.dart';
import '../../ui/page_list.dart';
import '../../ui/panel.dart';
import '../entry/open_entry.dart';
import '../history/entry_list.dart';
import '../home/scene.dart';
import 'card_bills.dart';
import 'fix_balance.dart';
import 'wallet_editor.dart';

/// One wallet: its balance and everything that went through it.
class WalletPage extends ConsumerWidget {
  const WalletPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    // Once the wallet is gone, so is its page.
    ref.listen(allWalletsProvider, (_, now) {
      final route = ModalRoute.of(context);
      if (now.value?.every((w) => w.id != id) ?? false) {
        if (route != null && route.isActive) {
          Navigator.of(context).removeRoute(route);
        }
      }
    });
    final wallet = ref
        .watch(allWalletsProvider)
        .value
        ?.where((w) => w.id == id)
        .firstOrNull;
    if (wallet == null) return const Scaffold();
    return Scaffold(
      body: Column(
        children: [
          PanelHeader(
            title: s.wallet(wallet.row),
            closeIcon: Icons.arrow_back_rounded,
            onClose: () => Navigator.pop(context),
            actions: [
              RoundButton(
                label: s.editWallet,
                onTap: () => showWalletEditor(context, wallet: wallet.row),
                icon: Icons.edit_outlined,
              ),
            ],
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: EntryList(
                filter: EntryFilter(walletId: id),
                head: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Head(wallet),
                    if (hasBillCard(wallet)) ...[
                      const SizedBox(height: CardPage.gap),
                      BillCard(wallet),
                    ],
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

/// What is in the wallet, what this month did to it, and what can be done.
class _Head extends ConsumerWidget {
  const _Head(this.wallet);

  final Wallet wallet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final c = context.colors;
    final flow = ref.watch(flowProvider(wallet.id)).value;
    return FlatCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Art(walletPicture(wallet.row), size: 60, tinted: true),
              const SizedBox(width: Space.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.walletTypeName(wallet.row.type),
                      style: context.type.bodySmall,
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: CountedAmount(
                        wallet.balance,
                        style: context.type.displayLarge!.copyWith(
                          color: wallet.balance.isNegative ? c.expense : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.m),
          Row(
            children: [
              _Flow(label: s.cameIn, money: flow?.came, color: c.income),
              const SizedBox(width: Space.s),
              _Flow(label: s.wentOut, money: flow?.went, color: c.expense),
            ],
          ),
          const SizedBox(height: Space.m),
          Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            children: [
              // A hidden wallet is not offered in the form.
              if (!wallet.row.hidden) ...[
                ChoiceTile(
                  icon: Icons.add_rounded,
                  label: s.addEntry,
                  color: c.bg,
                  onTap: () => showEntryPanel(context, wallet: wallet.id),
                ),
                ChoiceTile(
                  icon: Icons.swap_horiz_rounded,
                  label: s.transfer,
                  color: c.bg,
                  onTap: () => showEntryPanel(
                    context,
                    kind: EntryKind.transfer,
                    wallet: wallet.id,
                  ),
                ),
              ],
              ChoiceTile(
                icon: Icons.balance_rounded,
                label: s.fixBalance,
                color: c.bg,
                onTap: () => showFixBalance(context, wallet.id),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Flow extends StatelessWidget {
  const _Flow({required this.label, required this.money, required this.color});

  final String label;

  /// Null while it is being read.
  final Money? money;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.bg,
        borderRadius: BorderRadius.circular(Corner.m),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: context.type.bodySmall),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Amount(
                money ?? Money.zero,
                style: context.type.titleLarge!.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
