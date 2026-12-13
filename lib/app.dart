import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'art/parrot_stage.dart';
import 'data/database.dart';
import 'data/ledger.dart';
import 'features/repeats/reminders.dart';
import 'features/settings/settings.dart';
import 'l10n/gen/strings.dart';
import 'shell/app_frame.dart';
import 'state/providers.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';
import 'ui/toast.dart';

/// Opens the data and starts the app. The saved settings are read first, so
/// the first frame is already in the right language.
Future<void> startApp(
  AppDatabase db, {
  Reminders reminders = const Reminders(),
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge).ignore();
  final ledger = Ledger(db);
  final settings = Settings(await ledger.preferences());
  runApp(
    ProviderScope(
      overrides: [
        ledgerProvider.overrideWithValue(ledger),
        savedSettingsProvider.overrideWithValue(settings),
        remindersProvider.overrideWithValue(reminders),
      ],
      child: const JodJangApp(),
    ),
  );
}

class JodJangApp extends ConsumerWidget {
  const JodJangApp({super.key});

  static final _light = appTheme(AppColors.light);
  static final _dark = appTheme(AppColors.night);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return MaterialApp(
      title: 'JodJang',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: toastKey,
      theme: _light,
      darkTheme: _dark,
      themeMode: settings.theme,
      themeAnimationDuration: Motion.move,
      themeAnimationCurve: Motion.curve,
      locale: settings.locale,
      localizationsDelegates: Strings.localizationsDelegates,
      supportedLocales: Strings.supportedLocales,
      builder: (context, child) {
        final c = context.colors;
        final clear = c.bg.withValues(alpha: 0);
        final media = MediaQuery.of(context);
        return AnnotatedRegion(
          value:
              (c.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
                  .copyWith(
                    statusBarColor: clear,
                    systemNavigationBarColor: clear,
                    systemNavigationBarContrastEnforced: false,
                  ),
          child: MediaQuery(
            data: media.copyWith(
              disableAnimations:
                  media.disableAnimations || !settings.fullEffects,
            ),
            child: ParrotHome(
              stage: ref.watch(parrotStageProvider),
              child: child!,
            ),
          ),
        );
      },
      home: const AppFrame(),
    );
  }
}
