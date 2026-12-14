import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/strings.dart';
import '../../theme/tokens.dart';
import '../../ui/card.dart';
import '../../ui/chip.dart';
import '../../ui/page_list.dart';
import '../../ui/toast.dart';
import '../entry/quick_add.dart';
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
        _SwitchCard(
          title: s.appLock,
          body: s.appLockBody,
          on: settings.lock,
          onChanged: (on) => _turnLock(context, ref, on),
        ),
        _SwitchCard(
          title: s.hideAmounts,
          body: s.hideAmountsBody,
          on: settings.hideAmounts,
          onChanged: change.setHideAmounts,
        ),
        _SwitchCard(
          title: s.fullEffects,
          body: s.fullEffectsBody,
          on: settings.fullEffects,
          onChanged: change.setFullEffects,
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

/// Something that is either on or off.
class _SwitchCard extends StatelessWidget {
  const _SwitchCard({
    required this.title,
    required this.body,
    required this.on,
    required this.onChanged,
  });

  final String title;
  final String body;
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return FlatCard(
      onTap: () => onChanged(!on),
      child: MergeSemantics(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.type.titleMedium),
                  Text(body, style: context.type.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: Space.m),
            Switch(
              value: on,
              onChanged: onChanged,
              activeThumbColor: c.bg,
              activeTrackColor: c.coral,
              inactiveThumbColor: c.textSoft,
              inactiveTrackColor: c.bg,
              trackOutlineColor: WidgetStatePropertyAll(
                c.border.withValues(alpha: on ? 0 : 1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
