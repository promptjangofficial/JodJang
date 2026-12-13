import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/day.dart';
import '../../l10n/gen/strings.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/names.dart';
import '../../ui/panel.dart';
import '../history/entry_list.dart';
import 'wallet_editor.dart';

/// One wallet: its balance and everything that went through it.
class WalletPage extends ConsumerWidget {
  const WalletPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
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
              IconButton(
                tooltip: s.editWallet,
                onPressed: () => showWalletEditor(context, wallet: wallet.row),
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.edge,
              vertical: Space.s,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Amount(wallet.balance, style: context.type.displayLarge),
            ),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: EntryList(
                filter: (kind: null, walletId: id, range: allDays),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
