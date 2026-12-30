import '../../core/theme/design_tokens.dart';
import '../../shared/models/app_state.dart';

/// What the home screen's "next meal" card should show.
class NextMealResult {
  const NextMealResult(this.meal, {required this.allDone});

  /// The upcoming planned meal; null when there is no plan for today or
  /// every planned meal is already covered.
  final PlannedMeal? meal;

  /// True when today has a plan and everything in it has been eaten.
  final bool allDone;
}

/// Picks today's next planned meal from the weekly plan.
///
/// No new persisted state: a slot counts as eaten once today's logged
/// calories cover the plan up to it (through half of that slot), so logging
/// the planned meal -- or eating about as much by hand -- moves the card on.
/// "Today" is the logical day (rule #3), not raw midnight.
NextMealResult nextPlannedMeal(AppState state, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final dayName =
      hebrewWeekdayNames[state.logicalDayDateAt(current).weekday % 7];
  PlannedDay? today;
  for (final day in state.weeklyPlan) {
    if (day.day == dayName) {
      today = day;
      break;
    }
  }
  if (today == null || today.meals.isEmpty) {
    return const NextMealResult(null, allDone: false);
  }

  final eaten = state.caloriesEaten;
  var before = 0;
  for (final meal in today.meals) {
    if (eaten < before + meal.calories * 0.5) {
      return NextMealResult(meal, allDone: false);
    }
    before += meal.calories;
  }
  return const NextMealResult(null, allDone: true);
}

/// Logs a planned meal through the normal [AppState.addFood] path (so
/// calories, macros and pantry deduction behave exactly like a manual log),
/// plus its fixed veggie side as its own entry. The side gets whatever
/// calories the planned total has left after the real foods, so the number
/// the card promised is the number that lands in the log.
///
/// Returns the calories actually logged; 0 means none of the plan's foods
/// could be matched by name, and nothing was changed.
int logPlannedMeal(AppState state, PlannedMeal meal) {
  var loggedCalories = 0;
  var loggedFoods = 0;
  double? sideGrams;
  meal.shoppingGrams.forEach((name, grams) {
    if (grams <= 0) return;
    if (name == plannedSideShoppingKey) {
      sideGrams = grams;
      return;
    }
    for (final food in state.allFoods) {
      if (food.name == name) {
        state.addFood(food, grams, 'גרם', fromHome: true);
        loggedCalories += food.caloriesFor('גרם', grams);
        loggedFoods++;
        return;
      }
    }
  });
  if (loggedFoods == 0) return 0;
  final side = sideGrams;
  final remainder = meal.calories - loggedCalories;
  if (side != null && remainder > 0) {
    state.addPlannedSide(name: 'סלט ירקות', calories: remainder, grams: side);
    loggedCalories += remainder;
  }
  return loggedCalories;
}

String plannedMealTitle(PlannedMeal meal) => switch (meal.title) {
      'בוקר' => 'ארוחת בוקר',
      'צהריים' => 'ארוחת צהריים',
      'ערב' => 'ארוחת ערב',
      final other => other,
    };
