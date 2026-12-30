import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:healthy_lifestyle_stage9/features/progress/progress_screen.dart';
import 'package:healthy_lifestyle_stage9/features/progress/progress_summary.dart';
import 'package:healthy_lifestyle_stage9/features/progress/weight_chart.dart';
import 'package:healthy_lifestyle_stage9/shared/models/app_state.dart';
import 'package:healthy_lifestyle_stage9/shared/models/food.dart';

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

MealEntry _meal(DateTime time) => MealEntry(
      foodId: 'x',
      name: 'x',
      quantity: 1,
      unit: 'מנה',
      grams: 100,
      calories: 100,
      protein: 1,
      carbs: 1,
      fat: 1,
      type: KosherFoodType.pareve,
      time: time,
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Widget wrap(AppState state, {ValueChanged<int>? onNavigate}) => MaterialApp(
        home: AppStateScope(
          state: state,
          child: ProgressScreen(state: state, onNavigate: onNavigate),
        ),
      );

  group('progress screen', () {
    testWidgets('empty state: no 0%, one clear action, a streak to start', (tester) async {
      _tall(tester);
      await tester.pumpWidget(wrap(AppState()));

      expect(find.text('ההתקדמות שלך'), findsOneWidget);
      expect(find.textContaining('0%'), findsNothing);
      expect(find.byKey(const Key('add_first_weight')), findsOneWidget);
      expect(find.byKey(const Key('weight_chart')), findsNothing);
      expect(find.text('מתחילים רצף חדש היום'), findsOneWidget);
      expect(find.byKey(const Key('next_step')), findsOneWidget);
    });

    testWidgets('weigh-ins draw the chart and read "פעם אחת", not "1 פעמים"', (tester) async {
      _tall(tester);
      final state = AppState()..targetWeight = 80;
      state.addWeight(90);
      await tester.pumpWidget(wrap(state));

      expect(find.byKey(const Key('weight_chart')), findsOneWidget);
      expect(find.byKey(const Key('add_first_weight')), findsNothing);
      expect(find.text('שקלת את עצמך פעם אחת'), findsOneWidget);
      expect(find.textContaining('1 פעמים'), findsNothing);
      expect(find.text('יעד 80 ק״ג'), findsOneWidget);
    });

    testWidgets('weight loss shows the change since the start and progress toward the goal', (tester) async {
      _tall(tester);
      final state = AppState()..targetWeight = 80;
      state.weights
        ..add(WeightEntry(DateTime.now().subtract(const Duration(days: 20)), 100))
        ..add(WeightEntry(DateTime.now(), 95));
      state.currentWeight = 95;
      await tester.pumpWidget(wrap(state));

      expect(find.textContaining('ירידה של 5.0 ק״ג מההתחלה'), findsOneWidget);
      // 5 of the 20 kg between start and goal.
      expect(tester.widget<Text>(find.byKey(const Key('goal_percent'))).data, '25%');
    });

    testWidgets('the next-step button opens the weigh-in dialog when that is the step', (tester) async {
      _tall(tester);
      await tester.pumpWidget(wrap(AppState()));
      await tester.tap(find.byKey(const Key('next_step')));
      await tester.pumpAndSettle();
      expect(find.text('הוסף שקילה'), findsWidgets);
      expect(find.text('משקל בק״ג'), findsOneWidget);
    });

    testWidgets('the next-step button sends a nutrition step to the nutrition tab', (tester) async {
      _tall(tester);
      final state = AppState();
      state.addWeight(90);
      final visited = <int>[];
      await tester.pumpWidget(wrap(state, onNavigate: visited.add));
      await tester.tap(find.byKey(const Key('next_step')));
      expect(visited, [1]);
    });
  });

  group('wording helpers', () {
    test('times and days read naturally in Hebrew', () {
      expect(timesLabel(1), 'פעם אחת');
      expect(timesLabel(2), 'פעמיים');
      expect(timesLabel(5), '5 פעמים');
      expect(daysLabel(1), 'ביום אחד');
      expect(daysLabel(2), 'ביומיים');
      expect(daysLabel(4), 'ב־4 ימים');
    });
  });

  group('logging streak', () {
    // Noon, so the logical day is unambiguous whatever the day start is.
    final now = DateTime(2026, 12, 30, 12);

    test('no meals means no streak and seven empty days', () {
      final streak = LoggingStreak.of(AppState(), now: now);
      expect(streak.days, 0);
      expect(streak.lastSeven, hasLength(7));
      expect(streak.lastSeven.every((d) => !d.done), isTrue);
      expect(streak.lastSeven.last.isToday, isTrue);
    });

    test('consecutive days count, and a gap ends the streak', () {
      final state = AppState();
      for (final back in [0, 1, 2, 4]) {
        state.meals.add(_meal(DateTime(2026, 12, 30 - back, 12)));
      }
      final streak = LoggingStreak.of(state, now: now);
      expect(streak.days, 3);
      expect(streak.lastSeven.map((d) => d.done).toList(),
          [false, false, true, false, true, true, true]);
    });

    test('a streak is not broken just because today has no meal yet', () {
      final state = AppState();
      for (final back in [1, 2]) {
        state.meals.add(_meal(DateTime(2026, 12, 30 - back, 12)));
      }
      expect(LoggingStreak.of(state, now: now).days, 2);
    });
  });

  group('weight chart', () {
    test('points keep chronological order and stay inside the box', () {
      final entries = [
        WeightEntry(DateTime(2026, 12, 10), 95),
        WeightEntry(DateTime(2026, 12, 20), 92),
        WeightEntry(DateTime(2026, 12, 25), 90),
      ];
      final pts = WeightChartPainter(entries, line: Colors.red, grid: Colors.grey)
          .points(const Size(300, 150));
      expect(pts[0].dx, lessThan(pts[1].dx));
      expect(pts[1].dx, lessThan(pts[2].dx));
      expect(pts[0].dy, lessThan(pts[2].dy)); // heaviest is highest
      for (final p in pts) {
        expect(p.dx, inInclusiveRange(0, 300));
        expect(p.dy, inInclusiveRange(0, 150));
      }
    });

    test('the goal line is always inside the chart, even far from the weights', () {
      final painter = WeightChartPainter(
        [WeightEntry(DateTime(2026, 12, 10), 100), WeightEntry(DateTime(2026, 12, 20), 95)],
        line: Colors.red,
        grid: Colors.grey,
        target: 80,
      );
      const size = Size(300, 150);
      expect(painter.targetY(size), inInclusiveRange(0, 150));
      // The goal is lighter than every weigh-in, so it is the lowest line.
      expect(painter.targetY(size), greaterThan(painter.points(size).last.dy));
    });

    test('a single weigh-in is centered and does not divide by zero', () {
      final pts = WeightChartPainter(
        [WeightEntry(DateTime(2026, 12, 25), 90)],
        line: Colors.red,
        grid: Colors.grey,
      ).points(const Size(300, 150));
      expect(pts.single.dx, 150);
      expect(pts.single.dy.isFinite, isTrue);
    });
  });
}
