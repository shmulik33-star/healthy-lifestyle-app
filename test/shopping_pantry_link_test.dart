import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:healthy_lifestyle_stage9/shared/models/app_state.dart';
import 'package:healthy_lifestyle_stage9/shared/models/food.dart';

/// A meal logged by weight: [grams] is what was actually eaten, whatever
/// unit the user picked. The old helper encoded the bug (quantity was
/// treated as kilograms/packages by the shopping logic); consumption is
/// now summed in grams, so tests state grams explicitly.
MealEntry _meal(
  String name,
  double grams, {
  String foodId = 'test',
  double? quantity,
  String unit = 'גרם',
}) => MealEntry(
  foodId: foodId,
  name: name,
  quantity: quantity ?? grams,
  unit: unit,
  grams: grams,
  calories: 100,
  protein: 10,
  carbs: 10,
  fat: 5,
  type: KosherFoodType.pareve,
  time: DateTime.now(),
);

ShoppingItem _findByName(AppState state, String name) =>
    state.shoppingItems.firstWhere((item) => item.name == name);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('regression: 120 grams logged is not 120 packages', () {
    final state = AppState();
    state.weeklyPlan.clear();
    // Logged exactly like the reported bug: quantity 120, unit גרם.
    state.meals.add(_meal('טוסט מחיטה מלאה', 120, quantity: 120));

    state.buildSmartShoppingList(force: true);
    final item = _findByName(state, 'טוסט מחיטה מלאה');

    expect(item.unit, 'גרם');
    // 120g need rounded up to the next 50g step — never 120 חבילה.
    expect(item.quantity, 150);
    expect(item.reason, contains('120 גרם'));
  });

  test('planned need comes from portion grams, not meal count', () {
    final state = AppState();
    state.weeklyPlan
      ..clear()
      ..add(
        PlannedDay(
          day: 'א׳',
          meals: [
            PlannedMeal(
              title: 'בוקר',
              description: 'לחם מלא, וסלט ירקות',
              type: KosherFoodType.pareve,
              calories: 400,
              shopping: const {'לחם מלא': 1, 'ירקות לסלט': 1},
              shoppingGrams: const {'לחם מלא': 240, 'ירקות לסלט': 150},
            ),
          ],
        ),
      );

    state.buildSmartShoppingList(force: true);

    final bread = _findByName(state, 'לחם מלא');
    expect(bread.unit, 'גרם');
    expect(bread.quantity, 250);
    final vegetables = _findByName(state, 'ירקות לסלט');
    expect(vegetables.unit, 'גרם');
    expect(vegetables.quantity, 150);
  });

  test('legacy plan without shoppingGrams still yields a sane gram need', () {
    final state = AppState();
    state.weeklyPlan
      ..clear()
      ..add(
        PlannedDay(
          day: 'א׳',
          meals: [
            PlannedMeal(
              title: 'צהריים',
              description: 'חזה עוף מבושל, ירקות וסלט',
              type: KosherFoodType.meat,
              // 450 kcal main + 80 side, as _syntheticPlannedMeal built it.
              calories: 530,
              shopping: const {'חזה עוף מבושל': 1, 'ירקות לסלט': 1},
            ),
          ],
        ),
      );

    state.buildSmartShoppingList(force: true);

    final chicken = _findByName(state, 'חזה עוף מבושל');
    expect(chicken.unit, 'ק״ג');
    // ~273g estimated portion, rounded up to the half-kilo step.
    expect(chicken.quantity, 0.5);
  });

  test('"have at home" is pulled from the pantry, not a stale field', () {
    final state = AppState();
    state.weeklyPlan.clear();
    state.meals.add(_meal('עוף בדיקה', 1800));
    state.addPantryItem('עוף בדיקה', 0.5, 'ק״ג', 'בשר ועוף');

    state.buildSmartShoppingList(force: true);
    final item = _findByName(state, 'עוף בדיקה');

    expect(item.haveAtHome, 0.5);
    expect(item.haveAtHomeOverride, isFalse);
    // need = 1800g rounded up to the nearest 0.5kg step = 2.0kg;
    // buy = 2.0 - 0.5
    expect(item.quantity, 1.5);
  });

  test('pantry stock in grams subtracts from a gram need', () {
    final state = AppState();
    state.weeklyPlan.clear();
    state.meals.add(_meal('טוסט מחיטה מלאה', 120, quantity: 120));
    state.addPantryItem('טוסט מחיטה מלאה', 100, 'גרם', 'לחמים ודגנים');

    state.buildSmartShoppingList(force: true);
    final item = _findByName(state, 'טוסט מחיטה מלאה');

    expect(item.unit, 'גרם');
    expect(item.haveAtHome, 100);
    // 150g rounded need - 100g at home.
    expect(item.quantity, 50);
  });

  test('raising pantry stock lowers the smart quantity on the next rebuild', () {
    final state = AppState();
    state.weeklyPlan.clear();
    state.meals.add(_meal('עוף בדיקה', 1800));
    state.buildSmartShoppingList(force: true);
    expect(_findByName(state, 'עוף בדיקה').haveAtHome, 0);

    // Pantry now fully covers the rounded 2.0kg need, so nothing left to buy.
    state.addPantryItem('עוף בדיקה', 2, 'ק״ג', 'בשר ועוף');
    state.buildSmartShoppingList(force: true);

    expect(
      state.shoppingItems.where((item) => item.name == 'עוף בדיקה'),
      isEmpty,
    );
  });

  test('a manual "have at home" edit overrides the pantry value and survives a rebuild', () {
    final state = AppState();
    state.weeklyPlan.clear();
    // Consumption large enough that even after the override below, some is
    // still left to buy (so the item stays in the rebuilt list).
    state.meals.add(_meal('עוף בדיקה', 12000));
    state.buildSmartShoppingList(force: true);
    final item = _findByName(state, 'עוף בדיקה');
    expect(item.unit, 'ק״ג');
    expect(item.quantity, 12);

    state.updateShoppingItem(item, haveAtHome: 5);
    expect(item.haveAtHomeOverride, isTrue);

    // Pantry stock changes, but the manual override should stick instead of
    // being replaced by the new pantry quantity.
    state.addPantryItem('עוף בדיקה', 2, 'ק״ג', 'בשר ועוף');
    state.buildSmartShoppingList(force: true);
    final rebuilt = _findByName(state, 'עוף בדיקה');

    expect(rebuilt.haveAtHome, 5);
    expect(rebuilt.haveAtHomeOverride, isTrue);
    expect(rebuilt.quantity, 12 - 5);
  });

  test('meat/fish round up to the nearest half-kilo real package', () {
    final state = AppState();
    state.weeklyPlan.clear();
    state.meals.add(_meal('עוף בדיקה', 1800));

    state.buildSmartShoppingList(force: true);
    final item = _findByName(state, 'עוף בדיקה');

    expect(item.unit, 'ק״ג');
    expect(item.quantity, 2.0);
  });

  test('solid dairy is shown by weight, not liters', () {
    final state = AppState();
    state.weeklyPlan.clear();
    state.meals.add(_meal('יוגורט בדיקה', 1200));

    state.buildSmartShoppingList(force: true);
    final item = _findByName(state, 'יוגורט בדיקה');

    // Nobody buys yogurt by the liter: 1200g need shows as 1.2 kg.
    expect(item.unit, 'ק״ג');
    expect(item.quantity, 1.2);
  });

  test('liquid milk still rounds up to the nearest half-liter', () {
    final state = AppState();
    state.weeklyPlan.clear();
    state.customFoods.add(
      const FoodItem(
        id: 'milk-test',
        name: 'חלב 3%',
        category: 'מוצרי חלב',
        type: KosherFoodType.dairy,
        caloriesPer100g: 60,
        proteinPer100g: 3,
        carbsPer100g: 5,
        fatPer100g: 3,
        units: {'גרם': 1},
      ),
    );
    state.meals.add(_meal('חלב 3%', 1200));

    state.buildSmartShoppingList(force: true);
    final item = _findByName(state, 'חלב 3%');

    expect(item.unit, 'ליטר');
    expect(item.quantity, 1.5);
  });

  test('eggs still round up to dozen-style cartons', () {
    final state = AppState();
    state.weeklyPlan.clear();
    // 300g of egg logged -> ~5.5 egg-equivalents by weight + buffer.
    state.meals.add(_meal('ביצה', 300, quantity: 6, unit: 'יחידה'));
    state.buildSmartShoppingList(force: true);
    final item = _findByName(state, 'ביצים');

    expect(item.unit, 'יחידות');
    expect(const [6, 12, 18, 30], contains(item.quantity));
  });

  test('uncategorized products are shown in grams, not packages', () {
    final state = AppState();
    state.weeklyPlan.clear();
    state.meals.add(_meal('ממתק בדיקה', 230));

    state.buildSmartShoppingList(force: true);
    final item = _findByName(state, 'ממתק בדיקה');

    expect(item.unit, 'גרם');
    expect(item.quantity, 250);
  });

  test('absurd legacy quantities are capped instead of displayed', () {
    final state = AppState();
    state.weeklyPlan.clear();
    state.meals.add(_meal('ממתק בדיקה', 500000));

    state.buildSmartShoppingList(force: true);
    final item = _findByName(state, 'ממתק בדיקה');

    expect(item.unit, 'ק״ג');
    expect(item.quantity, lessThanOrEqualTo(20));
  });
}
