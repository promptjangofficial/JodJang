import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/strings.dart';
import '../../theme/tokens.dart';
import '../../ui/card.dart';
import '../../ui/chip.dart';
import '../../ui/switch_card.dart';
import '../../ui/toast.dart';
import '../lock/device_lock.dart';
import '../lock/lock.dart';
import 'settings.dart';

// Choices that both the settings and the setup of the first start show.

class LanguageCard extends ConsumerWidget {
  const LanguageCard({super.key, this.asDevice = true});

  /// Offers to follow the device. Without it, the language in use is marked.
  final bool asDevice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final saved = ref.watch(settingsProvider.select((s) => s.locale));
    final now = asDevice
        ? saved
        : Locale(Localizations.localeOf(context).languageCode);
    return FlatCard(
      title: s.language,
      child: Wrap(
        spacing: Space.s,
        runSpacing: Space.s,
        children: [
          for (final (label, locale) in [
            if (asDevice) (s.languageSystem, null),
            ('ไทย', const Locale('th')),
            ('English', const Locale('en')),
          ])
            ChoiceTile(
              label: label,
              color: context.colors.bg,
              selected: now == locale,
              onTap: () =>
                  ref.read(settingsProvider.notifier).setLocale(locale),
            ),
        ],
      ),
    );
  }
}

class ThemeCard extends ConsumerWidget {
  const ThemeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final now = ref.watch(settingsProvider.select((s) => s.theme));
    return FlatCard(
      title: s.theme,
      child: Wrap(
        spacing: Space.s,
        runSpacing: Space.s,
        children: [
          for (final (label, icon, mode) in [
            (s.themeSystem, Icons.brightness_auto_rounded, ThemeMode.system),
            (s.themeLight, Icons.light_mode_outlined, ThemeMode.light),
            (s.themeDark, Icons.dark_mode_outlined, ThemeMode.dark),
          ])
            ChoiceTile(
              label: label,
              icon: icon,
              color: context.colors.bg,
              selected: now == mode,
              onTap: () => ref.read(settingsProvider.notifier).setTheme(mode),
            ),
        ],
      ),
    );
  }
}

class LockCard extends ConsumerWidget {
  const LockCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    return SwitchCard(
      title: s.appLock,
      body: s.appLockBody,
      on: ref.watch(settingsProvider.select((s) => s.lock)),
      onChanged: (on) async {
        final answer = await ref
            .read(lockProvider.notifier)
            .turn(on: on, title: on ? s.lockOnTitle : s.lockOffTitle);
        if (on && answer == LockAnswer.none) showToast(s.noScreenLock);
      },
    );
  }
}
