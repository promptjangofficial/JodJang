import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/art/drawing.dart';
import 'package:jodjang/art/pictures.dart';
import 'package:jodjang/data/database.dart';
import 'package:jodjang/data/seed.dart';
import 'package:jodjang/l10n/gen/strings.dart';
import 'package:jodjang/ui/names.dart';

void main() {
  test('every offered picture exists, once', () {
    expect(allPictures, containsAll(categoryPictures));
    expect(categoryPictures.toSet(), hasLength(categoryPictures.length));
  });

  test('everything before the pictures of other things is offered', () {
    final forCategories = allPictures.takeWhile((k) => k != 'transfer');
    expect(categoryPictures, containsAll(forCategories));
  });

  test('ready-made categories have a picture that is offered', () {
    for (final (_, icon) in [...seedExpense, ...seedIncome]) {
      expect(categoryPictures, contains(icon));
    }
  });

  test('the newer ready-made categories are complete', () {
    final en = lookupStrings(const Locale('en'));
    final th = lookupStrings(const Locale('th'));
    final keys = {
      for (final (key, _) in [...seedExpense, ...seedIncome]) key,
    };
    for (final c in newerSeeds) {
      expect(keys.add(c.key), isTrue, reason: c.key);
      expect(categoryPictures, contains(c.icon));
      final row = CategoryRow(
        id: 'seed-${c.key}',
        seedKey: c.key,
        kind: c.kind,
        icon: c.icon,
        position: 0,
        hidden: c.hidden,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      expect((en.category(row), th.category(row)), c.names);
    }
  });

  test('a drawing with a mistake is noticed', () {
    expect(() => Drawing('x 1 2 3 R'), throwsFormatException);
  });
}
