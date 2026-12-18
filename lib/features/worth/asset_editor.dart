import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/asset_kind.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/money.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount_field.dart';
import '../../ui/chip.dart';
import '../../ui/panel.dart';
import '../../ui/save_bar.dart';
import '../../ui/toast.dart';
import 'worth.dart';

/// Adds something the user owns, or changes [asset].
Future<void> showAssetEditor(BuildContext context, {Asset? asset}) =>
    showPanel<void>(context, (_) => AssetEditor(asset: asset));

class AssetEditor extends ConsumerStatefulWidget {
  const AssetEditor({super.key, this.asset});

  final Asset? asset;

  @override
  ConsumerState<AssetEditor> createState() => _AssetEditorState();
}

class _AssetEditorState extends ConsumerState<AssetEditor> {
  late AssetKind _kind = widget.asset?.row.kind ?? AssetKind.home;
  late final _name = TextEditingController(text: widget.asset?.row.name);
  late final _value = TextEditingController(
    text: widget.asset?.value.digits.replaceAll(',', ''),
  );
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _value.dispose();
    super.dispose();
  }

  Money get _valueNow => Money.tryParse(_value.text) ?? Money.zero;

  bool get _ready => _name.text.trim().isNotEmpty && !_valueNow.isZero;

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
    final s = Strings.of(context);
    final ledger = ref.read(ledgerProvider);
    try {
      if (widget.asset case final old?) {
        await ledger.changeAsset(
          old.row,
          _name.text,
          kind: _kind,
          value: _valueNow,
        );
      } else {
        await ledger.addAsset(_name.text, kind: _kind, value: _valueNow);
      }
      if (mounted) Navigator.pop(context);
    } on Object {
      _saving = false;
      showToast(s.saveFailed);
    }
  }

  Future<void> _remove(Asset asset) async {
    if (_saving) return;
    _saving = true;
    final gone = await removeAsset(context, ref, asset);
    if (!gone) {
      _saving = false;
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final soft = context.type.bodySmall;
    final old = widget.asset;
    Widget inset(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.m),
      child: child,
    );
    return Column(
      children: [
        PanelHeader(
          title: old == null ? s.newAsset : s.editAsset,
          onClose: () => Navigator.pop(context),
          actions: [
            if (old != null)
              RoundButton(
                label: s.delete,
                onTap: () => _remove(old),
                icon: Icons.delete_outline_rounded,
              ),
          ],
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: Space.m),
            children: [
              ChipLine(
                children: [
                  for (final (kind, name) in [
                    (AssetKind.home, s.assetHome),
                    (AssetKind.vehicle, s.assetVehicle),
                    (AssetKind.gold, s.assetGold),
                    (AssetKind.other, s.assetOther),
                  ])
                    ChoiceTile(
                      picture: assetPicture(kind),
                      label: name,
                      selected: kind == _kind,
                      onTap: () => setState(() => _kind = kind),
                    ),
                ],
              ),
              const SizedBox(height: Space.m),
              inset(Text(s.assetName, style: soft)),
              const SizedBox(height: Space.xs),
              inset(
                TextField(
                  controller: _name,
                  autofocus: old == null,
                  maxLength: 100,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(counterText: ''),
                ),
              ),
              const SizedBox(height: Space.m),
              inset(Text(s.assetValue, style: soft)),
              const SizedBox(height: Space.xs),
              inset(
                AmountField(
                  controller: _value,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(height: Space.xs),
              inset(Text(s.assetNote, style: soft)),
            ],
          ),
        ),
        SaveBar(onSave: _ready ? _save : null),
      ],
    );
  }
}
