import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/wallet_type.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/chip.dart';
import '../../ui/names.dart';
import '../../ui/panel.dart';
import '../../ui/toast.dart';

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

  bool get _owed =>
      _type == WalletType.credit ||
      (_wasNegative && widget.wallet?.type == _type);

  Future<void> _save() async {
    final s = Strings.of(context);
    final navigator = Navigator.of(context);
    final ledger = ref.read(ledgerProvider);
    final amount = Money.tryParse(_amount.text) ?? Money.zero;
    final opening = _owed ? -amount : amount;
    final name = _name.text.trim();
    try {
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
    } on Object {
      showToast(s.saveFailed);
      return;
    }
    navigator.pop();
  }

  Future<void> _setHidden(bool hidden) async {
    final navigator = Navigator.of(context);
    await ref
        .read(ledgerProvider)
        .changeWallet(widget.wallet!.id, hidden: hidden);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final wallet = widget.wallet;
    final used = {
      for (final w in ref.watch(allWalletsProvider).value ?? const [])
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
                          icon: walletIcon(type),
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
                            icon: walletIcon(type),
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
                    TextField(
                      controller: _amount,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        TextInputFormatter.withFunction(
                          (old, next) =>
                              Money.tryParse(next.text) == null ? old : next,
                        ),
                      ],
                      decoration: const InputDecoration(
                        prefixText: '฿ ',
                        hintText: '0',
                      ),
                    ),
                    if (wallet != null) ...[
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
    child: SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onSave,
        child: Text(Strings.of(context).save),
      ),
    ),
  );
}
