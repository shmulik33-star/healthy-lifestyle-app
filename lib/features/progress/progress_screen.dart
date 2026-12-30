import 'package:flutter/material.dart';

import '../../core/theme/design_tokens.dart';
import '../../shared/models/app_state.dart';
import 'progress_summary.dart';
import 'weight_chart.dart';

/// Progress screen in the cream/teal/orange design language.
///
/// [onNavigate] switches bottom-nav tabs (0 home, 1 nutrition, 2 fitness,
/// 3 progress, 4 coach); the next-step button uses it. Without it (tests)
/// the button only acts when the step is a weigh-in.
class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key, required this.state, this.onNavigate});

  final AppState state;
  final ValueChanged<int>? onNavigate;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final summary = WeeklySummary.of(state);
        final streak = LoggingStreak.of(state);
        final history = ([...state.weights]
              ..sort((a, b) => b.date.compareTo(a.date)))
            .take(8)
            .toList();

        return Material(
          color: FitDesign.cream,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
            children: [
              const Text(
                'ההתקדמות שלך',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 28,
                  color: FitDesign.textDark,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'כל צעד קטן מקדם אותך למטרה',
                style: TextStyle(
                  fontSize: 14,
                  color: FitDesign.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 18),
              _weightCard(context),
              const SizedBox(height: FitDesign.cardGap),
              _weekCard(context, summary),
              const SizedBox(height: FitDesign.cardGap),
              _streakCard(streak),
              if (history.isNotEmpty) ...[
                const SizedBox(height: 22),
                const Text(
                  'היסטוריית שקילות',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: FitDesign.textDark,
                  ),
                ),
                const SizedBox(height: 10),
                for (final entry in history)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      decoration: FitDesign.card,
                      child: ListTile(
                        leading: FitDesign.iconBadge(
                            Icons.monitor_weight_outlined,
                            FitDesign.greenSoft,
                            FitDesign.green),
                        title: Text(
                          '${entry.weight.toStringAsFixed(1)} ק״ג',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(
                          '${entry.date.day}/${entry.date.month}/${entry.date.year}',
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }

  // ---- weight card ----------------------------------------------------

  Widget _weightCard(BuildContext context) {
    final sorted = [...state.weights]..sort((a, b) => a.date.compareTo(b.date));
    if (sorted.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: FitDesign.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'כאן יופיע גרף המשקל שלך.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 17,
                color: FitDesign.textDark,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('add_first_weight'),
              style: FilledButton.styleFrom(
                backgroundColor: FitDesign.orange,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onPressed: () => showAddWeightDialog(context, state),
              icon: const Icon(Icons.add),
              label: const Text('הוסף שקילה ראשונה'),
            ),
          ],
        ),
      );
    }

    final start = sorted.first.weight;
    final current = state.currentWeight > 0 ? state.currentWeight : sorted.last.weight;
    final target = state.targetWeight;
    final change = current - start;
    // Progress toward the goal, in whichever direction the goal points.
    final toGoal = target > 0 && (start - target).abs() > 0.05
        ? ((start - current) / (start - target)).clamp(0.0, 1.0)
        : null;
    final movedTowardGoal = target > 0
        ? (start > target ? change < -0.05 : change > 0.05)
        : change < -0.05;

    String changeText;
    if (change.abs() <= 0.05) {
      changeText = 'התחלת ב־${start.toStringAsFixed(1)} ק״ג';
    } else {
      final amount = change.abs().toStringAsFixed(1);
      changeText = change < 0
          ? 'ירידה של $amount ק״ג מההתחלה${movedTowardGoal ? ' 🎉' : ''}'
          : 'עלייה של $amount ק״ג מההתחלה${movedTowardGoal ? ' 🎉' : ''}';
    }

    return Container(
      key: const Key('weight_card'),
      padding: const EdgeInsets.all(20),
      decoration: FitDesign.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'משקל נוכחי',
                      style: TextStyle(
                        color: FitDesign.textMuted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${current.toStringAsFixed(current == current.roundToDouble() ? 0 : 1)} ק״ג',
                      key: const Key('current_weight'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 38,
                        color: FitDesign.textDark,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FitDesign.chip(
                      changeText,
                      movedTowardGoal ? FitDesign.greenSoft : FitDesign.tealSoft,
                      movedTowardGoal ? FitDesign.green : FitDesign.teal,
                    ),
                  ],
                ),
              ),
              if (toGoal != null)
                SizedBox(
                  width: 72,
                  height: 72,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const SizedBox(
                        width: 72,
                        height: 72,
                        child: CircularProgressIndicator(
                          value: 1,
                          strokeWidth: 8,
                          color: FitDesign.track,
                        ),
                      ),
                      SizedBox(
                        width: 72,
                        height: 72,
                        child: CircularProgressIndicator(
                          value: toGoal,
                          strokeWidth: 8,
                          strokeCap: StrokeCap.round,
                          color: FitDesign.teal,
                          backgroundColor: Colors.transparent,
                        ),
                      ),
                      Text(
                        '${(toGoal * 100).round()}%',
                        key: const Key('goal_percent'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                          color: FitDesign.textDark,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          WeightChart(entries: state.weights, target: target),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              key: const Key('add_weight_button'),
              onPressed: () => showAddWeightDialog(context, state),
              icon: const Icon(Icons.add, color: FitDesign.teal),
              label: const Text(
                'הוסף שקילה',
                style: TextStyle(
                  color: FitDesign.teal,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---- this week --------------------------------------------------------

  Widget _weekCard(BuildContext context, WeeklySummary summary) {
    final action = summary.nextAction(hasAnyWeight: state.weights.isNotEmpty);
    return Container(
      key: const Key('week_card'),
      padding: const EdgeInsets.all(20),
      decoration: FitDesign.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'מה עשית השבוע',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 17,
              color: FitDesign.textDark,
            ),
          ),
          const SizedBox(height: 14),
          if (summary.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: Text(
                'השבוע רק מתחיל. כל צעד קטן נחשב.',
                style: TextStyle(color: FitDesign.textMuted),
              ),
            )
          else ...[
            _weekRow(Icons.restaurant_outlined, FitDesign.orangeSoft,
                FitDesign.orange, 'תיעוד אוכל', summary.mealDays,
                'תיעדת אוכל ${daysLabel(summary.mealDays)}'),
            _weekRow(Icons.fitness_center, FitDesign.tealSoft, FitDesign.teal,
                'אימונים', summary.workoutDays,
                'התאמנת ${daysLabel(summary.workoutDays)}'),
            _weekRow(Icons.monitor_weight_outlined, FitDesign.greenSoft,
                FitDesign.green, 'שקילות', summary.weighIns,
                'שקלת את עצמך ${timesLabel(summary.weighIns)}'),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: FilledButton(
              key: const Key('next_step'),
              style: FilledButton.styleFrom(
                backgroundColor: FitDesign.orange,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                textStyle: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800),
              ),
              onPressed: action.target == NextActionTarget.none
                  ? null
                  : () => _runNextAction(context, action.target),
              child: Text(
                'הצעד הבא: ${action.text}',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _runNextAction(BuildContext context, NextActionTarget target) {
    switch (target) {
      case NextActionTarget.weigh:
        showAddWeightDialog(context, state);
      case NextActionTarget.nutrition:
        onNavigate?.call(1);
      case NextActionTarget.fitness:
        onNavigate?.call(2);
      case NextActionTarget.none:
        break;
    }
  }

  Widget _weekRow(IconData icon, Color bg, Color fg, String label, int count,
      String text) {
    if (count == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          FitDesign.iconBadge(icon, bg, fg, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: FitDesign.textDark,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (var i = 0; i < 7; i++)
                      Container(
                        width: 9,
                        height: 9,
                        margin: const EdgeInsetsDirectional.only(end: 5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < count ? fg : FitDesign.track,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---- streak ----------------------------------------------------------

  Widget _streakCard(LoggingStreak streak) {
    return Container(
      key: const Key('streak_card'),
      padding: const EdgeInsets.all(20),
      decoration: FitDesign.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FitDesign.iconBadge(Icons.local_fire_department,
                  FitDesign.orangeSoft, FitDesign.orange),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  streak.days == 0
                      ? 'מתחילים רצף חדש היום'
                      : streak.days == 1
                          ? 'רצף של יום אחד'
                          : 'רצף של ${streak.days} ימים',
                  key: const Key('streak_title'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    color: FitDesign.textDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Padding(
            padding: EdgeInsetsDirectional.only(start: 52),
            child: Text(
              'ימים רצופים של תיעוד אוכל',
              style: TextStyle(color: FitDesign.textMuted, fontSize: 12.5),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final day in streak.lastSeven)
                Column(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: day.done ? FitDesign.teal : FitDesign.track,
                        border: day.isToday
                            ? Border.all(color: FitDesign.orange, width: 2)
                            : null,
                      ),
                      child: day.done
                          ? const Icon(Icons.check, color: Colors.white, size: 20)
                          : null,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      day.letter,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            day.isToday ? FontWeight.w900 : FontWeight.w600,
                        color: FitDesign.textMuted,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Weigh-in dialog, shared by the progress screen and the home quick access.
void showAddWeightDialog(BuildContext context, AppState state) {
  {
    final controller =
        TextEditingController(text: state.currentWeight.toStringAsFixed(1));

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('הוסף שקילה'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'משקל בק״ג',
            helperText: 'אפשר להזין לדוגמה 92.4',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('ביטול'),
          ),
          FilledButton(
            onPressed: () {
              final normalized = controller.text.trim().replaceAll(',', '.');
              final value = double.tryParse(normalized);
              if (value == null || value <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('נא להזין משקל תקין.')),
                );
                return;
              }
              state.addWeight(value);
              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('השקילה נשמרה.')),
              );
            },
            child: const Text('שמור'),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }
}
