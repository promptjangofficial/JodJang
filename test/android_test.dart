import 'dart:convert';
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/theme/tokens.dart';

const _res = 'android/app/src/main/res';

Map<String, String> _values(String path) => {
  for (final m in RegExp(
    r'<(?:string|color) name="(\w+)">(.*?)</',
  ).allMatches(File('$_res/$path').readAsStringSync()))
    m[1]!: m[2]!,
};

/// What Android draws without Flutter, such as the widget, has its own copies
/// of words and colours.
void main() {
  test('the words are those of the app', () {
    for (final (folder, language) in [('values', 'en'), ('values-th', 'th')]) {
      final words = _values('$folder/strings.xml');
      final app = jsonDecode(
        File('lib/l10n/app_$language.arb').readAsStringSync(),
      ) as Map<String, Object?>;
      for (final (name, key) in [
        ('add_entry', 'addEntry'),
        ('expense', 'expense'),
        ('income', 'income'),
        ('transfer', 'transfer'),
      ]) {
        expect(words[name], app[key], reason: '$language $name');
      }
      expect(words, contains('widget_body'));
    }
  });

  test('the colours are those of the app', () {
    String hex(Color c) =>
        '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}'
            .toUpperCase();
    final light = _values('values/colors.xml');
    final night = {...light, ..._values('values-night/colors.xml')};
    for (final (colors, app) in [
      (light, AppColors.light),
      (night, AppColors.night),
    ]) {
      expect(colors['page'], hex(app.bg));
      expect(colors['text'], hex(app.text));
      expect(colors['coral'], hex(app.coral));
      expect(colors['on_coral'], hex(app.onCoral));
      expect(colors['tint_yellow'], hex(app.tints.yellow));
      expect(colors['tint_sky'], hex(app.tints.sky));
      expect(colors['tint_leaf'], hex(app.tints.leaf));
    }
  });
}
