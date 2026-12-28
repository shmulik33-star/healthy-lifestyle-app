import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

    test('an explicit threshold still updates an existing item', () {
      final state = AppState();
      state.addPantryItem('מוצר בדיקה', 2, 'יחידות', 'אחר',
          lowStockThreshold: 5);
      state.addPantryItem('מוצר בדיקה', 1, 'יחידות', 'אחר',
          lowStockThreshold: 2);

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
}
