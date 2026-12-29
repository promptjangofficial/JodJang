import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'art/parrot_stage.dart';
import 'data/database.dart';
import 'data/ledger.dart';
import 'features/attachments/attachment_files.dart';
import 'features/backup/auto_backup.dart';
import 'features/entry/quick_add.dart';
import 'features/lock/device_lock.dart';
import 'features/lock/lock.dart';
import 'features/lock/lock_gate.dart';
import 'features/repeats/reminders.dart';
import 'features/settings/settings.dart';
import 'features/setup/setup_page.dart';
import 'features/slips/slip_reading.dart';
import 'features/slips/slips.dart';
import 'l10n/gen/strings.dart';
import 'shell/app_frame.dart';
import 'state/providers.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';
import 'ui/amount.dart';
import 'ui/effects.dart';
import 'ui/toast.dart';

/// Opens the data and starts the app. The saved settings are read first, so
/// the first frame is already in the right language.
Future<void> startApp(
  AppDatabase db, {
  Reminders reminders = const Reminders(),
  DeviceLock lock = const AndroidDeviceLock(),
  QuickAdd quickAdd = const AndroidQuickAdd(),
  AttachmentFiles attachments = const AndroidAttachmentFiles(),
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
        deviceLockProvider.overrideWithValue(lock),
        quickAddProvider.overrideWithValue(quickAdd),
        attachmentFilesProvider.overrideWithValue(attachments),
      ],
      child: const JodJangApp(),
    ),
  );
  // Long after the start, so that it slows nothing down.
  Timer(const Duration(seconds: 20), () {
    attachments.tidy(ledger).ignore();
    SlipReferences(ledger, attachments).start();
  });
}

class JodJangApp extends ConsumerWidget {
  const JodJangApp({super.key});

  static final _light = appTheme(AppColors.light);
  static final _dark = appTheme(AppColors.night);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Only what is used here: the app must not build again for the others.
    final settings = ref.watch(
      settingsProvider.select(
        (s) => (
          theme: s.theme,
          locale: s.locale,
          fullEffects: s.fullEffects,
          hideAmounts: s.hideAmounts,
        ),
      ),
    );
    return LockWatch(
      child: MaterialApp(
        title: 'JodJang',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: toastKey,
        navigatorObservers: [ref.watch(lockedPagesProvider)],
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
                (c.dark
                        ? SystemUiOverlayStyle.light
                        : SystemUiOverlayStyle.dark)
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
              child: AmountsHidden(
                hidden: settings.hideAmounts,
                child: ParrotHome(
                  stage: ref.watch(parrotStageProvider),
                  child: SlipWatch(
                    child: BackupWatch(child: LockGate(child: child!)),
                  ),
                ),
              ),
            ),
          );
        },
        home: const _Start(),
      ),
    );
  }
}

/// The app, or at the very first start the setup in its place. What was
/// tapped or shared to open the app waits until that is done.
class _Start extends ConsumerWidget {
  const _Start();

  @override
  Widget build(BuildContext context, WidgetRef ref) => AnimatedSwitcher(
    duration: Effects.span(context, Motion.move),
    child: ref.watch(settingsProvider.select((s) => s.started))
        ? const AppFrame()
        : const SetupPage(),
  );
}
