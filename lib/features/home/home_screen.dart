import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/design_tokens.dart';
import '../../shared/models/app_state.dart';
import '../../shared/models/food.dart';
import '../kosher/kosher_card.dart';
import '../equipment/equipment_workout.dart';
import '../nutrition/add_food_to_catalog_screen.dart';
import '../nutrition/add_meal_sheet.dart';
import '../profile/profile_screen.dart';
import '../progress/progress_screen.dart';
import 'home_plan.dart';

/// "Energetic/playful" home screen -- the direction the product owner
/// picked out of three mockup options drafted for this redesign (saturated
/// accent colors per action, soft background blobs, bold Rubik display
/// type). See app/shell.dart for the matching floating bottom nav bar.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onNavigate});

  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    if (state.pendingOpenProfileAfterOnboarding) {
      state.pendingOpenProfileAfterOnboarding = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => AppStateScope(state: state, child: const ProfileScreen()),
          ),
        );
      });
    }
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final now = DateTime.now();
        final next = nextPlannedMeal(state, now: now);
        return Container(
          color: FitDesign.cream,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
            children: [
              _header(context, state, now),
              const SizedBox(height: 18),
              _CaloriesCard(state: state),
              const SizedBox(height: FitDesign.cardGap),
              _nextMealCard(context, state, next),
              const SizedBox(height: FitDesign.cardGap),
              _workoutCard(context, state),
              const SizedBox(height: 22),
              Text(
                'גישה מהירה',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: FitDesign.textDark,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 12),
              _quickAccess(context, state),
              const SizedBox(height: 22),
              const KosherCard(),
              const SizedBox(height: FitDesign.cardGap),
              _recommendationCard(state),
              const SizedBox(height: 8),
              Center(
                child: TextButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => AppStateScope(
                        state: state,
                        child: AddFoodToCatalogScreen(state: state),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.add_box_outlined,
                      color: FitDesign.textMuted),
                  label: const Text(
                    'הוסף מזון למאגר',
                    style: TextStyle(
                      color: FitDesign.textMuted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _header(BuildContext context, AppState state, DateTime now) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                state.firstName.isEmpty ? 'היי 👋' : 'היי, ${state.firstName} 👋',
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 28,
                  color: FitDesign.textDark,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'היום שלך • ${hebrewDayAndDate(state.logicalDayDateAt(now))}',
                style: const TextStyle(
                  fontSize: 14,
                  color: FitDesign.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        InkWell(
          key: const Key('home_profile_button'),
          borderRadius: BorderRadius.circular(26),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) =>
                  AppStateScope(state: state, child: const ProfileScreen()),
            ),
          ),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: FitDesign.cardShadow,
            ),
            child: const Icon(Icons.person_outline, color: FitDesign.teal),
          ),
        ),
      ],
    );
  }

  Widget _nextMealCard(BuildContext context, AppState state, NextMealResult next) {
    final meal = next.meal;
    if (meal == null) {
      return Container(
        key: const Key('next_meal_empty'),
        padding: const EdgeInsets.all(20),
        decoration: FitDesign.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                FitDesign.iconBadge(Icons.restaurant_outlined,
                    FitDesign.orangeSoft, FitDesign.orange),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    next.allDone ? 'סיימת את התפריט להיום 🎉' : 'הארוחה הבאה',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                      color: FitDesign.textDark,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              next.allDone
                  ? 'אפשר עדיין לתעד עוד משהו אם אכלת.'
                  : 'עוד אין תפריט להיום. אפשר לבנות תפריט שבועי, או פשוט לתעד מה אכלת.',
              style: const TextStyle(color: FitDesign.textMuted, height: 1.4),
            ),
            const SizedBox(height: 14),
            _eatenButton(
              label: 'הוסף ארוחה',
              icon: Icons.add,
              onPressed: () => _openAddMeal(context, state),
            ),
          ],
        ),
      );
    }
    return Container(
      key: const Key('next_meal_card'),
      padding: const EdgeInsets.all(20),
      decoration: FitDesign.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FitDesign.iconBadge(Icons.restaurant_outlined,
                  FitDesign.orangeSoft, FitDesign.orange),
              const SizedBox(width: 12),
              const Text(
                'הארוחה הבאה',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                  color: FitDesign.textDark,
                ),
              ),
              const Spacer(),
              FitDesign.chip(plannedMealTitle(meal), FitDesign.tealSoft,
                  FitDesign.teal),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            meal.description,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: FitDesign.textDark,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FitDesign.chip('${FitDesign.number(meal.calories)} קק״ל',
                  FitDesign.orangeSoft, FitDesign.orange),
              FitDesign.chip('${meal.protein.round()} גרם חלבון',
                  FitDesign.greenSoft, FitDesign.green),
            ],
          ),
          const SizedBox(height: 16),
          _eatenButton(
            label: '✓ אכלתי',
            icon: null,
            onPressed: () => _eatPlanned(context, state, meal),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => _openAddMeal(context, state),
              child: const Text(
                'אכלתי משהו אחר',
                style: TextStyle(
                  color: FitDesign.textMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _eatenButton({
    required String label,
    required IconData? icon,
    required VoidCallback onPressed,
  }) =>
      SizedBox(
        width: double.infinity,
        height: 54,
        child: FilledButton(
          key: const Key('home_main_action'),
          style: FilledButton.styleFrom(
            backgroundColor: FitDesign.orange,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            textStyle:
                const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          onPressed: onPressed,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon), const SizedBox(width: 6)],
              Text(label),
            ],
          ),
        ),
      );

  void _openAddMeal(BuildContext context, AppState state) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) =>
            AppStateScope(state: state, child: const AddMealSheet()),
      );

  void _eatPlanned(BuildContext context, AppState state, PlannedMeal meal) {
    final loggedCalories = logPlannedMeal(state, meal);
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    if (loggedCalories == 0) {
      messenger.showSnackBar(const SnackBar(
        content: Text('לא הצלחתי לתעד את המנה אוטומטית, אפשר להוסיף אותה ידנית.'),
      ));
      _openAddMeal(context, state);
      return;
    }
    messenger.showSnackBar(SnackBar(
      content: Text('תועד: ${plannedMealTitle(meal)} · $loggedCalories קק״ל'),
      duration: const Duration(seconds: 2),
    ));
  }

  Widget _workoutCard(BuildContext context, AppState state) {
    // Same exercise list and minutes formula as the fitness screen.
    final workout = EquipmentWorkoutBuilder.shownFor(state);
    final minutes = EquipmentWorkoutBuilder.estimatedMinutes(workout);
    final groups = {for (final e in workout) e.muscleGroup}.join(' + ');
    return Container(
      key: const Key('workout_card'),
      padding: const EdgeInsets.all(20),
      decoration: FitDesign.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FitDesign.iconBadge(Icons.fitness_center, FitDesign.tealSoft,
                  FitDesign.teal),
              const SizedBox(width: 12),
              const Text(
                'אימון היום',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                  color: FitDesign.textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (state.workoutCompleted)
            const Text(
              'האימון של היום הושלם. כל הכבוד! 💪',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: FitDesign.green,
              ),
            )
          else if (workout.isEmpty)
            const Text(
              'עוד אין אימון להיום. סמן ציוד זמין בפרופיל ונבנה לך אימון.',
              style: TextStyle(color: FitDesign.textMuted, height: 1.4),
            )
          else ...[
            Text(
              groups,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 18,
                color: FitDesign.textDark,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FitDesign.chip('כ־$minutes דקות', FitDesign.tealSoft,
                    FitDesign.teal),
                FitDesign.chip('${workout.length} תרגילים',
                    FitDesign.orangeSoft, FitDesign.orange),
              ],
            ),
          ],
          if (!state.workoutCompleted && workout.isNotEmpty) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton(
                key: const Key('start_workout'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: FitDesign.teal,
                  side: const BorderSide(color: FitDesign.teal, width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800),
                ),
                onPressed: () => onNavigate(2),
                child: const Text('התחל אימון'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _quickAccess(BuildContext context, AppState state) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _QuickCircle(
          key: const Key('water_metric_card'),
          icon: Icons.water_drop_outlined,
          label: 'מים',
          background: FitDesign.tealSoft,
          foreground: FitDesign.teal,
          onTap: () => _addWater(context, state),
        ),
        _QuickCircle(
          key: const Key('quick_weight'),
          icon: Icons.monitor_weight_outlined,
          label: 'שקילה',
          background: FitDesign.greenSoft,
          foreground: FitDesign.green,
          onTap: () => showAddWeightDialog(context, state),
        ),
        _QuickCircle(
          key: const Key('quick_snack'),
          icon: Icons.cookie_outlined,
          label: 'נשנוש',
          background: FitDesign.orangeSoft,
          foreground: FitDesign.orange,
          onTap: () => _snack(context, state),
        ),
        _QuickCircle(
          key: const Key('quick_coach'),
          icon: Icons.smart_toy_outlined,
          label: 'מאמן AI',
          background: FitDesign.tealSoft,
          foreground: FitDesign.teal,
          onTap: () => onNavigate(4),
        ),
      ],
    );
  }

  Widget _recommendationCard(AppState state) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: FitDesign.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FitDesign.iconBadge(Icons.lightbulb_outline,
                  FitDesign.orangeSoft, FitDesign.orange,
                  size: 34),
              const SizedBox(width: 10),
              const Text(
                'ההמלצה שלי עכשיו',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: FitDesign.textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            state.coachResponse('מה כדאי לי לאכול עכשיו?'),
            style: const TextStyle(
              fontSize: 13.5,
              color: FitDesign.textMuted,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry
                  in state.smartFoodSuggestions.take(3).toList().asMap().entries)
                _SuggestionChip(text: entry.value, colorIndex: entry.key),
            ],
          ),
        ],
      ),
    );
  }

  void _addWater(BuildContext context, AppState state) {
    final before = state.waterCups;
    state.addWater();
    final reachedGoal = before < state.waterTarget && state.waterCups >= state.waterTarget;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            reachedGoal
                ? 'מעולה! הגעת ליעד המים היומי שלך 💧'
                : 'נוספה כוס מים · ${state.waterCups}/${state.waterTarget}',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _snack(BuildContext context, AppState state) {
    final suggestions = state.smartSnackSuggestions;
    // Guards against a double-tap (or a slow frame before the sheet pops)
    // logging the same snack twice -- addFood has no Undo, so this closure
    // flag makes the first tap win and ignores any tap after it.
    var handled = false;
    showModalBottomSheet<void>(
      context: context,
      // The app uses go_router's StatefulShellRoute (a separate nested
      // Navigator per tab) -- see CLAUDE.md golden rule #14. This sheet is
      // opened from the home tab's own context, so it must stay on that
      // tab's Navigator rather than the default root one.
      useRootNavigator: false,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          // Without this, a Column sized to its content (mainAxisSize.min)
          // inside a fixed-height modal sheet just clips silently past the
          // screen edge on a short phone -- no error, no scrollbar, the
          // later suggestions are simply gone. Reported after "בא לי
          // לנשנש" only ever showed one suggestion on a real device.
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: .05), blurRadius: 16, offset: const Offset(0, 6)),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.cookie_outlined, color: AppTheme.warmMuted, size: 20),
                    const SizedBox(width: 8),
                    const Text(
                      'מה אפשר לנשנש?',
                      style: TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w800, fontSize: 16, color: AppTheme.ink),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (suggestions.isEmpty)
                  const Text(
                    'לא מצאתי כרגע נשנוש מתאים.',
                    style: TextStyle(fontSize: 13, color: Color(0xFF5A4E3E), fontWeight: FontWeight.w600, height: 1.5),
                  )
                else
                  for (final food in suggestions) ...[
                    _SnackOptionTile(
                      key: Key('snack_option_${food.id}'),
                      food: food,
                      onTap: () {
                        if (handled) return;
                        handled = true;
                        _addSnack(context, sheetContext, state, food);
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Same "no Undo" pattern as _addWater above: addFood doesn't hand back a
  // MealEntry to undo against, so a snack tap is a one-way quick-log, same
  // as adding a cup of water.
  void _addSnack(
    BuildContext context,
    BuildContext sheetContext,
    AppState state,
    FoodItem food,
  ) {
    final portion = food.defaultPortion;
    state.addFood(food, portion.quantity, portion.unit, fromHome: true);
    Navigator.pop(sheetContext);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'נוסף מהיר: ${food.name} · ${_portionLabel(food)} · '
            '${food.caloriesFor(portion.unit, portion.quantity)} קל׳',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
  }
}

/// 'יחידה · 50 גרם' / '100 גרם' -- the unit and grams a snack tap will
/// actually log, so the calories next to it are never a mystery number.
String _portionLabel(FoodItem food) {
  final portion = food.defaultPortion;
  final grams = portion.grams.round();
  if (portion.unit == 'גרם' || portion.unit == 'גרמים') {
    return '$grams גרם';
  }
  final quantity = portion.quantity == portion.quantity.roundToDouble()
      ? portion.quantity.round().toString()
      : portion.quantity.toString();
  final unitLabel = portion.quantity == 1 ? portion.unit : '$quantity ${portion.unit}';
  return '$unitLabel · $grams גרם';
}

class _SnackOptionTile extends StatelessWidget {
  const _SnackOptionTile({super.key, required this.food, required this.onTap});

  final FoodItem food;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final portion = food.defaultPortion;
    final calories = food.caloriesFor(portion.unit, portion.quantity);
    final protein = food.proteinFor(portion.unit, portion.quantity);
    return Material(
      color: AppTheme.softMint,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      food.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w700, fontSize: 14, color: AppTheme.ink),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_portionLabel(food)} · $calories קל׳ · ${protein.toStringAsFixed(protein == protein.roundToDouble() ? 0 : 1)} גרם חלבון',
                      style: TextStyle(fontSize: 12, color: AppTheme.warmMuted, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.add_circle_outline, color: AppTheme.mint, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

/// Colored chip for a food suggestion in the recommendation card -- rotates
/// through the coral/teal/lavender accents so the row reads as playful
/// rather than a flat list.
class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({required this.text, required this.colorIndex});
  final String text;
  final int colorIndex;

  static const _backgrounds = [Color(0xFFFFF3E4), Color(0xFFEAF6FF), Color(0xFFF3EEFF)];
  static const _foregrounds = [Color(0xFFB4620E), Color(0xFF1878A8), Color(0xFF6A4FC7)];

  @override
  Widget build(BuildContext context) {
    final i = colorIndex % _backgrounds.length;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: _backgrounds[i], borderRadius: BorderRadius.circular(999)),
      child: Text(text, style: TextStyle(color: _foregrounds[i], fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }
}

/// Calories hero: big "eaten of target", remaining, progress ring with a
/// percentage, then protein and water bars.
class _CaloriesCard extends StatelessWidget {
  const _CaloriesCard({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final eaten = state.caloriesEaten;
    final target = state.calorieTarget;
    final progress = target <= 0 ? 0.0 : (eaten / target).clamp(0.0, 1.0);
    final remaining = target - eaten;
    final proteinProgress = state.proteinTarget <= 0
        ? 0.0
        : (state.proteinEaten / state.proteinTarget).clamp(0.0, 1.0);
    final waterTarget = state.waterTarget <= 0 ? 1 : state.waterTarget;
    return Container(
      key: const Key('calories_card'),
      padding: const EdgeInsets.all(20),
      decoration: FitDesign.card,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'קלוריות',
                      style: TextStyle(
                        color: FitDesign.textMuted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      FitDesign.number(eaten),
                      key: const Key('calories_eaten'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 40,
                        color: FitDesign.textDark,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'מתוך ${FitDesign.number(target)} קק״ל',
                      style: const TextStyle(
                        color: FitDesign.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FitDesign.chip(
                      remaining > 0
                          ? 'נותרו לך ${FitDesign.number(remaining)}'
                          : 'הגעת ליעד היומי',
                      FitDesign.tealSoft,
                      FitDesign.teal,
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 96,
                height: 96,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 96,
                      height: 96,
                      child: CircularProgressIndicator(
                        value: 1,
                        strokeWidth: 10,
                        color: FitDesign.track,
                      ),
                    ),
                    SizedBox(
                      width: 96,
                      height: 96,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 10,
                        strokeCap: StrokeCap.round,
                        color: FitDesign.teal,
                        backgroundColor: Colors.transparent,
                      ),
                    ),
                    Text(
                      '${(progress * 100).round()}%',
                      key: const Key('calories_percent'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 22,
                        color: FitDesign.textDark,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _bar(
            'חלבון',
            '${state.proteinEaten.round()}/${state.proteinTarget} גרם',
            proteinProgress,
            FitDesign.orange,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const SizedBox(
                width: 56,
                child: Text(
                  'מים',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: FitDesign.textDark,
                  ),
                ),
              ),
              Expanded(
                child: Wrap(
                  spacing: 3,
                  runSpacing: 2,
                  children: [
                    for (var i = 0; i < waterTarget; i++)
                      Icon(
                        i < state.waterCups
                            ? Icons.water_drop
                            : Icons.water_drop_outlined,
                        size: 20,
                        color: i < state.waterCups
                            ? FitDesign.teal
                            : FitDesign.track,
                      ),
                  ],
                ),
              ),
              Text(
                '${state.waterCups}/${state.waterTarget}',
                style: const TextStyle(
                  color: FitDesign.textMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static Widget _bar(String label, String value, double progress, Color color) =>
      Row(
        children: [
          SizedBox(
            width: 56,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: FitDesign.textDark,
              ),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 10,
                color: color,
                backgroundColor: FitDesign.track,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            value,
            style: const TextStyle(
              color: FitDesign.textMuted,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
        ],
      );
}

/// Round quick-access button with a pastel background and a label below.
class _QuickCircle extends StatelessWidget {
  const _QuickCircle({
    super.key,
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        width: 72,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: background,
                shape: BoxShape.circle,
                boxShadow: FitDesign.cardShadow,
              ),
              child: Icon(icon, color: foreground, size: 28),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: FitDesign.textDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
