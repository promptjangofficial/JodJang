import 'package:flutter/material.dart';

import 'features/home/home_data.dart';
import 'features/settings/settings.dart';
import 'l10n/gen/strings.dart';
import 'shell/app_frame.dart';
import 'theme/onyx_theme.dart';
import 'ui/effects.dart';

class OnyxApp extends StatefulWidget {
  const OnyxApp({super.key, this.data = const HomeData(), this.onAdd});

  final HomeData data;
  final VoidCallback? onAdd;

  @override
  State<OnyxApp> createState() => _OnyxAppState();
}

class _OnyxAppState extends State<OnyxApp> {
  final _settings = Settings();
  final _theme = onyxTheme();

  @override
  void dispose() {
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _settings,
    builder: (context, _) => Effects(
      full: _settings.fullEffects,
      child: MaterialApp(
        title: 'Onyx',
        debugShowCheckedModeBanner: false,
        theme: _theme,
        locale: _settings.locale,
        localizationsDelegates: Strings.localizationsDelegates,
        supportedLocales: Strings.supportedLocales,
        home: AppFrame(
          data: widget.data,
          settings: _settings,
          onAdd: widget.onAdd,
        ),
      ),
    ),
  );
}
