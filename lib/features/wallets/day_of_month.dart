import 'package:flutter/material.dart';

import '../../l10n/gen/strings.dart';
import '../../theme/tokens.dart';
import '../../ui/chip.dart';
import '../../ui/press.dart';

/// Picks a day that comes back every month. The days open below it, so that
/// no second panel is needed.
class DayOfMonthField extends StatefulWidget {
  const DayOfMonthField({
    super.key,
    required this.label,
    required this.day,
    required this.onChanged,
  });

  final String label;
  final int? day;

  /// Null when the chosen day is tapped again.
  final ValueChanged<int?> onChanged;

  @override
  State<DayOfMonthField> createState() => _DayOfMonthFieldState();
}

class _DayOfMonthFieldState extends State<DayOfMonthField> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: context.type.bodySmall),
        const SizedBox(height: Space.xs),
        ChoiceTile(
          icon: Icons.calendar_today_rounded,
          label: switch (widget.day) {
            null => s.chooseDay,
            31 => s.lastDay,
            final day => s.dayOfMonth(day),
          },
          onTap: () => setState(() => _open = !_open),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.only(top: Space.s),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: GridView.count(
                crossAxisCount: 7,
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                children: [
                  for (var day = 1; day <= 31; day++)
                    Press(
                      style: PressStyle.wave,
                      selected: day == widget.day,
                      label: day == 31 ? s.lastDay : s.dayOfMonth(day),
                      color: day == widget.day ? c.main : c.surface,
                      radius: Corner.s,
                      onTap: () {
                        setState(() => _open = false);
                        widget.onChanged(day == widget.day ? null : day);
                      },
                      child: Center(
                        child: Text(
                          '$day',
                          textScaler: MediaQuery.textScalerOf(context)
                              .clamp(maxScaleFactor: 1.3),
                          style: context.type.labelLarge!.copyWith(
                            color: day == widget.day
                                ? AppColors.night.text
                                : c.text,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
