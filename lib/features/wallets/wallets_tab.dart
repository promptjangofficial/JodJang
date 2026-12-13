import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/ledger.dart';
import '../../data/wallet_type.dart';
import '../../l10n/gen/strings.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/card.dart';
import '../../ui/names.dart';
import '../../ui/page_list.dart';
import 'wallet_editor.dart';
import 'wallet_mark.dart';
import 'wallet_page.dart';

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
      itemBuilder: (context, i) =>
          i == wallets.length ? const _AddCard() : _WalletCard(wallets[i]),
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
    final bands = ref.watch(bandsProvider);
    final have = bands.fold(
      0,
      (sum, w) => w.balance.satang > 0 ? sum + w.balance.satang : sum,
    );
    final share = have == 0 ? 0.0 : wallet.balance.satang / have;
    return OnyxCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => WalletPage(id: wallet.id)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              WalletMark(band: bands.indexWhere((w) => w.id == wallet.id)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  s.wallet(wallet.row),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.titleMedium,
                ),
              ),
              Icon(walletIcon(wallet.row.type), size: 20, color: c.textSoft),
            ],
          ),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Amount(
              wallet.balance,
              style: context.type.headlineMedium!.copyWith(
                fontWeight: FontWeight.w400,
                fontVariations: const [FontVariation('wght', 400)],
              ),
            ),
          ),
          const SizedBox(height: Space.s),
          if (!wallet.row.hidden) ...[
            ProgressLine(share),
            const SizedBox(height: 6),
          ],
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
    );
  }
}

class _AddCard extends StatelessWidget {
  const _AddCard();

  @override
  Widget build(BuildContext context) => OnyxCard(
    padding: EdgeInsets.zero,
    onTap: () => showWalletEditor(context),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.add_rounded),
          const SizedBox(height: Space.xs),
          Text(Strings.of(context).addWallet, style: context.type.titleMedium),
        ],
      ),
    ),
  );
}
