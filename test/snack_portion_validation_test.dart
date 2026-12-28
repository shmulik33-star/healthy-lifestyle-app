import 'package:flutter_test/flutter_test.dart';

import 'package:healthy_lifestyle_stage9/shared/models/food.dart';

FoodItem _food(Map<String, double> units, {double calories = 500}) =>
    FoodItem(
      id: 'x',
      name: 'חטיף בדיקה',
      category: 'חטיפים וממתקים',
      type: KosherFoodType.pareve,
      caloriesPer100g: calories,
      proteinPer100g: 5,
      carbsPer100g: 60,
      fatPer100g: 25,
      units: units,
    );

void main() {
  group('defaultPortion', () {
    test(
      'regression: a custom food whose first unit is גרם does not become '
      'a 5-calorie, 1-gram snack',
      () {
        // The reported bug: במבה במילוי קרם חלווה showed 5 calories
        // because 'גרם' was the first unit and quantity was 1.
        final food = _food({'גרם': 1, 'חבילה': 60});
        final portion = food.defaultPortion;
        expect(portion.unit, 'חבילה');
        expect(portion.grams, 60);
        expect(food.caloriesFor(portion.unit, portion.quantity), 300);
      },
    );

    test('gram-only food scales quantity up to a ~100g portion', () {
      final food = _food({'גרם': 1});
      final portion = food.defaultPortion;
      expect(portion.unit, 'גרם');
      expect(portion.quantity, 100);
      expect(portion.grams, 100);
    });

    test('picks the household unit closest to a 100g serving', () {
      final food = _food({'כף': 20, 'חצי גביע': 125, 'גביע': 250, 'גרם': 1});
      expect(food.defaultPortion.unit, 'חצי גביע');
    });

    test('empty units fall back to a 100g מנה', () {
      final portion = _food(const {}).defaultPortion;
      expect(portion.grams, 100);
    });
  });

  group('foodSanityWarnings', () {
    test('sane values produce no warnings', () {
      expect(
        foodSanityWarnings(
          caloriesPer100g: 165,
          proteinPer100g: 31,
          carbsPer100g: 0,
          fatPer100g: 3.6,
          unitGrams: 140,
        ),
        isEmpty,
      );
    });

    test('package calories typed as per-100g are flagged', () {
      final warnings = foodSanityWarnings(
        caloriesPer100g: 1500,
        proteinPer100g: 5,
        carbsPer100g: 60,
        fatPer100g: 25,
        unitGrams: 60,
      );
      expect(warnings, isNotEmpty);
    });

    test('macros summing past 100g are flagged', () {
      final warnings = foodSanityWarnings(
        caloriesPer100g: 500,
        proteinPer100g: 60,
        carbsPer100g: 60,
        fatPer100g: 30,
        unitGrams: 100,
      );
      expect(warnings.any((w) => w.contains('יותר מהמזון עצמו')), isTrue);
    });

    test('dairy-sounding name marked pareve is flagged', () {
      // Seen in preview QA: "גבינה במרקם שמנת" classified pareve slipped
      // into an evening after a meat lunch.
      final warnings = foodSanityWarnings(
        caloriesPer100g: 250,
        proteinPer100g: 6,
        carbsPer100g: 4,
        fatPer100g: 23,
        unitGrams: 30,
        name: 'גבינה במרקם שמנת - בצל מקורמל',
        kosherType: KosherFoodType.pareve,
      );
      expect(warnings.any((w) => w.contains('חלבי')), isTrue);
    });

    test('dairy name classified dairy, and חלבון, are not flagged', () {
      for (final (name, type) in [
        ('גבינה צהובה 9%', KosherFoodType.dairy),
        ('חטיף חלבון', KosherFoodType.pareve),
        ('חזה עוף מבושל', KosherFoodType.meat),
      ]) {
        final warnings = foodSanityWarnings(
          caloriesPer100g: 200,
          proteinPer100g: 20,
          carbsPer100g: 5,
          fatPer100g: 11,
          unitGrams: 100,
          name: name,
          kosherType: type,
        );
        expect(warnings, isEmpty, reason: name);
      }
    });

    test('missing calories and absurd unit weight are flagged', () {
      final warnings = foodSanityWarnings(
        caloriesPer100g: 0,
        proteinPer100g: 0,
        carbsPer100g: 0,
        fatPer100g: 0,
        unitGrams: 5000,
      );
      expect(warnings.length, greaterThanOrEqualTo(2));
    });
  });
}
