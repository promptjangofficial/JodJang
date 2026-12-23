import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/ledger.dart';
import '../../data/wallet_type.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/card.dart';
import '../../ui/names.dart';
import '../../ui/page_list.dart';
import '../../ui/press.dart';
import '../home/scene.dart';
import 'manage_wallet.dart';
import 'wallet_editor.dart';

/// All wallets in use, or the hidden ones: a card for every type, with a line
/// for every wallet.
class WalletsTab extends ConsumerWidget {
  const WalletsTab({super.key, this.hidden = false});

  final bool hidden;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallets = hidden
        ? [
            for (final w in ref.watch(allWalletsProvider).value ?? <Wallet>[])
              if (w.row.hidden) w,
          ]
        : ref.watch(walletsProvider);
    return CardPage(
      wide: [if (!hidden) const _TotalCard()],
      cards: [
        for (final type in WalletType.values)
          if ([
                for (final w in wallets)
                  if (w.row.type == type) w,
              ]
              case final some when some.isNotEmpty)
            _TypeCard(key: ValueKey(type), type: type, wallets: some),
        if (!hidden)
          AddCard(
            label: Strings.of(context).addWallet,
            onTap: () => showWalletEditor(context),
          ),
      ],
    );
  }
}

class _TotalCard extends ConsumerWidget {
  const _TotalCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The dark shape is the same in both themes, and so is what is on it.
    const ink = AppColors.night;
    return FlatCard(
      color: context.colors.main,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            Strings.of(context).allWallets,
            style: context.type.bodyMedium!.copyWith(color: ink.text),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: CountedAmount(
              ref.watch(totalProvider),
              style: context.type.displayLarge!.copyWith(color: ink.text),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeCard extends StatelessWidget {
  const _TypeCard({super.key, required this.type, required this.wallets});

  final WalletType type;
  final List<Wallet> wallets;

  @override
  Widget build(BuildContext context) => FlatCard(
    padding: const EdgeInsets.all(Space.s),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // One alone says its type itself.
        if (wallets.length > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.s, Space.xs, Space.s, 2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    Strings.of(context).walletTypeName(type),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.bodySmall,
                  ),
                ),
                const SizedBox(width: Space.m),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Amount(
                      wallets.fold(Money.zero, (sum, w) => sum + w.balance),
                      style: context.type.bodySmall,
                    ),
                  ),
                ),
              ],
            ),
          ),
        for (final w in wallets)
          WalletHold(
            key: ValueKey(w.id),
            wallet: w,
            child: _WalletLine(w, showType: wallets.length == 1),
          ),
      ],
    ),
  );
}

class _WalletLine extends ConsumerWidget {
  const _WalletLine(this.wallet, {required this.showType});

  final Wallet wallet;
  final bool showType;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final c = context.colors;
    final limit = wallet.terms.limit;
    // The bank holds what instalments still owe against the limit.
    final held = ref.watch(heldProvider)[wallet.id] ?? Money.zero;
    final used = held - wallet.balance;
    return Press(
      style: PressStyle.marks,
      color: c.surface,
      onTap: () => openWallet(context, wallet.id),
      child: Padding(
        padding: const EdgeInsets.all(Space.s),
        child: LayoutBuilder(
          builder: (context, box) => Row(
            children: [
              Art(walletPicture(wallet.row), size: 40, tinted: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.wallet(wallet.row),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.titleMedium,
                    ),
                    if (limit == null) ...[
                      // Cash is mostly just called that.
                      if (showType &&
                          s.wallet(wallet.row) !=
                              s.walletTypeName(wallet.row.type))
                        Text(
                          s.walletTypeName(wallet.row.type),
                          style: context.type.bodySmall,
                        ),
                    ] else ...[
                      const SizedBox(height: 4),
                      ProgressLine(
                        used.isNegative ? 0 : used.satang / limit.satang,
                        height: 6,
                        color: used.satang > limit.satang ? c.expense : Dye.sky,
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          s.creditUsed(
                            baht(context, used.isNegative ? Money.zero : used),
                            baht(context, limit),
                          ),
                          style: context.type.bodySmall,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: Space.m),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth * 0.45),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: CountedAmount(
                    wallet.balance,
                    style: context.type.titleLarge!.copyWith(
                      color: wallet.balance.isNegative ? c.expense : null,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
