import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/strings.dart';
import '../../theme/tokens.dart';
import '../../ui/card.dart';
import '../../ui/chip.dart';
import '../../ui/page_list.dart';
import 'licenses_page.dart';
import 'settings.dart';

class GeneralTab extends ConsumerWidget {
  const GeneralTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final c = context.colors;
    final settings = ref.watch(settingsProvider);
    final change = ref.read(settingsProvider.notifier);
    return CardPage(
      cards: [
        FlatCard(
          title: s.language,
          child: Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            children: [
              for (final (label, locale) in [
                (s.languageSystem, null),
                ('ไทย', const Locale('th')),
                ('English', const Locale('en')),
              ])
                ChoiceTile(
                  label: label,
                  color: c.bg,
                  selected: settings.locale == locale,
                  onTap: () => change.setLocale(locale),
                ),
            ],
          ),
        ),
        FlatCard(
          title: s.theme,
          child: Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            children: [
              for (final (label, icon, mode) in [
                (
                  s.themeSystem,
                  Icons.brightness_auto_rounded,
                  ThemeMode.system,
                ),
                (s.themeLight, Icons.light_mode_outlined, ThemeMode.light),
                (s.themeDark, Icons.dark_mode_outlined, ThemeMode.dark),
              ])
                ChoiceTile(
                  label: label,
                  icon: icon,
                  color: c.bg,
                  selected: settings.theme == mode,
                  onTap: () => change.setTheme(mode),
                ),
            ],
          ),
        ),
        FlatCard(
          onTap: () => change.setFullEffects(!settings.fullEffects),
          child: MergeSemantics(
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
                  onChanged: change.setFullEffects,
                  activeThumbColor: c.bg,
                  activeTrackColor: c.coral,
                  inactiveThumbColor: c.textSoft,
                  inactiveTrackColor: c.bg,
                  trackOutlineColor: WidgetStatePropertyAll(
                    c.border.withValues(alpha: settings.fullEffects ? 0 : 1),
                  ),
                ),
              ],
            ),
          ),
        ),
        FlatCard(
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const LicensesPage())),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s.licenses, style: context.type.titleMedium),
              Text(s.licensesBody, style: context.type.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
