import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/strings.dart';
import '../../theme/tokens.dart';
import '../../ui/card.dart';
import '../../ui/page_list.dart';
import '../../ui/switch_card.dart';
import '../../ui/toast.dart';
import '../entry/quick_add.dart';
import '../home/arrange_home.dart';
import 'licenses_page.dart';
import 'settings.dart';
import 'settings_cards.dart';

class GeneralTab extends ConsumerWidget {
  const GeneralTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final settings = ref.watch(settingsProvider);
    final change = ref.read(settingsProvider.notifier);
    return CardPage(
      cards: [
        const LanguageCard(),
        const ThemeCard(),
        const LockCard(),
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
}
