import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/gen/strings.dart';
import '../../theme/tokens.dart';
import 'amount_input.dart';

/// Digits, plus and minus, and save under the thumb. Quicker than the system
/// keyboard, and it never covers the form.
class Keypad extends StatelessWidget {
  const Keypad({
    super.key,
    required this.onKey,
    required this.onBack,
    required this.onClear,
    required this.onSave,
    required this.keyHeight,
  });

  final ValueChanged<String> onKey;
  final VoidCallback onBack;
  final VoidCallback onClear;

  /// Null while there is nothing to save.
  final VoidCallback? onSave;
  final double keyHeight;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.colors;
    Widget key(String k) => _Key(
      height: keyHeight,
      onTap: () => onKey(k),
      child: Text(
        k,
        textScaler: TextScaler.noScaling,
        style: context.type.headlineMedium!.copyWith(
          height: 1,
          color: k == AmountInput.plus || k == AmountInput.minus
              ? c.textSoft
              : null,
        ),
      ),
    );
    final rows = [
      [
        key('1'),
        key('2'),
        key('3'),
        _Key(
          height: keyHeight,
          label: s.erase,
          onTap: onBack,
          onLongPress: onClear,
          child: Icon(Icons.backspace_outlined, color: c.textSoft, size: 22),
        ),
      ],
      [key('4'), key('5'), key('6'), key(AmountInput.plus)],
      [key('7'), key('8'), key('9'), key(AmountInput.minus)],
      [
        key('.'),
        key('0'),
        key('00'),
        _Key(
          height: keyHeight,
          label: s.save,
          color: onSave == null ? c.raised : c.light,
          onTap: onSave,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.xs),
              child: Text(
                s.save,
                style: context.type.titleMedium!.copyWith(
                  color: onSave == null ? c.textSoft : c.ground,
                ),
              ),
            ),
          ),
        ),
      ],
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final row in rows)
            Row(children: [for (final k in row) Expanded(child: k)]),
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({
    required this.height,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.color,
    this.label,
  });

  final double height;
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? color;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shape = BorderRadius.circular(16);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: label != null,
      onTap: onTap,
      child: Container(
        height: height - 6,
        margin: const EdgeInsets.all(3),
        child: Material(
          color: color ?? c.light.withValues(alpha: 0.05),
          borderRadius: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTapDown: onTap == null
                ? null
                : (_) => HapticFeedback.selectionClick(),
            onTap: onTap,
            onLongPress: onLongPress,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}
