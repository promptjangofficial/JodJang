import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../data/wallet_type.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount_field.dart';
import '../../ui/big_button.dart';
import '../../ui/chip.dart';
import '../../ui/names.dart';
import '../../ui/panel.dart';
import '../../ui/toast.dart';
import 'manage_wallet.dart';

void showWalletEditor(BuildContext context, {WalletRow? wallet}) {
  showPanel<void>(context, (_) => WalletEditor(wallet: wallet), maxHeight: 620);
}

/// Places many people in Thailand keep money. Choosing one fills in the form.
const _ready = [
  ('KBank', WalletType.bank),
  ('NEXT', WalletType.bank),
  ('BAAC', WalletType.bank),
  ('TrueMoney', WalletType.eWallet),
  ('SCB', WalletType.bank),
  ('Bangkok Bank', WalletType.bank),
  ('Krungsri', WalletType.bank),
  ('GSB', WalletType.bank),
  ('ttb', WalletType.bank),
  ('LINE BK', WalletType.bank),
  ('ShopeePay', WalletType.eWallet),
];

class WalletEditor extends ConsumerStatefulWidget {
  const WalletEditor({super.key, this.wallet});

  /// Null makes a new one.
  final WalletRow? wallet;

  @override
  ConsumerState<WalletEditor> createState() => _WalletEditorState();
}

class _WalletEditorState extends ConsumerState<WalletEditor> {
  late final _name = TextEditingController(text: widget.wallet?.name);
  late final _amount = TextEditingController(
    text: switch (widget.wallet?.opening) {
      null || 0 => '',
      final o => Money(o).abs.digits,
    },
  );
  late WalletType _type = widget.wallet?.type ?? WalletType.bank;

  /// A starting balance can be below zero without the wallet being a card.
  late final bool _wasNegative = (widget.wallet?.opening ?? 0) < 0;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  bool _saving = false;

  bool get _owed =>
      _type == WalletType.credit ||
      (_wasNegative && widget.wallet?.type == _type);

  /// Writes once, however often the button is tapped, then closes.
  Future<void> _write(Future<void> Function(Ledger ledger) work) async {
    if (_saving) return;
    _saving = true;
    final s = Strings.of(context);
    try {
      await work(ref.read(ledgerProvider));
      if (mounted) Navigator.pop(context);
    } on Object {
      _saving = false;
      showToast(s.saveFailed);
    }
  }

  Future<void> _save() => _write((ledger) async {
    final amount = Money.tryParse(_amount.text) ?? Money.zero;
    final opening = _owed ? -amount : amount;
    final name = _name.text.trim();
    if (widget.wallet case final w?) {
      await ledger.changeWallet(
        w.id,
        name: name.isEmpty ? null : name,
        type: _type,
        opening: opening,
      );
    } else {
      await ledger.addWallet(name: name, type: _type, opening: opening);
    }
  });

  Future<void> _setHidden(bool hidden) => _write(
    (ledger) => ledger.changeWallet(widget.wallet!.id, hidden: hidden),
  );

  /// Closes first: what comes next may be another panel.
  void _remove(String id) {
    final wallet = (ref.read(allWalletsProvider).value ?? const <Wallet>[])
        .where((w) => w.id == id)
        .firstOrNull;
    if (wallet == null) return;
    final navigator = Navigator.of(context);
    final ledger = ref.read(ledgerProvider);
    navigator.pop();
    removeWallet(navigator.context, ledger, wallet);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final wallet = widget.wallet;
    final used = {
      for (final w in ref.watch(allWalletsProvider).value ?? const <Wallet>[])
        w.row.name,
    };
    final label = context.type.bodySmall;
    return Column(
      children: [
        PanelHeader(
          title: wallet == null ? s.newWallet : s.editWallet,
          onClose: () => Navigator.pop(context),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: Space.s),
            children: [
              if (wallet == null) ...[
                ChipLine(
                  children: [
                    for (final (name, type) in _ready)
                      if (!used.contains(name))
                        ChoiceTile(
                          picture: walletPicture(type),
                          label: name,
                          selected: _name.text == name,
                          onTap: () => setState(() {
                            _name.text = name;
                            _type = type;
                          }),
                        ),
                  ],
                ),
                const SizedBox(height: Space.m),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.m),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.walletName, style: label),
                    const SizedBox(height: Space.xs),
                    TextField(
                      controller: _name,
                      maxLength: 40,
                      textCapitalization: TextCapitalization.words,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        counterText: '',
                        // A ready-made wallet still has its translated name.
                        hintText: wallet == null ? null : s.wallet(wallet),
                      ),
                    ),
                    const SizedBox(height: Space.m),
                    Text(s.walletType, style: label),
                    const SizedBox(height: Space.xs),
                    Wrap(
                      spacing: Space.s,
                      runSpacing: Space.s,
                      children: [
                        for (final type in WalletType.values)
                          ChoiceTile(
                            picture: walletPicture(type),
                            label: s.walletTypeName(type),
                            selected: type == _type,
                            onTap: () => setState(() => _type = type),
                          ),
                      ],
                    ),
                    const SizedBox(height: Space.m),
                    Text(switch ((wallet == null, _owed)) {
                      (true, false) => s.walletBalance,
                      (true, true) => s.walletOwed,
                      (false, false) => s.walletOpening,
                      (false, true) => s.walletOpeningOwed,
                    }, style: label),
                    const SizedBox(height: Space.xs),
                    AmountField(controller: _amount),
                    // At least one wallet has to stay in use.
                    if (wallet != null &&
                        (wallet.hidden ||
                            ref.watch(walletsProvider).length > 1)) ...[
                      const SizedBox(height: Space.l),
                      ChoiceTile(
                        icon: wallet.hidden
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        label: wallet.hidden ? s.showWallet : s.hideWallet,
                        onTap: () => _setHidden(!wallet.hidden),
                      ),
                      if (!wallet.hidden)
                        Padding(
                          padding: const EdgeInsets.only(top: Space.s),
                          child: Text(s.hideWalletBody, style: label),
                        ),
                      const SizedBox(height: Space.m),
                      ChoiceTile(
                        icon: Icons.delete_outline_rounded,
                        label: s.removeWallet,
                        onTap: () => _remove(wallet.id),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        SaveBar(
          onSave: wallet?.name == null && wallet != null
              ? _save
              : _name.text.trim().isEmpty
              ? null
              : _save,
        ),
      ],
    );
  }
}

/// Save at the bottom of a panel, above the keyboard.
class SaveBar extends StatelessWidget {
  const SaveBar({super.key, required this.onSave});

  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      Space.m,
      Space.s,
      Space.m,
      MediaQuery.paddingOf(context).bottom + Space.m,
    ),
    child: BigButton(label: Strings.of(context).save, onTap: onSave),
  );
}
