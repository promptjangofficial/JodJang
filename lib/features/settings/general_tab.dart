import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/strings.dart';
import '../../theme/tokens.dart';
import '../../ui/card.dart';
import '../../ui/chip.dart';
import '../../ui/page_list.dart';
import '../../ui/switch_card.dart';
import '../../ui/toast.dart';
import '../entry/quick_add.dart';
import '../home/arrange_home.dart';
import '../lock/device_lock.dart';
import '../lock/lock.dart';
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
        SwitchCard(
          title: s.appLock,
          body: s.appLockBody,
          on: settings.lock,
          onChanged: (on) => _turnLock(context, ref, on),
        ),
        SwitchCard(
          title: s.hideAmounts,
          body: s.hideAmountsBody,
          on: settings.hideAmounts,
          onChanged: change.setHideAmounts,
        ),
        SwitchCard(
          title: s.fullEffects,
          body: s.fullEffectsBody,
          on: settings.fullEffects,
          onChanged: change.setFullEffects,
        ),
        FlatCard(
          onTap: () => showArrangeHome(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s.arrangeHome, style: context.type.titleMedium),
              Text(s.arrangeHomeBody, style: context.type.bodySmall),
            ],
          ),
        ),
        if (ref.watch(canPlaceProvider).value ?? false)
          FlatCard(
            onTap: () => _placeWidget(context, ref),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s.homeWidget, style: context.type.titleMedium),
                Text(s.homeWidgetBody, style: context.type.bodySmall),
              ],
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

  /// Some devices ask and show what happens, others do neither. Then this
  /// says that it worked, or how to do it by hand.
  Future<void> _placeWidget(BuildContext context, WidgetRef ref) async {
    final s = Strings.of(context);
    final widget = ref.read(quickAddProvider);
    final before = await widget.count();
    await widget.place();
    await Future<void>.delayed(const Duration(seconds: 1));
    final life = WidgetsBinding.instance.lifecycleState;
    if (life != null && life != AppLifecycleState.resumed) return;
    final there = await widget.count() > before;
    showToast(there ? s.homeWidgetDone : s.homeWidgetByHand);
  }

  Future<void> _turnLock(BuildContext context, WidgetRef ref, bool on) async {
    final s = Strings.of(context);
    final answer = await ref
        .read(lockProvider.notifier)
        .turn(on: on, title: on ? s.lockOnTitle : s.lockOffTitle);
    if (on && answer == LockAnswer.none) showToast(s.noScreenLock);
  }
}
