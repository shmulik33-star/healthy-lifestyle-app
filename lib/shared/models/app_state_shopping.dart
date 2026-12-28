part of 'app_state.dart';

/// Smart shopping quantities are computed in ONE dimension: grams.
///
/// The old logic summed `MealEntry.quantity` regardless of its unit, so a
/// meal logged as "120 גרם" contributed 120 to the need and the default
/// pack rule then displayed it as "120 חבילה". Consumption, planned need
/// and pantry stock are now all converted to grams before they are
/// compared; only the final display quantity is converted back to a
/// human unit (גרם / ק״ג, ליטר למשקאות בלבד). Eggs are the one exception: they are
/// counted in units, as before, because that is how they are sold.
///
/// Safety net: a single item's weekly need is capped so a corrupt or
/// legacy value can never again display an absurd quantity.
const _maxWeeklyNeedGrams = 20000.0;
const _maxWeeklyEggs = 90.0;
const _eggGrams = 55.0;
const _sideVegetableGrams = 150.0;

bool _isEggsName(String name) => AppState._sameFoodName(name, 'ביצים');

FoodItem? _shoppingFoodByName(AppState state, String name) {
  for (final food in state.allFoods) {
    if (AppState._sameFoodName(food.name, name)) return food;
  }
  return null;
}

/// Planned need for the coming week, in grams per food name
/// (eggs: unit count under the key 'ביצים').
///
/// New plans carry exact portion grams in [PlannedMeal.shoppingGrams].
/// Plans saved before that field existed only have a meal count in
/// [PlannedMeal.shopping]; for those the portion is estimated from the
/// meal's calories and the food's calorie density (the inverse of how
/// `_syntheticPlannedMeal` sized the portion), so an old saved plan
/// still produces a sane gram need instead of "1".
Map<String, double> _shoppingTotalsFor(AppState state) {
  final totals = <String, double>{};
  void add(String name, double grams) {
    if (grams <= 0) return;
    if (_isEggsName(name) ||
        AppState._sameFoodName(name, 'ביצה')) {
      totals['ביצים'] = (totals['ביצים'] ?? 0) + grams / _eggGrams;
    } else {
      totals[name] = (totals[name] ?? 0) + grams;
    }
  }

  for (final day in state.weeklyPlan) {
    for (final meal in day.meals) {
      if (meal.shoppingGrams.isNotEmpty) {
        meal.shoppingGrams.forEach(add);
        continue;
      }
      // Legacy plan: estimate grams per shopping entry.
      final hasSide = meal.shopping.keys.any(
        (key) => AppState._sameFoodName(key, 'ירקות לסלט'),
      );
      for (final entry in meal.shopping.entries) {
        final count = entry.value.toDouble();
        if (AppState._sameFoodName(entry.key, 'ירקות לסלט')) {
          add(entry.key, _sideVegetableGrams * count);
          continue;
        }
        final food = _shoppingFoodByName(state, entry.key);
        var portionGrams = 150.0;
        if (food != null && food.caloriesPer100g > 0) {
          final mainCalories = meal.calories - (hasSide ? 80 : 0);
          if (mainCalories > 0) {
            portionGrams = (mainCalories / food.caloriesPer100g * 100)
                .clamp(10, 350)
                .toDouble();
          }
        }
        add(entry.key, portionGrams * count);
      }
    }
  }
  return totals;
}

String _shoppingCategoryFor(AppState state, String name) {
  for (final food in state.allFoods) {
    if (AppState._sameFoodName(food.name, name) &&
        isKnownFoodCategory(food.category)) {
      return food.category;
    }
  }

  if (name.contains('ביצה')) return 'ביצים';
  if (name.contains('עוף') ||
      name.contains('פרגית') ||
      name.contains('בשר')) {
    return 'בשר ועוף';
  }
  if (name.contains('טונה') ||
      name.contains('סלמון') ||
      name.contains('דג')) {
    return 'דגים';
  }
  if (name.contains('קוטג') ||
      name.contains('יוגורט') ||
      name.contains('גבינ')) {
    return 'מוצרי חלב';
  }
  if (name.contains('עגבנ') ||
      name.contains('מלפפון') ||
      name.contains('פלפל') ||
      name.contains('גזר') ||
      name.contains('ירק') ||
      name.contains('סלט')) {
    return 'ירקות';
  }
  if (name.contains('תפוח') ||
      name.contains('בננ') ||
      name.contains('תפוז') ||
      name.contains('אבוקדו') ||
      name.contains('פרי')) {
    return 'פירות';
  }
  if (name.contains('לחם') ||
      name.contains('אורז') ||
      name.contains('קינואה') ||
      name.contains('פריכ')) {
    return 'לחמים ודגנים';
  }
  if (name.contains('עדשים') ||
      name.contains('טופו') ||
      name.contains('קטני')) {
    return 'קטניות';
  }
  if (name.contains('שקדים') ||
      name.contains('אגוז') ||
      name.contains('זרע')) {
    return 'אגוזים וזרעים';
  }
  if (name.contains('טחינה') ||
      name.contains('חומוס') ||
      name.contains('שמן') ||
      name.contains('רוטב') ||
      name.contains('ממרח')) {
    return 'ממרחים ורטבים';
  }
  return 'אחר';
}

String _shoppingCurrentFoodName(AppState state, MealEntry meal) {
  if (meal.foodId.isNotEmpty) {
    for (final food in state.allFoods) {
      if (food.id == meal.foodId) return food.name;
    }
  }
  return meal.name;
}

/// Grams actually eaten in the last 7 days, per current food name
/// (eggs: unit count under 'ביצים'). Uses [MealEntry.grams] — never the
/// raw quantity, whose meaning depends on the logged unit.
Map<String, double> _last7DayConsumptionFor(AppState state) {
  final since = DateTime.now().subtract(const Duration(days: 7));
  final totals = <String, double>{};
  for (final meal in state.meals.where((m) => !m.time.isBefore(since))) {
    final currentName = _shoppingCurrentFoodName(state, meal);
    var grams = meal.grams;
    if (grams <= 0) {
      // Legacy entries without grams: derive from the food's unit table
      // when the logged unit is known, otherwise assume a 100g serving.
      final food = _shoppingFoodByName(state, currentName);
      final unitGrams = food?.units[meal.unit];
      grams = meal.quantity * (unitGrams ?? 100);
    }
    if (meal.foodId == 'egg' ||
        AppState._sameFoodName(currentName, 'ביצה')) {
      totals['ביצים'] = (totals['ביצים'] ?? 0) + grams / _eggGrams;
    } else {
      totals[currentName] = (totals[currentName] ?? 0) + grams;
    }
  }
  return totals;
}

/// Converts [quantity] expressed in [unit] to grams, or returns null when
/// the unit cannot be converted safely (e.g. an unknown "חבילה" whose
/// pack size we do not know). [food] supplies household-unit weights
/// (פרוסה/גביע/חבילה...) when the unit matches one of its definitions.
double? _quantityToGrams(double quantity, String unit, FoodItem? food) {
  final normalized = unit.trim();
  if (normalized == 'גרם' || normalized == 'גרמים' || normalized == 'g') {
    return quantity;
  }
  if (normalized == 'ק״ג' ||
      normalized == 'ק"ג' ||
      normalized == 'קג' ||
      normalized == 'kg' ||
      normalized == 'ליטר') {
    return quantity * 1000;
  }
  if (normalized == 'מ״ל' || normalized == 'מ"ל' || normalized == 'מיליליטר') {
    return quantity;
  }
  final unitGrams = food?.units[normalized];
  if (unitGrams != null && unitGrams > 0) return quantity * unitGrams;
  // Common plural/singular variants of a defined household unit.
  if (food != null) {
    for (final entry in food.units.entries) {
      if (AppState._sameFoodName(entry.key, normalized) && entry.value > 0) {
        return quantity * entry.value;
      }
    }
  }
  return null;
}

/// Pantry stock for [name] in grams. Items whose unit cannot be
/// converted to grams are skipped rather than mixed into the sum in the
/// wrong dimension (the old unit-blind sum is what produced absurd
/// quantities).
double _pantryGramsFor(AppState state, String name) {
  var total = 0.0;
  for (final item in state.pantryItems) {
    if (!AppState._sameFoodName(item.name, name)) continue;
    FoodItem? food;
    if (item.foodId.isNotEmpty) {
      for (final candidate in state.allFoods) {
        if (candidate.id == item.foodId) {
          food = candidate;
          break;
        }
      }
    }
    food ??= _shoppingFoodByName(state, item.name);
    final grams = _quantityToGrams(item.quantity, item.unit, food);
    if (grams != null) total += grams;
  }
  return total;
}

/// Pantry egg stock as a unit count (eggs are bought by the carton).
double _pantryEggsFor(AppState state) {
  var total = 0.0;
  for (final item in state.pantryItems) {
    final isEggs = item.foodId == 'egg' ||
        AppState._sameFoodName(item.name, 'ביצים') ||
        AppState._sameFoodName(item.name, 'ביצה');
    if (!isEggs) continue;
    final unit = item.unit.trim();
    if (unit == 'גרם' || unit == 'גרמים') {
      total += item.quantity / _eggGrams;
    } else if (unit == 'ק״ג' || unit == 'ק"ג' || unit == 'קג') {
      total += item.quantity * 1000 / _eggGrams;
    } else {
      total += item.quantity;
    }
  }
  return total;
}

/// How a gram need is rounded and displayed. Meat/fish round to
/// half-kilo steps, drinks (and liquid milk) to half-liter steps,
/// everything else -- including solid dairy like גבינה/יוגורט/קוטג׳,
/// which nobody buys by the liter -- to 50g steps shown in grams
/// (or kg from 1kg up).
class _DisplayRule {
  const _DisplayRule(this.unit, this.gramsPerUnit, this.stepGrams);
  final String unit;
  final double gramsPerUnit;
  final double stepGrams;

  double roundNeedGrams(double grams) =>
      (grams / stepGrams).ceil() * stepGrams;
}

_DisplayRule _displayRuleFor(String category, String name, double needGrams) {
  switch (category) {
    case 'בשר ועוף':
    case 'דגים':
      return const _DisplayRule('ק״ג', 1000, 500);
    case 'משקאות':
      return const _DisplayRule('ליטר', 1000, 500);
    case 'מוצרי חלב':
      // Liquid milk is bought by the liter; solid/semi-solid dairy
      // (גבינה, יוגורט, קוטג׳) by weight, like everything else.
      if (name.trim().startsWith('חלב')) {
        return const _DisplayRule('ליטר', 1000, 500);
      }
      return needGrams >= 1000
          ? const _DisplayRule('ק״ג', 1000, 50)
          : const _DisplayRule('גרם', 1, 50);
    default:
      return needGrams >= 1000
          ? const _DisplayRule('ק״ג', 1000, 50)
          : const _DisplayRule('גרם', 1, 50);
  }
}

double _roundEggsToCarton(double need) {
  const cartons = [6.0, 12.0, 18.0, 30.0];
  for (final carton in cartons) {
    if (need <= carton) return carton;
  }
  return (need / 30).ceil() * 30.0;
}

String _gramsLabel(double grams) => grams >= 1000
    ? '${_shoppingFormat(grams / 1000)} ק״ג'
    : '${_shoppingFormat(grams)} גרם';

List<ShoppingItem> _smartShoppingItemsFor(AppState state) {
  // Manual "have at home" overrides from the previous list, with the
  // unit they were expressed in, so they can be converted to grams.
  final oldOverrides = <String, ShoppingItem>{
    for (final item in state.shoppingItems)
      if (item.haveAtHomeOverride) item.name: item,
  };
  final oldChecked = <String, bool>{
    for (final item in state.shoppingItems) item.name: item.checked,
  };
  final plan = _shoppingTotalsFor(state);
  final consumption = _last7DayConsumptionFor(state);
  final names = <String>{...plan.keys, ...consumption.keys};
  final next = <ShoppingItem>[];

  for (final name in names) {
    final planned = plan[name] ?? 0;
    final consumed = consumption[name] ?? 0;
    final isEggs = _isEggsName(name);
    final category = _shoppingCategoryFor(state, name);

    var need = planned > consumed ? planned : consumed;
    if (need <= 0) continue;

    final reasonParts = <String>[];
    double buy;
    double homeDisplay;
    String displayUnit;
    var isOverride = false;

    if (isEggs) {
      need = (need + 2).clamp(0, _maxWeeklyEggs).toDouble();
      need = _roundEggsToCarton(need);
      final old = oldOverrides[name];
      final home = old != null ? old.haveAtHome : _pantryEggsFor(state);
      isOverride = old != null;
      buy = (need - home).clamp(0, double.infinity).toDouble();
      if (buy <= 0 && home > 0) continue;
      displayUnit = 'יחידות';
      homeDisplay = home;
      if (consumed > 0) {
        reasonParts.add(
          'צריכה ב־7 הימים האחרונים: ${_shoppingFormat(consumed)} ביצים',
        );
      }
      if (planned > 0) {
        reasonParts.add(
          'מתוכנן בתפריט הבא: ${_shoppingFormat(planned)} ביצים',
        );
      }
      if (home > 0) {
        reasonParts.add(
          isOverride
              ? 'סימנת שיש בבית: ${_shoppingFormat(home)} ביצים'
              : 'יש במזווה: ${_shoppingFormat(home)} ביצים',
        );
      }
    } else {
      need = need.clamp(0, _maxWeeklyNeedGrams).toDouble();
      final rule = _displayRuleFor(category, name, need);
      final roundedNeedGrams = rule.roundNeedGrams(need);

      // Home stock in grams: manual override converted from its old
      // unit when possible; an override in an unknown pack unit from
      // the old buggy list cannot be converted safely, so fall back to
      // the pantry and say so in the reason instead of silently
      // keeping a meaningless number.
      var homeGrams = _pantryGramsFor(state, name);
      final old = oldOverrides[name];
      if (old != null) {
        final converted = _quantityToGrams(
          old.haveAtHome,
          old.unit,
          _shoppingFoodByName(state, name),
        );
        if (converted != null) {
          homeGrams = converted;
          isOverride = true;
        } else {
          reasonParts.add(
            'המלאי הידני הישן אופס כי יחידת המדידה השתנתה — '
            'אפשר לעדכן כמה יש בבית',
          );
        }
      }

      final buyGrams =
          (roundedNeedGrams - homeGrams).clamp(0, double.infinity).toDouble();
      if (buyGrams <= 0 && homeGrams > 0) continue;
      displayUnit = rule.unit;
      buy = buyGrams / rule.gramsPerUnit;
      homeDisplay = homeGrams / rule.gramsPerUnit;
      if (consumed > 0) {
        reasonParts.add(
          'צריכה ב־7 הימים האחרונים: ${_gramsLabel(consumed)}',
        );
      }
      if (planned > 0) {
        reasonParts.add('מתוכנן בתפריט הבא: ${_gramsLabel(planned)}');
      }
      if (homeGrams > 0) {
        reasonParts.add(
          isOverride
              ? 'סימנת שיש בבית: ${_gramsLabel(homeGrams)}'
              : 'יש במזווה: ${_gramsLabel(homeGrams)}',
        );
      }
    }

    next.add(
      ShoppingItem(
        id: 'smart_${name.hashCode}',
        name: name,
        quantity: buy,
        unit: displayUnit,
        category: category,
        source: 'חכם',
        reason: reasonParts.join(' · '),
        checked: oldChecked[name] ?? false,
        haveAtHome: homeDisplay,
        haveAtHomeOverride: isOverride,
      ),
    );
  }

  return next;
}

String _shoppingFormat(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);

PantryItem? _pantryByExactName(AppState state, String name) {
  for (final item in state.pantryItems) {
    if (item.name == name) return item;
  }
  return null;
}

/// Converts [quantity] from [fromUnit] into [toUnit] via grams, using
/// [food]'s household units when needed. Returns null when either side
/// cannot be converted safely. Used when purchased shopping items are
/// moved into an existing pantry entry that uses a different unit, so
/// e.g. 500 גרם bought is not added as 500 יחידות.
double? _convertQuantityUnit(
  double quantity,
  String fromUnit,
  String toUnit,
  FoodItem? food,
) {
  if (fromUnit.trim() == toUnit.trim()) return quantity;
  final grams = _quantityToGrams(quantity, fromUnit, food);
  if (grams == null) return null;
  final targetGramsPerUnit = _quantityToGrams(1, toUnit, food);
  if (targetGramsPerUnit == null || targetGramsPerUnit <= 0) return null;
  return grams / targetGramsPerUnit;
}
