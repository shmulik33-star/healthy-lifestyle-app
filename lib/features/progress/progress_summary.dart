import '../../core/theme/design_tokens.dart';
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
  String nextStep({required bool hasAnyWeight}) =>
      nextAction(hasAnyWeight: hasAnyWeight).text;

  /// The next small step plus where it leads, so the screen can make it a
  /// real button instead of a sentence.
  NextAction nextAction({required bool hasAnyWeight}) {
    if (!hasAnyWeight) {
      return const NextAction(
          'שקילה ראשונה תתן לך גרף להסתכל עליו.', NextActionTarget.weigh);
    }
    if (!loggedToday) {
      return const NextAction(
          'תעד את הארוחה הבאה שלך, זה כל מה שצריך להיום.',
          NextActionTarget.nutrition);
    }
    if (workoutDays == 0) {
      return const NextAction(
          'אימון קצר אחד השבוע יזיז את המחט.', NextActionTarget.fitness);
    }
    if (weighIns == 0) {
      return const NextAction(
          'שקילה אחת השבוע תשלים את התמונה.', NextActionTarget.weigh);
    }
    return const NextAction('יופי של שבוע. המשך כך.', NextActionTarget.none);
  }
}

enum NextActionTarget { weigh, nutrition, fitness, none }

class NextAction {
  const NextAction(this.text, this.target);
  final String text;
  final NextActionTarget target;
}

/// "פעם אחת" / "פעמיים" / "5 פעמים".
String timesLabel(int n) => switch (n) {
      1 => 'פעם אחת',
      2 => 'פעמיים',
      _ => '$n פעמים',
    };

/// "ביום אחד" / "ביומיים" / "ב־5 ימים".
String daysLabel(int n) => switch (n) {
      1 => 'ביום אחד',
      2 => 'ביומיים',
      _ => 'ב־$n ימים',
    };

/// Consecutive logical days with at least one logged meal.
///
/// A streak is not broken just because today has no meal yet: counting
/// starts from today if something is logged, else from yesterday.
class LoggingStreak {
  const LoggingStreak({required this.days, required this.lastSeven});

  /// Length of the current streak.
  final int days;

  /// Last 7 logical days, oldest first, ending today.
  final List<StreakDay> lastSeven;

  static LoggingStreak of(AppState state, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final today = state.logicalDayDateAt(current);
    final logged = {for (final m in state.meals) state.dayKeyAt(m.time)};

    // Noon avoids any day-start/DST edge: the key of that calendar day.
    String keyFor(int daysAgo) => state
        .dayKeyAt(DateTime(today.year, today.month, today.day - daysAgo, 12));
    DateTime dateFor(int daysAgo) =>
        DateTime(today.year, today.month, today.day - daysAgo, 12);

    var streak = 0;
    var offset = logged.contains(keyFor(0)) ? 0 : 1;
    while (streak < 3650 && logged.contains(keyFor(offset))) {
      streak++;
      offset++;
    }

    return LoggingStreak(
      days: streak,
      lastSeven: [
        for (var i = 6; i >= 0; i--)
          StreakDay(
            letter: hebrewWeekdayLetters[dateFor(i).weekday % 7],
            done: logged.contains(keyFor(i)),
            isToday: i == 0,
          ),
      ],
    );
  }
}

class StreakDay {
  const StreakDay({required this.letter, required this.done, required this.isToday});
  final String letter;
  final bool done;
  final bool isToday;
}
