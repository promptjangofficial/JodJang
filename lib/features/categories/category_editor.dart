import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/chip.dart';
import '../../ui/names.dart';
import '../../ui/panel.dart';
import '../../ui/toast.dart';
import '../wallets/wallet_editor.dart';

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
        );
      } else {
        await ledger.addCategory(name: name, kind: widget.kind, icon: _icon);
      }
      if (mounted) Navigator.pop(context);
    } on Object {
      _saving = false;
      showToast(s.saveFailed);
    }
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
                maxLength: 30,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: category == null ? null : s.category(category),
                ),
              ),
              const SizedBox(height: Space.m),
              Text(s.icon, style: context.type.bodySmall),
              const SizedBox(height: Space.xs),
              Wrap(
                spacing: Space.s,
                runSpacing: Space.s,
                children: [
                  for (final MapEntry(key: key, value: icon)
                      in categoryIcons.entries)
                    Semantics(
                      button: true,
                      selected: key == _icon,
                      label: key,
                      child: Material(
                        color: key == _icon ? c.light : c.raised,
                        borderRadius: BorderRadius.circular(14),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => setState(() => _icon = key),
                          child: SizedBox.square(
                            dimension: 50,
                            child: Icon(
                              icon,
                              size: 22,
                              color: key == _icon ? c.ground : c.text,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (category != null) ...[
                const SizedBox(height: Space.l),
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
              ],
            ],
          ),
        ),
        SaveBar(onSave: named ? _write : null),
      ],
    );
  }
}
