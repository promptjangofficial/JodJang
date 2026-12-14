import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/jar.dart';
import '../../data/entry_filter.dart';
import '../../l10n/gen/strings.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/names.dart';
import '../../ui/panel.dart';
import '../../ui/press.dart';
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
    final jar = jarOf(wallet, ref.watch(walletsProvider));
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
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.l,
              Space.m,
              Space.l,
              Space.m,
            ),
            child: Row(
              children: [
                Jar(
                  level: jar.level,
                  lid: jar.lid,
                  picture: walletPicture(wallet.row.type),
                  width: 78,
                ),
                const SizedBox(width: Space.l),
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
                          style: context.type.displayLarge,
                        ),
                      ),
                      Press(
                        style: PressStyle.marks,
                        onTap: () => showFixBalance(context, id),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(
                            s.fixBalance,
                            style: context.type.labelLarge!.copyWith(
                              color: context.colors.coralStrong,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: EntryList(
                filter: EntryFilter(walletId: id),
                head: hasBillCard(wallet) ? BillCard(wallet) : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
