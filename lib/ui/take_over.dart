import 'package:flutter/material.dart';

import '../l10n/gen/strings.dart';
import '../theme/tokens.dart';
import 'chip.dart';
import 'panel.dart';
import 'save_bar.dart';

/// Asks what takes over the entries of something that is to be deleted, or
/// offers to hide it instead.
class TakeOver extends StatelessWidget {
  const TakeOver({
    super.key,
    required this.title,
    required this.question,
    required this.choices,
    required this.notes,
    required this.hide,
    required this.onHide,
    required this.onMove,
  });

  final String title;
  final String question;
  final List<ChoiceTile> choices;

  /// What will happen.
  final List<String> notes;

  final String hide;

  /// Null when it is hidden already.
  final VoidCallback? onHide;

  /// Null until something is chosen.
  final VoidCallback? onMove;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final body = context.type.bodyMedium;
    return Column(
      children: [
        PanelHeader(title: title, onClose: () => Navigator.pop(context)),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(Space.m),
            children: [
              Text(question, style: body),
              const SizedBox(height: Space.m),
              Wrap(spacing: Space.s, runSpacing: Space.s, children: choices),
              for (final (i, note) in notes.indexed)
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? Space.m : Space.s),
                  child: Text(note, style: body),
                ),
              if (onHide != null) ...[
                const SizedBox(height: Space.l),
                Text(s.hideInstead, style: context.type.bodySmall),
                const SizedBox(height: Space.s),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ChoiceTile(
                    icon: Icons.visibility_off_outlined,
                    label: hide,
                    onTap: () {
                      Navigator.pop(context);
                      onHide!();
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
        SaveBar(label: s.moveAndRemove, onSave: onMove),
      ],
    );
  }
}
