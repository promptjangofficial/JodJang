import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../money/money.dart';

/// Takes an amount typed on the keyboard of the device, and nothing else.
class AmountField extends StatelessWidget {
  const AmountField({
    super.key,
    required this.controller,
    this.onChanged,
    this.onDone,
    this.hint = '0',
    this.autofocus = false,
  });

  final TextEditingController controller;
  final ValueChanged<String>? onChanged;

  /// Instead of closing the keyboard.
  final VoidCallback? onDone;
  final String hint;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    autofocus: autofocus,
    onChanged: onChanged,
    onEditingComplete: onDone,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [
      TextInputFormatter.withFunction(
        (old, next) => Money.tryParse(next.text) == null ? old : next,
      ),
    ],
    decoration: InputDecoration(prefixText: '฿ ', hintText: hint),
  );
}
