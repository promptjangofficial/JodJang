import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/big_button.dart';
import '../../ui/chip.dart';
import '../../ui/names.dart';
import '../../ui/panel.dart';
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
          onChosen: () =>
              showPanel<void>(context, (_) => _Rename(wallet), maxHeight: 280),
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
    await ledger.changeWallet(wallet.id, hidden: hidden);
  } on Object {
    return showToast(s.saveFailed);
  }
  showToast(
    hidden ? s.walletHidden : s.walletShown,
    action: s.undo,
    onAction: () => ledger.changeWallet(wallet.id, hidden: !hidden),
  );
}

/// Deletes a wallet right away when nothing is in it. Otherwise it asks where
/// its entries go, so that none is ever lost.
Future<void> removeWallet(
  BuildContext context,
  Ledger ledger,
  Wallet wallet,
) async {
  final s = Strings.of(context);
  try {
    final uses = await ledger.walletUses(wallet.id);
    if (uses > 0) {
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

class _Rename extends ConsumerStatefulWidget {
  const _Rename(this.wallet);

  final Wallet wallet;

  @override
  ConsumerState<_Rename> createState() => _RenameState();
}

class _RenameState extends ConsumerState<_Rename> {
  late final _name = TextEditingController(text: widget.wallet.row.name);
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _ready => _name.text.trim().isNotEmpty;

  Future<void> _save() async {
    if (_saving || !_ready) return;
    _saving = true;
    final s = Strings.of(context);
    try {
      await ref
          .read(ledgerProvider)
          .changeWallet(widget.wallet.id, name: _name.text.trim());
      if (mounted) Navigator.pop(context);
    } on Object {
      _saving = false;
      showToast(s.saveFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      children: [
        PanelHeader(title: s.rename, onClose: () => Navigator.pop(context)),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(Space.m),
            children: [
              TextField(
                controller: _name,
                autofocus: true,
                maxLength: 40,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
                onEditingComplete: _save,
                decoration: InputDecoration(
                  counterText: '',
                  hintText: s.wallet(widget.wallet.row),
                ),
              ),
            ],
          ),
        ),
        SaveBar(onSave: _ready ? _save : null),
      ],
    );
  }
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
    final body = context.type.bodyMedium;
    final into = _into;
    return Column(
      children: [
        PanelHeader(
          title: s.removeWallet,
          onClose: () => Navigator.pop(context),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(Space.m),
            children: [
              Text(
                s.removeWalletBody(widget.uses, s.wallet(wallet.row)),
                style: body,
              ),
              const SizedBox(height: Space.m),
              Wrap(
                spacing: Space.s,
                runSpacing: Space.s,
                children: [
                  for (final w in ref.watch(walletsProvider))
                    if (w.id != wallet.id)
                      ChoiceTile(
                        picture: walletPicture(w.row.type),
                        label: s.wallet(w.row),
                        selected: w.id == into?.id,
                        onTap: () => _choose(w),
                      ),
                ],
              ),
              if (into != null) ...[
                const SizedBox(height: Space.m),
                Text(
                  wallet.row.hidden ? s.moveAddsToTotal : s.moveKeepsTotal,
                  style: body,
                ),
                if (_between > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: Space.s),
                    child: Text(s.moveBetween(_between), style: body),
                  ),
              ],
              if (!wallet.row.hidden) ...[
                const SizedBox(height: Space.l),
                Text(s.hideInstead, style: context.type.bodySmall),
                const SizedBox(height: Space.s),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ChoiceTile(
                    icon: Icons.visibility_off_outlined,
                    label: s.hideWallet,
                    onTap: () {
                      setWalletHidden(
                        s,
                        ref.read(ledgerProvider),
                        wallet,
                        true,
                      );
                      Navigator.pop(context);
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            Space.m,
            Space.s,
            Space.m,
            MediaQuery.paddingOf(context).bottom + Space.m,
          ),
          child: BigButton(
            label: s.moveAndRemove,
            onTap: into == null ? null : () => _move(into),
          ),
        ),
      ],
    );
  }
}
