import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/database.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/arrange.dart';
import '../../ui/names.dart';
import '../../ui/panel.dart';
import '../../ui/press.dart';
import '../../ui/switch_card.dart';
import '../../ui/toast.dart';

/// Opens [ArrangeCategories], beside the choice between expense and income.
class ArrangeCategoriesButton extends StatelessWidget {
  const ArrangeCategoriesButton({super.key, required this.kind});

  final EntryKind kind;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.colors;
    return Tooltip(
      message: s.arrangeCategories,
      excludeFromSemantics: true,
      child: Press(
        label: s.arrangeCategories,
        style: PressStyle.pop,
        color: c.surface,
        radius: 18,
        onTap: () =>
            showPanel<void>(context, (_) => ArrangeCategories(kind: kind)),
        child: SizedBox(
          width: 46,
          height: 36,
          child: Icon(Icons.swap_vert_rounded, size: 20, color: c.textSoft),
        ),
      ),
    );
  }
}

/// The order of the categories everywhere, and which of them are shown. Every
/// change is kept at once, there is nothing to save.
class ArrangeCategories extends ConsumerStatefulWidget {
  const ArrangeCategories({super.key, required this.kind});

  final EntryKind kind;

  @override
  ConsumerState<ArrangeCategories> createState() => _ArrangeCategoriesState();
}

class _ArrangeCategoriesState extends ConsumerState<ArrangeCategories> {
  /// The order the user just made, until the database has it too. Without it
  /// a row would jump back for a moment.
  List<String>? _order;

  List<CategoryRow> _rows() {
    final all = [
      for (final c
          in ref.watch(allCategoriesProvider).value ?? const <CategoryRow>[])
        if (c.kind == widget.kind) c,
    ];
    final order = _order;
    if (order == null) return all;
    final byId = {for (final c in all) c.id: c};
    return [
      for (final id in order) ?byId.remove(id),
      // Made meanwhile.
      ...byId.values,
    ];
  }

  Future<void> _move(List<CategoryRow> rows, int from, int to) async {
    final ids = [for (final c in rows) c.id];
    ids.insert(to, ids.removeAt(from));
    setState(() => _order = ids);
    final failed = Strings.of(context).saveFailed;
    try {
      await ref.read(ledgerProvider).arrangeCategories(widget.kind, ids);
    } on Object {
      // Not when it was dragged again meanwhile.
      if (mounted && identical(_order, ids)) setState(() => _order = null);
      showToast(failed);
    }
  }

  Future<void> _show(CategoryRow category, bool shown) async {
    final failed = Strings.of(context).saveFailed;
    try {
      await ref
          .read(ledgerProvider)
          .changeCategory(category.id, hidden: !shown);
    } on Object {
      showToast(failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final rows = _rows();
    return Column(
      children: [
        PanelHeader(
          title: s.arrangeCategories,
          onClose: () => Navigator.pop(context),
        ),
        Expanded(
          child: ArrangeList(
            header: Padding(
              padding: const EdgeInsets.only(bottom: Space.s),
              child: Text(
                s.arrangeCategoriesHint,
                style: context.type.bodySmall,
              ),
            ),
            count: rows.length,
            keyOf: (i) => rows[i].id,
            nameOf: (i) => s.category(rows[i]),
            onMove: (from, to) => _move(rows, from, to),
            rowOf: (i, handle) => SwitchCard(
              leading: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  handle,
                  Art(rows[i].icon, size: 38, tinted: true),
                  const SizedBox(width: 12),
                ],
              ),
              title: s.category(rows[i]),
              on: !rows[i].hidden,
              onChanged: (on) => _show(rows[i], on),
            ),
          ),
        ),
      ],
    );
  }
}
