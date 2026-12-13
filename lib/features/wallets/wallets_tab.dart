import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/jar.dart';
import '../../data/ledger.dart';
import '../../data/wallet_type.dart';
import '../../l10n/gen/strings.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/card.dart';
import '../../ui/names.dart';
import '../../ui/page_list.dart';
import '../home/scene.dart';
import 'manage_wallet.dart';
import 'wallet_editor.dart';

/// Wallets as cards, of one type or all of them.
class WalletsTab extends ConsumerWidget {
  const WalletsTab({super.key, this.type, this.hidden = false});

  final WalletType? type;
  final bool hidden;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = hidden
        ? [
            for (final w in ref.watch(allWalletsProvider).value ?? <Wallet>[])
              if (w.row.hidden) w,
          ]
        : ref.watch(walletsProvider);
    final wallets = [
      for (final w in all)
        if (type == null || w.row.type == type) w,
    ];
    return GridView.builder(
      padding: pageInsets(context),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 420,
        mainAxisExtent:
            86 + MediaQuery.textScalerOf(context).scale(1).clamp(1, 2) * 64,
        mainAxisSpacing: CardPage.gap,
        crossAxisSpacing: CardPage.gap,
      ),
      itemCount: wallets.length + (hidden ? 0 : 1),
      itemBuilder: (context, i) => i == wallets.length
          ? const _AddCard()
          : WalletHold(
              key: ValueKey(wallets[i].id),
              wallet: wallets[i],
              child: _WalletCard(wallets[i]),
            ),
    );
  }
}

class _WalletCard extends ConsumerWidget {
  const _WalletCard(this.wallet);

  final Wallet wallet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final c = context.colors;
    final wallets = ref.watch(walletsProvider);
    final jar = jarOf(wallet, wallets);
    final have = wallets.fold(
      0,
      (sum, w) => w.balance.satang > 0 ? sum + w.balance.satang : sum,
    );
    final share = have == 0 ? 0.0 : wallet.balance.satang / have;
    return FlatCard(
      onTap: () => openWallet(context, wallet.id),
      child: Row(
        children: [
          Jar(
            level: jar.level,
            lid: jar.lid,
            picture: walletPicture(wallet.row.type),
            width: 66,
          ),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.wallet(wallet.row),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.titleMedium,
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: CountedAmount(
                    wallet.balance,
                    style: context.type.headlineMedium!.copyWith(
                      color: wallet.balance.isNegative ? c.expense : null,
                    ),
                  ),
                ),
                Text(
                  wallet.row.hidden
                      ? s.walletTypeName(wallet.row.type)
                      : wallet.balance.isNegative
                      ? s.owed
                      : s.shareOfTotal(s.percent(share)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AddCard extends StatelessWidget {
  const _AddCard();

  @override
  Widget build(BuildContext context) => FlatCard(
    padding: EdgeInsets.zero,
    onTap: () => showWalletEditor(context),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.add_rounded, color: context.colors.coral, size: 30),
          Text(Strings.of(context).addWallet, style: context.type.titleMedium),
        ],
      ),
    ),
  );
}
