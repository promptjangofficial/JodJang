import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount_field.dart';
import '../../ui/panel.dart';
import '../../ui/toast.dart';
import '../wallets/wallet_editor.dart';
import 'list.dart';

/// The longest text one thing on the list can have.
const itemLength = 500;

void showItemEditor(BuildContext context, ItemRow item) =>
    showPanel<void>(context, (_) => ItemEditor(item), maxHeight: 420);

class ItemEditor extends ConsumerStatefulWidget {
  const ItemEditor(this.item, {super.key});

  final ItemRow item;

  @override
  ConsumerState<ItemEditor> createState() => _ItemEditorState();
}

class _ItemEditorState extends ConsumerState<ItemEditor> {
  late final _name = TextEditingController(text: widget.item.name);
  late final _price = TextEditingController(
    text: switch (widget.item.price) {
      final price? => Money(price).digits,
      null => null,
    },
  );
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
    final s = Strings.of(context);
    final price = Money.tryParse(_price.text) ?? Money.zero;
    try {
      await ref
          .read(ledgerProvider)
          .changeItem(
            widget.item.id,
            _name.text,
            price: price.isZero ? null : price,
          );
      if (mounted) Navigator.pop(context);
    } on Object {
      _saving = false;
      showToast(s.saveFailed);
    }
  }

  Future<void> _remove() async {
    if (_saving) return;
    _saving = true;
    final gone = await removeItems(context, ref, [widget.item]);
    _saving = false;
    if (gone && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final soft = context.type.bodySmall;
    return Column(
      children: [
        PanelHeader(
          title: s.editItem,
          onClose: () => Navigator.pop(context),
          actions: [
            RoundButton(
              label: s.delete,
              onTap: _remove,
              icon: Icons.delete_outline_rounded,
            ),
          ],
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(Space.m),
            children: [
              Text(s.itemName, style: soft),
              const SizedBox(height: Space.xs),
              TextField(
                controller: _name,
                maxLength: itemLength,
                minLines: 1,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(counterText: ''),
              ),
              const SizedBox(height: Space.m),
              Text(s.price, style: soft),
              const SizedBox(height: Space.xs),
              AmountField(controller: _price),
            ],
          ),
        ),
        SaveBar(onSave: _name.text.trim().isEmpty ? null : _save),
      ],
    );
  }
}
