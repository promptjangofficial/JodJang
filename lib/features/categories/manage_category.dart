import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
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
import 'category_editor.dart';

/// Opens a wheel with everything that can be done with a category when
/// [child] is held.
class CategoryHold extends ConsumerWidget {
  const CategoryHold({super.key, required this.category, required this.child});

  final CategoryRow category;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final ledger = ref.read(ledgerProvider);
    final hidden = category.hidden;
    return WheelHold(
      title: s.category(category),
      picture: category.icon,
      actions: [
        WheelAction(
          picture: 'edit',
          label: s.editItem,
          onChosen: () => showCategoryEditor(
            context,
            kind: category.kind,
            category: category,
          ),
        ),
        WheelAction(
          picture: 'sell',
          label: s.rename,
          onChosen: () => showRename(
            context,
            name: category.name,
            shown: s.category(category),
            longest: categoryNameLength,
            save: (name) => ledger.changeCategory(category.id, name: name),
          ),
        ),
        WheelAction(
          picture: hidden ? 'show' : 'hide',
          label: hidden ? s.show : s.hide,
          onChosen: () => setCategoryHidden(s, ledger, category, !hidden),
        ),
        WheelAction(
          picture: 'bin',
          label: s.delete,
          onChosen: () => removeCategory(context, ledger, category),
        ),
      ],
      child: child,
    );
  }
}

Future<void> setCategoryHidden(
  Strings s,
  Ledger ledger,
  CategoryRow category,
  bool hidden,
) async {
  try {
    await ledger.changeCategory(category.id, hidden: hidden);
  } on Object {
    return showToast(s.saveFailed);
  }
  showToast(
    hidden ? s.categoryHidden : s.categoryShown,
    action: s.undo,
    onAction: () => ledger.changeCategory(category.id, hidden: !hidden),
  );
}

/// Deletes a category right away when it has no entries. Otherwise it asks
/// which one takes them over.
Future<void> removeCategory(
  BuildContext context,
  Ledger ledger,
  CategoryRow category,
) async {
  final s = Strings.of(context);
  final CategoryMerge done;
  final bool budget;
  try {
    final uses = await ledger.categoryUses(category.id);
    budget = uses.budget;
    if (uses.entries > 0) {
      if (!context.mounted) return;
      await showPanel<void>(
        context,
        (_) => _MoveAndRemove(category, uses.entries, budget: budget),
        maxHeight: 640,
      );
      return;
    }
    done = await ledger.mergeCategory(category.id, null);
  } on Object {
    return showToast(s.saveFailed);
  }
  showToast(
    budget ? s.categoryAndBudgetRemoved : s.categoryRemoved,
    action: s.undo,
    onAction: () => ledger.unmergeCategory(done),
  );
}

class _MoveAndRemove extends ConsumerStatefulWidget {
  const _MoveAndRemove(this.category, this.entries, {required this.budget});

  final CategoryRow category;
  final int entries;
  final bool budget;

  @override
  ConsumerState<_MoveAndRemove> createState() => _MoveAndRemoveState();
}

class _MoveAndRemoveState extends ConsumerState<_MoveAndRemove> {
  /// Null until something is chosen. The one inside may be null as well,
  /// which is "no category".
  ({CategoryRow? category})? _into;
  bool _saving = false;

  Future<void> _move(CategoryRow? into) async {
    if (_saving) return;
    _saving = true;
    final s = Strings.of(context);
    final ledger = ref.read(ledgerProvider);
    try {
      final done = await ledger.mergeCategory(widget.category.id, into?.id);
      if (mounted) Navigator.pop(context);
      showToast(
        s.movedTo(s.category(into)),
        action: s.undo,
        onAction: () => ledger.unmergeCategory(done),
      );
    } on Object {
      _saving = false;
      showToast(s.saveFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final category = widget.category;
    final into = _into;
    ChoiceTile choice(CategoryRow? c) => ChoiceTile(
      picture: c?.icon ?? 'other',
      label: s.category(c),
      selected: into != null && into.category?.id == c?.id,
      onTap: () => setState(() => _into = (category: c)),
    );
    return TakeOver(
      title: s.removeCategory,
      question: s.removeCategoryBody(widget.entries, s.category(category)),
      choices: [
        for (final c in ref.watch(categoriesProvider(category.kind)))
          if (c.id != category.id) choice(c),
        choice(null),
      ],
      notes: [if (widget.budget) s.moveDropsBudget],
      hide: s.hideCategory,
      onHide: category.hidden
          ? null
          : () =>
                setCategoryHidden(s, ref.read(ledgerProvider), category, true),
      onMove: into == null ? null : () => _move(into.category),
    );
  }
}
