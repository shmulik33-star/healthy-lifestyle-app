import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:healthy_lifestyle_stage9/features/progress/progress_screen.dart';
import 'package:healthy_lifestyle_stage9/features/progress/weight_chart.dart';
import 'package:healthy_lifestyle_stage9/shared/models/app_state.dart';

void main() {
  progressEncouragementTests();
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Widget wrap(AppState state) => MaterialApp(
        home: AppStateScope(state: state, child: ProgressScreen(state: state)),
      );

  testWidgets('the steps row is dropped from the progress screen per feedback', (tester) async {
    await tester.pumpWidget(wrap(AppState()));
    expect(find.text('צעדים'), findsNothing);
  });

  testWidgets(
    'the consistency score no longer changes with steps -- it stays fixed '
    'once nutrition, workout and water are, regardless of the steps count',
    (tester) async {
      final state = AppState()..steps = 0;
      await tester.pumpWidget(wrap(state));
      final scoreWithNoSteps = tester.widget<Text>(find.byKey(const Key('consistency_score'))).data;

      state.steps = state.stepsTarget;
      // Rebuild the tree directly rather than relying on notifyListeners --
      // `steps` is a plain field with no custom setter, so nothing notifies
      // on assignment; a fresh build re-reads the field either way.
      await tester.pumpWidget(wrap(state));
      final scoreWithFullSteps =
          tester.widget<Text>(find.byKey(const Key('consistency_score'))).data;

      expect(scoreWithFullSteps, scoreWithNoSteps);
    },
  );
}

void progressEncouragementTests() {
  Widget wrap(AppState state) => MaterialApp(
        home: AppStateScope(state: state, child: ProgressScreen(state: state)),
      );

  group('encouraging progress screen', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    testWidgets('empty state shows no 0% and one clear action', (tester) async {
      await tester.pumpWidget(wrap(AppState()));

      expect(find.textContaining('0%'), findsNothing);
      expect(find.text('היום רק מתחילים'), findsOneWidget);
      expect(find.byKey(const Key('add_first_weight')), findsOneWidget);
      expect(find.byKey(const Key('weight_chart')), findsNothing);
      expect(find.byKey(const Key('next_step')), findsOneWidget);
    });

    testWidgets('weigh-ins draw the chart and count in the weekly summary',
        (tester) async {
      final state = AppState();
      state.addWeight(90);
      await tester.pumpWidget(wrap(state));

      expect(find.byKey(const Key('weight_chart')), findsOneWidget);
      expect(find.byKey(const Key('add_first_weight')), findsNothing);
      expect(find.textContaining('שקלת את עצמך 1 פעמים'), findsOneWidget);
    });
  });

  test('chart points keep chronological order and stay inside the box', () {
    final entries = [
      WeightEntry(DateTime(2026, 12, 20), 92),
      WeightEntry(DateTime(2026, 12, 10), 95),
      WeightEntry(DateTime(2026, 12, 25), 90),
    ]..sort((a, b) => a.date.compareTo(b.date));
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

  test('a single weigh-in is centered and does not divide by zero', () {
    final pts = WeightChartPainter(
      [WeightEntry(DateTime(2026, 12, 25), 90)],
      line: Colors.red,
      grid: Colors.grey,
    ).points(const Size(300, 150));
    expect(pts.single.dx, 150);
    expect(pts.single.dy.isFinite, isTrue);
  });
}
