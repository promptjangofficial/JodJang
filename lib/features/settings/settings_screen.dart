import 'package:flutter/material.dart';

import '../../l10n/gen/strings.dart';
import '../../theme/tokens.dart';
import '../../ui/page_body.dart';
import 'settings.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.settings});

  final Settings settings;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.colors;
    return PageBody(
      title: s.navSettings,
      slivers: [
        SliverList.list(
          children: [
            Text(s.language, style: context.type.titleMedium),
            const SizedBox(height: Space.s),
            Wrap(
              spacing: Space.s,
              runSpacing: Space.s,
              children: [
                for (final (label, locale) in [
                  (s.languageSystem, null),
                  ('ไทย', const Locale('th')),
                  ('English', const Locale('en')),
                ])
                  _Choice(
                    label: label,
                    selected: settings.locale == locale,
                    onTap: () => settings.locale = locale,
                  ),
              ],
            ),
            const SizedBox(height: Space.l),
            MergeSemantics(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.fullEffects, style: context.type.titleMedium),
                        Text(s.fullEffectsBody, style: context.type.bodySmall),
                      ],
                    ),
                  ),
                  const SizedBox(width: Space.m),
                  Switch(
                    value: settings.fullEffects,
                    onChanged: (v) => settings.fullEffects = v,
                    activeThumbColor: c.ground,
                    activeTrackColor: c.light,
                    inactiveThumbColor: c.textSoft,
                    inactiveTrackColor: c.slab,
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      selected: selected,
      button: true,
      child: AnimatedContainer(
        duration: Motion.quick,
        decoration: BoxDecoration(
          color: selected ? c.light : c.raised,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.m),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(
                    label,
                    style: context.type.labelLarge!.copyWith(
                      color: selected ? c.ground : c.text,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
