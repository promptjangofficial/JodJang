import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../state/providers.dart';
import '../../ui/chip.dart';
import '../../ui/names.dart';
import '../../ui/panel.dart';
import '../../ui/rename.dart';
import '../../ui/take_over.dart';
import '../../ui/toast.dart';
import '../../ui/wheel.dart';
import 'fix_balance.dart';
import 'wallet_editor.dart';

/// Opens a wheel with everything that can be done with a wallet when [child]
/// is held.
class WalletHold extends ConsumerWidget {
  const WalletHold({super.key, required this.wallet, required this.child});

  final Wallet wallet;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final ledger = ref.read(ledgerProvider);
    final hidden = wallet.row.hidden;
    return WheelHold(
      title: s.wallet(wallet.row),
      picture: walletPicture(wallet.row.type),
      actions: [
        WheelAction(
          picture: 'edit',
          label: s.editItem,
          onChosen: () => showWalletEditor(context, wallet: wallet.row),
        ),
        WheelAction(
          picture: 'sell',
          label: s.rename,
          onChosen: () => showRename(
            context,
            name: wallet.row.name,
            shown: s.wallet(wallet.row),
            longest: walletNameLength,
            save: (name) => ledger.changeWallet(wallet.id, name: name),
          ),
        ),
        WheelAction(
          picture: 'correction',
          label: s.fixBalance,
          onChosen: () => showFixBalance(context, wallet.id),
        ),
        // One wallet has to stay in use.
        if (hidden || ref.watch(walletsProvider).length > 1) ...[
          WheelAction(
            picture: hidden ? 'show' : 'hide',
            label: hidden ? s.show : s.hide,
            onChosen: () => setWalletHidden(s, ledger, wallet, !hidden),
          ),
          WheelAction(
            picture: 'bin',
            label: s.delete,
            onChosen: () => removeWallet(context, ledger, wallet),
          ),
        ],
      ],
      child: child,
    );
  }
}

Future<void> setWalletHidden(
  Strings s,
  Ledger ledger,
  Wallet wallet,
  bool hidden,
) async {
  try {
    if (!await ledger.setWalletHidden(wallet.id, hidden: hidden)) return;
  } on Object {
    return showToast(s.saveFailed);
  }
  showToast(
    hidden ? s.walletHidden : s.walletShown,
    action: s.undo,
    onAction: () => ledger.setWalletHidden(wallet.id, hidden: !hidden),
  );
}

/// Deletes a wallet right away when nothing is in it. Otherwise it asks where
/// its entries and its money go, so that nothing is ever lost.
Future<void> removeWallet(
  BuildContext context,
  Ledger ledger,
  Wallet wallet,
) async {
  final s = Strings.of(context);
  try {
    final uses = await ledger.walletUses(wallet.id);
    if (uses > 0 || wallet.row.opening != 0) {
      if (!context.mounted) return;
      await showPanel<void>(
        context,
        (_) => _MoveAndRemove(wallet, uses),
        maxHeight: 480,
      );
      return;
    }
    if (!await ledger.deleteWallet(wallet.id)) return;
  } on Object {
    return showToast(s.saveFailed);
  }
  showToast(
    s.walletRemoved,
    action: s.undo,
    onAction: () => ledger.restoreWallet(wallet.id),
  );
}

/// Asks which wallet takes over what is in this one.
class _MoveAndRemove extends ConsumerStatefulWidget {
  const _MoveAndRemove(this.wallet, this.uses);

  final Wallet wallet;

  /// How many entries are in it.
  final int uses;

  @override
  ConsumerState<_MoveAndRemove> createState() => _MoveAndRemoveState();
}

class _MoveAndRemoveState extends ConsumerState<_MoveAndRemove> {
  Wallet? _into;

  /// Transfers between this wallet and the chosen one.
  int _between = 0;
  bool _saving = false;

  Future<void> _choose(Wallet into) async {
    setState(() {
      _into = into;
      _between = 0;
    });
    final between = await ref
        .read(ledgerProvider)
        .transfersBetween(widget.wallet.id, into.id);
    if (mounted && _into?.id == into.id) setState(() => _between = between);
  }

  Future<void> _move(Wallet into) async {
    if (_saving) return;
    _saving = true;
    final s = Strings.of(context);
    final ledger = ref.read(ledgerProvider);
    try {
      final done = await ledger.mergeWallet(widget.wallet.id, into.id);
      if (mounted) Navigator.pop(context);
      showToast(
        s.movedTo(s.wallet(into.row)),
        action: s.undo,
        onAction: () => ledger.unmergeWallet(done),
      );
    } on Object {
      _saving = false;
      showToast(s.saveFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final wallet = widget.wallet;
    final into = _into;
    return TakeOver(
      title: s.removeWallet,
      question: widget.uses == 0
          ? s.removeWalletMoney(
              '${wallet.balance.isNegative ? '−' : ''}฿${wallet.balance.abs.digits}',
              s.wallet(wallet.row),
            )
          : s.removeWalletBody(widget.uses, s.wallet(wallet.row)),
      choices: [
        for (final w in ref.watch(walletsProvider))
          if (w.id != wallet.id)
            ChoiceTile(
              picture: walletPicture(w.row.type),
              label: s.wallet(w.row),
              selected: w.id == into?.id,
              onTap: () => _choose(w),
            ),
      ],
      notes: [
        if (into != null) ...[
          wallet.row.hidden ? s.moveAddsToTotal : s.moveKeepsTotal,
          if (_between > 0) s.moveBetween(_between),
        ],
      ],
      hide: s.hideWallet,
      onHide: wallet.row.hidden
          ? null
          : () => setWalletHidden(s, ref.read(ledgerProvider), wallet, true),
      onMove: into == null ? null : () => _move(into),
    );
  }
}
