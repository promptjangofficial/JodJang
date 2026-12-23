import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/database.dart';
import '../../data/tax_kind.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/chip.dart';
import '../../ui/choose.dart';
import '../../ui/names.dart';
import '../../ui/panel.dart';
import '../../ui/press.dart';
import '../../ui/save_bar.dart';
import '../../ui/toast.dart';
import '../tax/tax_editor.dart';
import 'manage_category.dart';

/// The longest name a category can have.
const categoryNameLength = 30;

void showCategoryEditor(
  BuildContext context, {
  required EntryKind kind,
  CategoryRow? category,
}) {
  showPanel<void>(
    context,
    (_) => CategoryEditor(kind: kind, category: category),
    maxHeight: 620,
  );
}

class CategoryEditor extends ConsumerStatefulWidget {
  const CategoryEditor({super.key, required this.kind, this.category});

  final EntryKind kind;

  /// Null makes a new one.
  final CategoryRow? category;

  @override
  ConsumerState<CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends ConsumerState<CategoryEditor> {
  late final _name = TextEditingController(text: widget.category?.name);
  late String _icon = widget.category?.icon ?? 'star';
  late TaxKind? _tax = widget.category?.tax;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool _saving = false;

  /// Writes once, however often the button is tapped, then closes.
  Future<void> _write({bool? hidden}) async {
    if (_saving) return;
    _saving = true;
    final s = Strings.of(context);
    final ledger = ref.read(ledgerProvider);
    final name = _name.text.trim();
    try {
      if (widget.category case final c?) {
        await ledger.changeCategory(
          c.id,
          name: name.isEmpty ? null : name,
          icon: _icon,
          hidden: hidden,
          tax: (kind: _tax),
        );
      } else {
        await ledger.addCategory(
          name: name,
          kind: widget.kind,
          icon: _icon,
          tax: _tax,
        );
      }
      if (mounted) Navigator.pop(context);
    } on Object {
      _saving = false;
      showToast(s.saveFailed);
    }
  }

  Future<void> _chooseTax(Strings s) async {
    final income = widget.kind == EntryKind.income;
    final picked = await choose<TaxKind?>(
      context,
      s.taxCategory,
      [
        (
          title: null,
          choices: [(label: s.taxNone, picture: null, value: null)],
        ),
        ...taxChoices(
          s,
          year: ref.read(todayProvider).date.year,
          incomes: income,
          deductions: !income,
        ),
      ],
      height: 760,
      chosen: (value: _tax),
    );
    if (picked != null && mounted) setState(() => _tax = picked.value);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.colors;
    final category = widget.category;
    final named =
        _name.text.trim().isNotEmpty ||
        (category != null && category.name == null);
    return Column(
      children: [
        PanelHeader(
          title: category == null ? s.addCategory : s.editCategory,
          onClose: () => Navigator.pop(context),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(Space.m),
            children: [
              Text(s.categoryName, style: context.type.bodySmall),
              const SizedBox(height: Space.xs),
              TextField(
                controller: _name,
                maxLength: categoryNameLength,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: category == null ? null : s.category(category),
                ),
              ),
              const SizedBox(height: Space.m),
              Text(s.taxCategory, style: context.type.bodySmall),
              const SizedBox(height: Space.xs),
              Align(
                alignment: Alignment.centerLeft,
                child: ChoiceTile(
                  picture: _tax == null ? null : taxPicture(_tax!),
                  label: s.taxKind(_tax ?? TaxKind.none),
                  onTap: () => _chooseTax(s),
                ),
              ),
              const SizedBox(height: Space.m),
              // Above the pictures, or they would be far down.
              if (category != null) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: ChoiceTile(
                    icon: category.hidden
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    label: category.hidden ? s.showCategory : s.hideCategory,
                    onTap: () => _write(hidden: !category.hidden),
                  ),
                ),
                const SizedBox(height: Space.m),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ChoiceTile(
                    icon: Icons.delete_outline_rounded,
                    label: s.removeCategory,
                    onTap: () {
                      // Closes first: what comes next may be another panel.
                      final navigator = Navigator.of(context)..pop();
                      removeCategory(
                        navigator.context,
                        ref.read(ledgerProvider),
                        category,
                      );
                    },
                  ),
                ),
                const SizedBox(height: Space.m),
              ],
              Text(s.icon, style: context.type.bodySmall),
              for (final group in PictureGroup.values) ...[
                Padding(
                  padding: const EdgeInsets.only(top: Space.m, bottom: Space.s),
                  child: Text(
                    s.pictureGroup(group),
                    style: context.type.titleMedium,
                  ),
                ),
                Wrap(
                  spacing: Space.s,
                  runSpacing: Space.s,
                  children: [
                    for (final key in group.pictures)
                      Press(
                        label: key,
                        selected: key == _icon,
                        style: PressStyle.pop,
                        color: key == _icon ? c.coralSoft : c.surface,
                        border: key == _icon
                            ? c.coral
                            : c.coral.withValues(alpha: 0),
                        onTap: () => setState(() => _icon = key),
                        child: SizedBox.square(
                          dimension: 56,
                          child: Center(
                            child: Art(key, size: 44, tinted: true),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        SaveBar(onSave: named ? _write : null),
      ],
    );
  }
}
