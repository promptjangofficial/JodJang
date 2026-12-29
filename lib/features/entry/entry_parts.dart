import 'package:flutter/material.dart';

import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../theme/tokens.dart';
import '../../ui/chip.dart';
import '../../ui/effects.dart';
import '../../ui/names.dart';
import '../../ui/picture_grid.dart';
import '../../ui/press.dart';
import '../wallets/wallet_editor.dart';

/// The time of an entry, or only a clock while that is simply now.
class TimeButton extends StatelessWidget {
  const TimeButton({super.key, required this.at, required this.onTap});

  /// Null for now.
  final DateTime? at;
  final VoidCallback onTap;

  static const double _edge = 14;
  static const double _size = 44;

  static TextStyle _style(BuildContext context) => context.type.labelLarge!;

  /// How much room it takes.
  static double width(BuildContext context, DateTime? at) => at == null
      ? _size
      : 2 * _edge + textWidth(context, Strings.of(context).clock(at));

  /// How wide [text] is on a chip.
  static double textWidth(BuildContext context, String text) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: _style(context)),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.colors;
    final time = switch (at) {
      final at? => s.clock(at),
      null => null,
    };
    return Tooltip(
      message: s.entryTime,
      excludeFromSemantics: true,
      child: Press(
        label: time == null ? s.entryTime : '${s.entryTime} $time',
        style: PressStyle.wave,
        color: c.surface,
        radius: 22,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: _size, minHeight: _size),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: time == null
                ? Icon(Icons.schedule_rounded, size: 20, color: c.text)
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _edge),
                    child: Text(time, maxLines: 1, style: _style(context)),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Asks for a time of day, always from 0 to 24 as on slips.
Future<TimeOfDay?> pickTime(BuildContext context, DateTime shown) =>
    showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(shown),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );

/// The wallets to show as chosen: what the user picked as far as it is there,
/// else [otherwise], else the first ones. Never the same one twice.
({String? from, String? to}) pickWallets(
  List<Wallet> wallets, {
  String? from,
  String? to,
  String? otherwise,
}) {
  if (wallets.isEmpty) return (from: null, to: null);
  final ids = [for (final w in wallets) w.id];
  final first = ids.contains(from)
      ? from!
      : ids.contains(otherwise)
      ? otherwise!
      : ids.first;
  return (
    from: first,
    to: to != first && ids.contains(to)
        ? to
        : ids.where((id) => id != first).firstOrNull,
  );
}

/// One line of wallets, or two for a transfer.
class WalletPicker extends StatelessWidget {
  const WalletPicker({
    super.key,
    required this.wallets,
    required this.transfer,
    required this.from,
    required this.to,
    required this.onFrom,
    required this.onTo,
  });

  final List<Wallet> wallets;
  final bool transfer;
  final String? from;
  final String? to;
  final ValueChanged<String> onFrom;
  final ValueChanged<String> onTo;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    Widget line(String? chosen, ValueChanged<String> onChosen) => ChipLine(
      children: [
        for (final w in wallets)
          ChoiceTile(
            picture: walletPicture(w.row),
            label: s.wallet(w.row),
            selected: w.id == chosen,
            onTap: () => onChosen(w.id),
          ),
        ChoiceTile(
          icon: Icons.add_rounded,
          label: wallets.length < 3 ? s.addWallet : '',
          onTap: () => showWalletEditor(context),
        ),
      ],
    );
    if (!transfer) return line(from, onFrom);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Label(s.fromWallet),
        line(from, onFrom),
        _Label(s.toWallet),
        if (wallets.length < 2)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.s),
            child: Text(
              s.needTwoWallets,
              style: context.type.bodyMedium!.copyWith(
                color: context.colors.textSoft,
              ),
            ),
          ),
        line(to, onTo),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, Space.s),
    child: Text(text, style: context.type.bodySmall),
  );
}

/// Expense, income or transfer, in one groove with a sliding marker.
class KindSwitch extends StatelessWidget {
  const KindSwitch({super.key, required this.kind, required this.onChanged});

  final EntryKind kind;
  final ValueChanged<EntryKind> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = Strings.of(context);
    const all = [EntryKind.expense, EntryKind.income, EntryKind.transfer];
    return Container(
      height: 46,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(23),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: Effects.span(context, Motion.move),
            curve: Motion.curve,
            alignment: Alignment(-1 + all.indexOf(kind).toDouble(), 0),
            child: FractionallySizedBox(
              widthFactor: 1 / all.length,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: switch (kind) {
                    EntryKind.expense => Dye.coral,
                    EntryKind.income => Dye.sky,
                    _ => Dye.yellow,
                  },
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          Row(
            children: [
              for (final k in all)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: k == kind,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(k),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            s.kind(k),
                            style: context.type.labelLarge!.copyWith(
                              color: k == kind ? Dye.navy : c.textSoft,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The categories of one kind, as pictures with a name.
class CategoryGrid extends StatelessWidget {
  const CategoryGrid({
    super.key,
    required this.categories,
    required this.current,
    required this.chosen,
    required this.onChosen,
  });

  final List<CategoryRow> categories;

  /// The category the entry already has, which may be hidden by now.
  final CategoryRow? current;
  final String? chosen;
  final ValueChanged<String> onChosen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final all = [
      ...categories,
      if (current case final current?
          when current.hidden && current.id == chosen)
        current,
    ];
    return PictureGrid(
      children: [
        for (final category in all)
          PictureChoice(
            picture: category.icon,
            label: s.category(category),
            selected: category.id == chosen,
            onTap: () => onChosen(category.id),
          ),
      ],
    );
  }
}
