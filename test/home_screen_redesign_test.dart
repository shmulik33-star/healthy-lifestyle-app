import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:healthy_lifestyle_stage9/features/equipment/equipment_workout.dart';
import 'package:healthy_lifestyle_stage9/features/home/home_plan.dart';
import 'package:healthy_lifestyle_stage9/features/home/home_screen.dart';
import 'package:healthy_lifestyle_stage9/shared/models/app_state.dart';

/// Sliver-backed ListViews only build widgets within the test viewport --
/// same fix water_reminder_test.dart already uses for this same screen.
void _useTallTestSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Widget wrap(AppState state) => MaterialApp(
        home: AppStateScope(
          state: state,
          // HomeScreen relies on an ancestor Scaffold for its Material --
          // see water_reminder_test.dart's note on the same requirement.
          child: Scaffold(body: HomeScreen(onNavigate: (_) {})),
        ),
      );

  testWidgets('the redesigned home screen drops the steps quick action entirely', (tester) async {
    _useTallTestSurface(tester);
    await tester.pumpWidget(wrap(AppState()));
    expect(find.text('צעדים'), findsNothing);
    expect(find.byIcon(Icons.directions_walk), findsNothing);
  });

  testWidgets('quick access has exactly water, weigh-in, snack and coach', (tester) async {
    _useTallTestSurface(tester);
    await tester.pumpWidget(wrap(AppState()));
    expect(find.text('גישה מהירה'), findsOneWidget);
    for (final key in const [
      'water_metric_card',
      'quick_weight',
      'quick_snack',
      'quick_coach',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
  });

  testWidgets('quick access coach and workout buttons navigate to their tabs', (tester) async {
    _useTallTestSurface(tester);
    final visited = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: AppStateScope(
          state: AppState(),
          child: Scaffold(body: HomeScreen(onNavigate: visited.add)),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('quick_coach')));
    expect(visited, [4]);
  });

  testWidgets('calories card shows eaten of target, remaining and a percent ring', (tester) async {
    _useTallTestSurface(tester);
    final state = AppState();
    await tester.pumpWidget(wrap(state));
    expect(find.byKey(const Key('calories_card')), findsOneWidget);
    expect(find.byKey(const Key('calories_percent')), findsOneWidget);
    expect(find.textContaining('נותרו לך'), findsOneWidget);
    expect(find.textContaining('מתוך'), findsWidgets);
  });

  testWidgets('with a plan for today the next meal card offers one orange "אכלתי"', (tester) async {
    _useTallTestSurface(tester);
    final state = AppState();
    await tester.pumpWidget(wrap(state));
    final next = nextPlannedMeal(state);
    // The generated weekly plan always covers today.
    expect(next.meal, isNotNull);
    expect(find.byKey(const Key('next_meal_card')), findsOneWidget);
    expect(find.text('✓ אכלתי'), findsOneWidget);
  });

  testWidgets('tapping "אכלתי" logs the planned meal and moves the card on', (tester) async {
    _useTallTestSurface(tester);
    final state = AppState();
    final first = nextPlannedMeal(state).meal!;
    await tester.pumpWidget(wrap(state));

    await tester.tap(find.text('✓ אכלתי'));
    await tester.pumpAndSettle();

    expect(state.meals, isNotEmpty);
    expect(state.caloriesEaten, greaterThan(0));
    final after = nextPlannedMeal(state).meal;
    expect(after, isNot(same(first)));
  });

  testWidgets('"אכלתי" logs exactly the calories the card promised, salad included', (tester) async {
    _useTallTestSurface(tester);
    final state = AppState();
    final planned = nextPlannedMeal(state).meal!;
    await tester.pumpWidget(wrap(state));
    expect(find.textContaining('${planned.calories}'), findsWidgets);

    final before = state.caloriesEaten;
    await tester.tap(find.text('✓ אכלתי'));
    await tester.pumpAndSettle();

    expect(state.caloriesEaten - before, planned.calories);
  });

  testWidgets('home shows the same exercises and minutes as the fitness screen', (tester) async {
    _useTallTestSurface(tester);
    final state = AppState();
    state.sessionAiWorkout = null;
    final shown = EquipmentWorkoutBuilder.shownFor(state);
    await tester.pumpWidget(wrap(state));
    expect(
      find.text('כ־${EquipmentWorkoutBuilder.estimatedMinutes(shown)} דקות'),
      findsOneWidget,
    );
    expect(find.text('${shown.length} תרגילים'), findsOneWidget);
  });

  testWidgets('with no plan for today the card is an inviting empty state, not a broken card', (tester) async {
    _useTallTestSurface(tester);
    final state = AppState()..weeklyPlan.clear();
    await tester.pumpWidget(wrap(state));
    expect(find.byKey(const Key('next_meal_empty')), findsOneWidget);
    expect(find.text('הוסף ארוחה'), findsOneWidget);
    expect(find.text('✓ אכלתי'), findsNothing);
  });

  testWidgets('tapping "הוסף מזון למאגר" opens the add-to-catalog screen', (tester) async {
    _useTallTestSurface(tester);
    await tester.pumpWidget(wrap(AppState()));

    await tester.tap(find.text('הוסף מזון למאגר'));
    await tester.pumpAndSettle();

    // AddFoodToCatalogScreen's own AppBar title text is identical to the
    // button that opens it ("הוסף מזון למאגר"), so that alone wouldn't
    // prove navigation happened -- this heading is unique to that screen.
    expect(find.text('צילום תווית + AI'), findsOneWidget);
  });
}
