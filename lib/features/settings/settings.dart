import 'package:flutter/widgets.dart';

/// Choices the user makes about the app itself. Kept in memory until the
/// database arrives in phase 1.
class Settings extends ChangeNotifier {
  /// Null follows the device.
  Locale? get locale => _locale;
  Locale? _locale;
  set locale(Locale? value) {
    if (value == _locale) return;
    _locale = value;
    notifyListeners();
  }

  bool get fullEffects => _fullEffects;
  bool _fullEffects = true;
  set fullEffects(bool value) {
    if (value == _fullEffects) return;
    _fullEffects = value;
    notifyListeners();
  }
}
