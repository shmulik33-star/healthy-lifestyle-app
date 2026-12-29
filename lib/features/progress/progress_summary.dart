import '../../shared/models/app_state.dart';

/// What the user actually did over the last 7 logical days (today
/// included). Days come from `dayKeyAt` (rule #3), never raw midnight.
class WeeklySummary {
  const WeeklySummary({
    required this.mealDays,
    required this.workoutDays,
    required this.weighIns,
    required this.loggedToday,
  });

  final int mealDays;
  final int workoutDays;
  final int weighIns;
  final bool loggedToday;

  bool get isEmpty => mealDays == 0 && workoutDays == 0 && weighIns == 0;

  static WeeklySummary of(AppState state, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final days = <String>{
      for (var i = 0; i < 7; i++)
        state.dayKeyAt(current.subtract(Duration(days: i))),
    };
    final todayKey = state.dayKeyAt(current);

    final mealKeys = {
      for (final meal in state.meals) state.dayKeyAt(meal.time),
    }..retainWhere(days.contains);

    final workoutKeys = {
      for (final log in state.workoutSetLogs)
        if (log.completed && !log.isWarmup) log.dayKey,
    }..retainWhere(days.contains);
    if (state.workoutCompleted) workoutKeys.add(todayKey);

    final weighIns = state.weights
        .map((w) => state.dayKeyAt(w.date))
        .where(days.contains)
        .toSet()
        .length;

    return WeeklySummary(
      mealDays: mealKeys.length,
      workoutDays: workoutKeys.length,
      weighIns: weighIns,
      loggedToday: mealKeys.contains(todayKey),
    );
  }

  /// One small, doable next step -- never a reprimand.
  String nextStep({required bool hasAnyWeight}) {
    if (!hasAnyWeight) return 'שקילה ראשונה תתן לך גרף להסתכל עליו.';
    if (!loggedToday) return 'תעד את הארוחה הבאה שלך, זה כל מה שצריך להיום.';
    if (workoutDays == 0) return 'אימון קצר אחד השבוע יזיז את המחט.';
    if (weighIns == 0) return 'שקילה אחת השבוע תשלים את התמונה.';
    return 'יופי של שבוע. המשך כך.';
  }
}
