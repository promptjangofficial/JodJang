import 'package:flutter_test/flutter_test.dart';
import 'package:jodjang/features/home/home_layout.dart';

void main() {
  test('nothing is saved until something was changed', () {
    expect(const HomeLayout().encode(), isNull);
    expect(HomeLayout.decode(null).isFirst, isTrue);
    final back = const HomeLayout()
        .show(HomeCard.month, on: false)
        .move(0, 3)
        .show(HomeCard.month, on: true)
        .move(3, 0);
    expect(back.encode(), isNull);
  });

  test('order and hidden cards survive saving', () {
    final layout = const HomeLayout()
        .move(8, 0)
        .show(HomeCard.scene, on: false)
        .show(HomeCard.budgets, on: false);
    final again = HomeLayout.decode(layout.encode());
    expect(again.order, layout.order);
    expect(again.hidden, {HomeCard.scene, HomeCard.budgets});
    expect(again.movable.first, HomeCard.latest);
    expect(again.shown.first, HomeCard.latest);
  });

  test('cards it was not told about go where they belong', () {
    final layout = HomeLayout.decode('latest,nonsense,-month,latest,due,scene');
    expect(layout.order, [
      HomeCard.scene,
      HomeCard.latest,
      HomeCard.month,
      HomeCard.worth,
      HomeCard.list,
      HomeCard.budgets,
      HomeCard.goals,
      HomeCard.spending,
      HomeCard.due,
      HomeCard.bills,
    ]);
    expect(layout.hidden, {HomeCard.month});
    expect(HomeLayout.decode('').order, HomeCard.values);
  });
}
