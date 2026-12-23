import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/database.dart';
import '../../l10n/gen/strings.dart';
import '../../money/entry_kind.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/card.dart';
import '../../ui/names.dart';
import '../../ui/page_list.dart';
import 'category_editor.dart';
import 'manage_category.dart';

/// The categories for expenses or income. Hidden ones come last, dimmed.
class CategoriesTab extends ConsumerWidget {
  const CategoriesTab({super.key, required this.kind});

  final EntryKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final all = [
      for (final c
          in ref.watch(allCategoriesProvider).value ?? const <CategoryRow>[])
        if (c.kind == kind) c,
    ];
    final ordered = [
      ...all.where((c) => !c.hidden),
      ...all.where((c) => c.hidden),
    ];
    final style = context.type.titleMedium!.copyWith(height: 1.2);
    Widget card(Widget mark, String label, VoidCallback onTap) => FlatCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          mark,
          const SizedBox(width: 12),
          Expanded(
            // A single word must not be broken in two, so it shrinks instead.
            child: label.contains(' ')
                ? Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: style,
                  )
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(label, style: style),
                  ),
          ),
        ],
      ),
    );
    return GridView.builder(
      padding: pageInsets(context),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 240,
        mainAxisExtent:
            48 + MediaQuery.textScalerOf(context).scale(1).clamp(1, 2) * 24,
        mainAxisSpacing: CardPage.gap,
        crossAxisSpacing: CardPage.gap,
      ),
      itemCount: ordered.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return card(
            SizedBox.square(
              dimension: 42,
              child: Icon(
                Icons.add_rounded,
                color: context.colors.coral,
                size: 30,
              ),
            ),
            s.addCategory,
            () => showCategoryEditor(context, kind: kind),
          );
        }
        final c = ordered[i - 1];
        return Opacity(
          opacity: c.hidden ? 0.45 : 1,
          child: CategoryHold(
            key: ValueKey(c.id),
            category: c,
            child: card(
              Art(c.icon, size: 42, tinted: true),
              s.category(c),
              () => showCategoryEditor(context, kind: kind, category: c),
            ),
          ),
        );
      },
    );
  }
}
