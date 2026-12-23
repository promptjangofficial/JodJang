import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/art/drawing.dart';
import 'package:jodjang/art/pictures.dart';
import 'package:jodjang/data/seed.dart';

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

  test('a drawing with a mistake is noticed', () {
    expect(() => Drawing('x 1 2 3 R'), throwsFormatException);
  });
}
