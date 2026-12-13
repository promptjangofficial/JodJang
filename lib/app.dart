import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/database.dart';
import 'data/ledger.dart';
import 'features/settings/settings.dart';
import 'l10n/gen/strings.dart';
import 'shell/app_frame.dart';
import 'state/providers.dart';
import 'theme/onyx_theme.dart';
import 'theme/tokens.dart';
import 'ui/effects.dart';
import 'ui/toast.dart';

/// Opens the data and starts the app. The saved settings are read first, so
/// the first frame is already in the right language.
Future<void> startOnyx(OnyxDatabase db) async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge).ignore();
  final ledger = Ledger(db);
  final settings = Settings(await ledger.preferences());
  runApp(
    ProviderScope(
      overrides: [
        ledgerProvider.overrideWithValue(ledger),
        savedSettingsProvider.overrideWithValue(settings),
      ],
      child: const OnyxApp(),
    ),
  );
}

class OnyxApp extends ConsumerWidget {
  const OnyxApp({super.key});

  static final _theme = onyxTheme();
  static final _clear = OnyxColors.onyx.ground.withValues(alpha: 0);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return Effects(
      full: settings.fullEffects,
      child: MaterialApp(
        title: 'Onyx',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: toastKey,
        theme: _theme,
        locale: settings.locale,
        localizationsDelegates: Strings.localizationsDelegates,
        supportedLocales: Strings.supportedLocales,
        builder: (context, child) => AnnotatedRegion(
          value: SystemUiOverlayStyle.light.copyWith(
            statusBarColor: _clear,
            systemNavigationBarColor: _clear,
            systemNavigationBarContrastEnforced: false,
          ),
          child: child!,
        ),
        home: const AppFrame(),
      ),
    );
  }
}
