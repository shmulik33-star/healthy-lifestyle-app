import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:healthy_lifestyle_stage9/features/shopping/pantry_screen.dart';
import 'package:healthy_lifestyle_stage9/shared/models/app_state.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('addPantryItem keeps user configuration', () {
    test('adding stock without a threshold keeps a custom threshold', () {
      final state = AppState();
      state.addPantryItem('מוצר בדיקה', 2, 'יחידות', 'אחר',
          lowStockThreshold: 5);
      state.addPantryItem('מוצר בדיקה', 3, 'יחידות', 'אחר');

      final item = state.pantryItems.single;
      expect(item.quantity, 5);
      expect(item.lowStockThreshold, 5);
    });

    test('adding stock never changes the threshold of an existing item', () {
      final state = AppState();
      state.addPantryItem('מוצר בדיקה', 2, 'יחידות', 'אחר',
          lowStockThreshold: 5);
      // The add form always sends a threshold (default 1); on an existing
      // item it must not override what the user configured.
      state.addPantryItem('מוצר בדיקה', 1, 'יחידות', 'אחר',
          lowStockThreshold: 1);

      expect(state.pantryItems.single.lowStockThreshold, 5);
    });

    test('updatePantryItem is how a threshold is changed explicitly', () {
      final state = AppState();
      state.addPantryItem('מוצר בדיקה', 2, 'יחידות', 'אחר',
          lowStockThreshold: 5);
      state.updatePantryItem(state.pantryItems.single, lowStockThreshold: 2);

      expect(state.pantryItems.single.lowStockThreshold, 2);
    });

    test('a new item without a threshold defaults to 1', () {
      final state = AppState();
      state.addPantryItem('מוצר חדש', 4, 'יחידות', 'אחר');

      expect(state.pantryItems.single.lowStockThreshold, 1);
    });

    test('adding stock does not overwrite a custom category', () {
      final state = AppState();
      state.addPantryItem('מוצר בדיקה', 2, 'יחידות', 'הקטגוריה שלי');
      state.addPantryItem('מוצר בדיקה', 1, 'יחידות', 'אחר');

      expect(state.pantryItems.single.category, 'הקטגוריה שלי');
    });
  });

  group('adding by an existing name merges instead of duplicating', () {
    test('keeps category and threshold of the existing item', () {
      final state = AppState();
      state.addPantryItem('מוצר בדיקה', 2, 'יחידות', 'הקטגוריה שלי',
          lowStockThreshold: 4);
      final result = state.addPantryItem('מוצר בדיקה', 3, 'יחידות', 'אחר',
          lowStockThreshold: 1);

      expect(result, PantryAddResult.merged);
      final item = state.pantryItems.single;
      expect(item.quantity, 5);
      expect(item.category, 'הקטגוריה שלי');
      expect(item.lowStockThreshold, 4);
    });

    test('merges into an entry that carries a food id when the name has none',
        () {
      final state = AppState();
      state.pantryItems.add(PantryItem(
        id: 'p1',
        foodId: 'some-food-id',
        name: 'מוצר מיוחד',
        quantity: 2,
        unit: 'יחידות',
        category: 'מזווה',
        lowStockThreshold: 3,
      ));
      final result = state.addPantryItem('מוצר מיוחד', 1, 'יחידות', 'אחר');

      expect(result, PantryAddResult.merged);
      expect(state.pantryItems, hasLength(1));
      expect(state.pantryItems.single.quantity, 3);
      expect(state.pantryItems.single.category, 'מזווה');
    });

    test('a unit that cannot be converted changes nothing and reports it', () {
      final state = AppState();
      state.addPantryItem('מוצר מיוחד', 2, 'יחידות', 'מזווה');
      final result = state.addPantryItem('מוצר מיוחד', 500, 'גרם', 'אחר');

      expect(result, PantryAddResult.unitMismatch);
      expect(state.pantryItems, hasLength(1));
      expect(state.pantryItems.single.quantity, 2);
    });

    test('a purchase that cannot be converted stays on the shopping list', () {
      final state = AppState();
      state.addPantryItem('מוצר מיוחד', 2, 'יחידות', 'מזווה');
      state.shoppingItems
        ..clear()
        ..add(ShoppingItem(
          id: 's1',
          name: 'מוצר מיוחד',
          quantity: 500,
          unit: 'גרם',
          category: 'מזווה',
          checked: true,
        ));
      state.addPurchasedShoppingToPantry();

      expect(state.pantryItems.single.quantity, 2);
      expect(state.shoppingItems, hasLength(1));
    });
  });

  group('low stock wording at the boundary', () {
    PantryItem item(double quantity, double threshold) => PantryItem(
          id: 'x',
          name: 'חלב',
          quantity: quantity,
          unit: 'יחידות',
          category: 'מוצרי חלב',
          lowStockThreshold: threshold,
        );

    test('strictly below the threshold says "below"', () {
      expect(pantryLowStockMessage(item(1, 2)), contains('מתחת לסף'));
    });

    test('exactly at the threshold does not say "below"', () {
      final text = pantryLowStockMessage(item(2, 2));
      expect(text, contains('בסף של'));
      expect(text, isNot(contains('מתחת')));
      expect(item(2, 2).isLow, isTrue);
    });
  });
}
