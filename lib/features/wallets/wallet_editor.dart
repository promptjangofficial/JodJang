import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/marks.dart';
import '../../art/pictures.dart';
import '../../data/card_bill.dart';
import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../data/wallet_brand.dart';
import '../../data/wallet_type.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount_field.dart';
import '../../ui/chip.dart';
import '../../ui/names.dart';
import '../../ui/panel.dart';
import '../../ui/picture_grid.dart';
import '../../ui/save_bar.dart';
import '../../ui/toast.dart';
import '../repeats/repeats.dart';
import 'day_of_month.dart';
import 'manage_wallet.dart';

/// The longest name a wallet can have.
const walletNameLength = 40;

void showWalletEditor(BuildContext context, {WalletRow? wallet}) {
  showPanel<void>(context, (_) => WalletEditor(wallet: wallet), maxHeight: 620);
}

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
  late WalletBrand? _brand = widget.wallet?.brand;

  /// Whether the bank, app or type is being picked, which comes first for a
  /// new wallet. The form follows.
  late bool _picking = widget.wallet == null;
  bool _picked = false;

  /// Whether the user said what type it is. A bank picked later keeps it.
  late bool _typeSaid = widget.wallet != null;

  void _pick(WalletType type, [WalletBrand? brand]) => setState(() {
    // A name the user typed stays.
    final name = _name.text.trim();
    if (widget.wallet == null && (name.isEmpty || name == _brand?.title)) {
      _name.text = brand?.title ?? '';
    }
    // An account of a bank can also be a card or savings.
    if (!_typeSaid || brand == null) _type = type;
    if (brand == null) _typeSaid = true;
    _brand = brand;
    _picking = false;
    _picked = true;
  });

  /// A starting balance can be below zero without the wallet being a card.
  late final bool _wasNegative = (widget.wallet?.opening ?? 0) < 0;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _limit.dispose();
    super.dispose();
  }

  late final _limit = TextEditingController(
    text: switch (widget.wallet?.creditLimit) {
      null => '',
      final limit => Money(limit).digits,
    },
  );
  late int? _statementDay = widget.wallet?.statementDay;
  late int? _dueDay = widget.wallet?.dueDay;
  late int? _remind = _hasDays ? widget.wallet?.remindDays : 3;

  bool get _hasDays => _statementDay != null && _dueDay != null;

  CardTerms get _terms {
    if (_type != WalletType.credit) return noTerms;
    final limit = Money.tryParse(_limit.text) ?? Money.zero;
    return (
      limit: limit.isZero ? null : limit,
      statementDay: _statementDay,
      dueDay: _dueDay,
      remindDays: _hasDays ? _remind : null,
    );
  }

  bool _saving = false;

  bool get _owed =>
      _type == WalletType.credit ||
      (_wasNegative && widget.wallet?.type == _type);

  /// Writes once, however often the button is tapped, then closes.
  Future<void> _write(
    Future<void> Function(Ledger ledger) work, {
    bool ask = false,
  }) async {
    if (_saving) return;
    _saving = true;
    final s = Strings.of(context);
    try {
      await work(ref.read(ledgerProvider));
      // Asked while the panel is still there, so it is clear what it is for.
      if (ask && mounted) await askForReminders(context, ref);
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
        brand: Value(_brand),
        opening: opening,
        terms: _terms,
      );
    } else {
      await ledger.addWallet(
        name: name,
        type: _type,
        brand: _brand,
        opening: opening,
        terms: _terms,
      );
    }
  }, ask: _terms.remindDays != null);

  Future<void> _setHidden(bool hidden) => _write(
    (ledger) => ledger.setWalletHidden(widget.wallet!.id, hidden: hidden),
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

  /// Banks, apps and everything else money can be in.
  Widget _picker(Strings s) {
    // Back to the form, once there is one.
    final back = widget.wallet != null || _picked;
    void close() =>
        back ? setState(() => _picking = false) : Navigator.pop(context);
    Widget title(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, Space.s),
      child: Text(text, style: context.type.titleMedium),
    );
    final chosen = back && _brand == null ? _type : null;
    return PopScope(
      canPop: !back,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) close();
      },
      child: Column(
        children: [
          PanelHeader(
            title: widget.wallet == null ? s.newWallet : s.changeIcon,
            closeIcon: back ? Icons.arrow_back_rounded : Icons.close_rounded,
            onClose: close,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: Space.l),
              children: [
                title(s.brandsTitle),
                PictureGrid(
                  children: [
                    for (final brand in WalletBrand.values)
                      PictureChoice(
                        picture: markOf(brand),
                        label: brand.title,
                        selected: brand == _brand,
                        onTap: () => _pick(brand.type, brand),
                      ),
                  ],
                ),
                title(s.otherWallets),
                PictureGrid(
                  children: [
                    for (final type in WalletType.values)
                      PictureChoice(
                        picture: walletTypePicture(type),
                        label: s.walletTypeName(type),
                        selected: type == chosen,
                        onTap: () => _pick(type),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final wallet = widget.wallet;
    if (_picking) return _picker(s);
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
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.m),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Art(
                          _brand == null
                              ? walletTypePicture(_type)
                              : markOf(_brand!),
                          size: 56,
                          tinted: true,
                        ),
                        const SizedBox(width: Space.m),
                        Flexible(
                          child: ChoiceTile(
                            icon: Icons.grid_view_rounded,
                            label: s.changeIcon,
                            onTap: () => setState(() => _picking = true),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.m),
                    Text(s.walletName, style: label),
                    const SizedBox(height: Space.xs),
                    TextField(
                      controller: _name,
                      maxLength: walletNameLength,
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
                            picture: walletTypePicture(type),
                            label: s.walletTypeName(type),
                            selected: type == _type,
                            onTap: () => setState(() {
                              _type = type;
                              _typeSaid = true;
                            }),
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
                    if (_type == WalletType.credit) ...[
                      const SizedBox(height: Space.m),
                      Text(s.creditLimit, style: label),
                      const SizedBox(height: Space.xs),
                      AmountField(controller: _limit),
                      const SizedBox(height: Space.m),
                      DayOfMonthField(
                        label: s.statementDay,
                        day: _statementDay,
                        onChanged: (day) => setState(() => _statementDay = day),
                      ),
                      const SizedBox(height: Space.m),
                      DayOfMonthField(
                        label: s.dueDay,
                        day: _dueDay,
                        onChanged: (day) => setState(() => _dueDay = day),
                      ),
                      const SizedBox(height: Space.s),
                      Text(s.cardDaysBody, style: label),
                    ],
                  ],
                ),
              ),
              if (_type == WalletType.credit && _hasDays) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.m,
                    Space.m,
                    Space.m,
                    Space.xs,
                  ),
                  child: Text(s.remindMe, style: label),
                ),
                RemindPicker(
                  days: _remind,
                  onChanged: (days) => setState(() => _remind = days),
                ),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.m),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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
