import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/asset_kind.dart';
import '../../data/ledger.dart';
import '../../data/worth.dart';
import '../../l10n/gen/strings.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/amount.dart';
import '../../ui/amount_row.dart';
import '../../ui/card.dart';
import '../../ui/names.dart';
import '../../ui/page_list.dart';
import '../../ui/press.dart';
import '../../ui/toast.dart';
import '../../ui/wheel.dart';
import '../home/home_cards.dart';
import '../home/scene.dart';
import 'asset_editor.dart';

/// Pictures from `lib/art/pictures.dart`.
String assetPicture(AssetKind kind) => switch (kind) {
  AssetKind.home => 'home',
  AssetKind.vehicle => 'car',
  AssetKind.gold => 'gold',
  AssetKind.other => 'thing',
};

String _picture(WorthPart part) => switch (part) {
  WorthPart.wallets => 'wallet',
  WorthPart.hiddenWallets || WorthPart.hiddenOwed => 'hide',
  WorthPart.lent || WorthPart.borrowed => 'person',
  WorthPart.things => 'thing',
  WorthPart.cards => 'credit',
  WorthPart.overdrawn => 'wallet',
  WorthPart.plans => 'bag',
  WorthPart.loans => 'loan',
};

String _name(Strings s, WorthPart part) => switch (part) {
  WorthPart.wallets => s.wallets,
  WorthPart.hiddenWallets || WorthPart.hiddenOwed => s.worthHidden,
  WorthPart.lent => s.worthLent,
  WorthPart.things => s.worthThings,
  WorthPart.cards => s.worthCards,
  WorthPart.overdrawn => s.worthOverdrawn,
  WorthPart.plans => s.tabPlans,
  WorthPart.loans => s.tabLoans,
  WorthPart.borrowed => s.worthBorrowed,
};

/// What the user has, less what they owe, what both are made of, and the
/// things they own that are in no wallet.
class WorthTab extends ConsumerWidget {
  const WorthTab({super.key, required this.onPart});

  /// Goes to where a part is listed. The things are listed here.
  final ValueChanged<WorthPart> onPart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final worth = ref.watch(worthProvider);
    if (worth == null) return const SizedBox.shrink();
    Widget? side(String title, {required bool owed}) {
      final parts = [
        for (final e in worth.parts.entries)
          if (e.key.isOwed == owed) e,
      ];
      if (parts.isEmpty) return null;
      return FlatCard(
        title: title,
        child: Column(
          children: [
            for (final MapEntry(key: part, value: sum) in parts)
              _PartRow(
                key: ValueKey(part),
                onTap: part == WorthPart.things ? null : () => onPart(part),
                child: AmountRow(
                  mark: Art(_picture(part), size: 42, tinted: true),
                  title: _name(s, part),
                  amount: Amount(sum),
                ),
              ),
          ],
        ),
      );
    }

    return CardPage(
      wide: [
        FlatCard(
          title: s.worth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WorthSummary(worth, big: true),
              const SizedBox(height: 12),
              Text(s.worthBody, style: context.type.bodySmall),
            ],
          ),
        ),
      ],
      cards: [
        ?side(s.worthHave, owed: false),
        ?side(s.worthOwe, owed: true),
        for (final a in ref.watch(assetsProvider).value ?? const <Asset>[])
          _AssetHold(key: ValueKey(a.id), asset: a),
        AddCard(
          label: s.addAsset,
          detail: s.assetsBody,
          onTap: () => showAssetEditor(context),
        ),
      ],
    );
  }
}

class _PartRow extends StatelessWidget {
  const _PartRow({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => onTap == null
      ? child
      : Press(
          onTap: onTap,
          style: PressStyle.marks,
          radius: Corner.s,
          child: child,
        );
}

/// Net worth with the two sides of it, and how they compare.
class WorthSummary extends StatelessWidget {
  const WorthSummary(this.worth, {super.key, this.big = false});

  final Worth worth;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final share = worth.have.isZero
        ? null
        : worth.owe.satang / worth.have.satang;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: CountedAmount(
            worth.net,
            style: big
                ? context.type.displayLarge
                : context.type.headlineMedium,
          ),
        ),
        const SizedBox(height: Space.s),
        Row(
          // One may have shrunk to fit.
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Figure(label: s.worthHave, money: worth.have),
            ),
            const SizedBox(width: Space.m),
            Expanded(
              child: Figure(label: s.worthOwe, money: worth.owe),
            ),
          ],
        ),
        if (share != null && !worth.owe.isZero) ...[
          const SizedBox(height: 12),
          ProgressLine(share, color: Dye.sky),
          const SizedBox(height: 6),
          Text(s.worthShare(s.percent(share)), style: context.type.bodySmall),
        ],
      ],
    );
  }
}

/// On the home page, once there is more to it than the wallets.
class WorthCard extends ConsumerWidget {
  const WorthCard({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final worth = ref.watch(worthProvider);
    if (worth == null) return const SizedBox.shrink();
    return FlatCard(
      title: Strings.of(context).worth,
      onTap: onTap,
      child: WorthSummary(worth),
    );
  }
}

/// Something the user owns. Holding it opens a wheel.
class _AssetHold extends ConsumerWidget {
  const _AssetHold({super.key, required this.asset});

  final Asset asset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final picture = assetPicture(asset.row.kind);
    return WheelHold(
      title: asset.row.name,
      picture: picture,
      actions: [
        WheelAction(
          picture: 'edit',
          label: s.editItem,
          onChosen: () => showAssetEditor(context, asset: asset),
        ),
        WheelAction(
          picture: 'bin',
          label: s.delete,
          onChosen: () => removeAsset(context, ref, asset),
        ),
      ],
      child: FlatCard(
        onTap: () => showAssetEditor(context, asset: asset),
        child: AmountRow(
          mark: Art(picture, size: 42, tinted: true),
          title: asset.row.name,
          detail: s.assetValued(
            s.dateName(asset.valuedDay, ref.watch(todayProvider)),
          ),
          amount: Amount(asset.value),
        ),
      ),
    );
  }
}

/// Deletes something the user owns, with a way back. False when that could
/// not be saved.
Future<bool> removeAsset(
  BuildContext context,
  WidgetRef ref,
  Asset asset,
) async {
  final s = Strings.of(context);
  final ledger = ref.read(ledgerProvider);
  try {
    await ledger.deleteAsset(asset.id);
  } on Object {
    showToast(s.saveFailed);
    return false;
  }
  showToast(
    s.assetRemoved,
    action: s.undo,
    onAction: () => ledger.restoreAsset(asset.id),
  );
  return true;
}
