import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/strings.dart';
import '../../theme/tokens.dart';
import '../../ui/card.dart';
import '../../ui/chip.dart';
import '../../ui/page_list.dart';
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
        OnyxCard(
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
                  selected: settings.locale == locale,
                  onTap: () => change.setLocale(locale),
                ),
            ],
          ),
        ),
        OnyxCard(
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
                  activeThumbColor: c.ground,
                  activeTrackColor: c.light,
                  inactiveThumbColor: c.textSoft,
                  inactiveTrackColor: c.slab,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
