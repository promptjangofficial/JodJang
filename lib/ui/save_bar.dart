import 'package:flutter/material.dart';

import '../l10n/gen/strings.dart';
import '../theme/tokens.dart';
import 'big_button.dart';

/// The main button at the bottom of a panel, above the keyboard.
class SaveBar extends StatelessWidget {
  const SaveBar({super.key, required this.onSave, this.label});

  final VoidCallback? onSave;

  /// Null says "Save".
  final String? label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      Space.m,
      Space.s,
      Space.m,
      MediaQuery.paddingOf(context).bottom + Space.m,
    ),
    child: BigButton(label: label ?? Strings.of(context).save, onTap: onSave),
  );
}
