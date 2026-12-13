import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'chip.dart';
import 'page_list.dart';
import 'panel.dart';

/// Opens a panel to choose one thing from. Null when it was closed without
/// choosing. [chosen] is marked as the choice so far, if there is one.
Future<({T value})?> choose<T>(
  BuildContext context,
  String title,
  List<ChoiceGroup<T>> groups, {
  required double height,
  ({T value})? chosen,
}) => showPanel<({T value})>(
  context,
  (_) => _Choices<T>(title: title, groups: groups, chosen: chosen),
  maxHeight: height,
);

/// Choices under one title.
typedef ChoiceGroup<T> = ({
  String? title,
  List<({String label, String? picture, T value})> choices,
});

/// A panel with things to choose one from. Closes with what was tapped.
class _Choices<T> extends StatelessWidget {
  const _Choices({required this.title, required this.groups, this.chosen});

  final String title;
  final List<ChoiceGroup<T>> groups;
  final ({T value})? chosen;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      PanelHeader(title: title, onClose: () => Navigator.pop(context)),
      Expanded(
        child: SingleChildScrollView(
          padding: pageInsets(context) + const EdgeInsets.only(top: Space.s),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, group) in groups.indexed) ...[
                if (group.title case final title?)
                  Padding(
                    padding: EdgeInsets.only(
                      top: i == 0 ? 0 : Space.l,
                      bottom: Space.s,
                    ),
                    child: Text(title, style: context.type.titleMedium),
                  ),
                Wrap(
                  spacing: Space.s,
                  runSpacing: Space.s,
                  children: [
                    for (final choice in group.choices)
                      ChoiceTile(
                        label: choice.label,
                        picture: choice.picture,
                        selected:
                            chosen != null && choice.value == chosen!.value,
                        onTap: () =>
                            Navigator.pop(context, (value: choice.value)),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    ],
  );
}
