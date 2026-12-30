import 'package:flutter/material.dart';

import '../../shared/models/app_state.dart';
import 'progress_summary.dart';
import 'weight_chart.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final nutrition = _percent(state.caloriesEaten, state.calorieTarget);
        final workout = state.workoutCompleted ? 100 : 0;
        final water = _percent(state.waterCups, state.waterTarget);
        // Steps dropped from the score (and the row below) per feedback --
        // weight redistributed among the remaining three so the score stays
        // consistent with what's actually displayed.
        final score = (nutrition * .5 + workout * .3 + water * .2).round();
        final summary = WeeklySummary.of(state);
        final history = ([...state.weights]
              ..sort((a, b) => b.date.compareTo(a.date)))
            .take(8)
            .toList();

        return Material(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'התקדמות',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  SizedBox(
                    width: 140,
                    child: FilledButton.tonalIcon(
                      onPressed: () => _addWeight(context),
                      icon: const Icon(Icons.monitor_weight_outlined),
                      label: const Text('שקילה'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'מה עשית השבוע',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      if (summary.isEmpty)
                        const Text('השבוע רק מתחיל. כל צעד קטן נחשב.')
                      else ...[
                        if (summary.mealDays > 0)
                          _weekLine(Icons.restaurant_outlined,
                              'תיעדת אוכל ב־${summary.mealDays} ימים'),
                        if (summary.workoutDays > 0)
                          _weekLine(Icons.fitness_center,
                              'התאמנת ב־${summary.workoutDays} ימים'),
                        if (summary.weighIns > 0)
                          _weekLine(Icons.monitor_weight_outlined,
                              'שקלת את עצמך ${summary.weighIns} פעמים'),
                      ],
                      const SizedBox(height: 12),
                      Container(
                        key: const Key('next_step'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.flag_outlined),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'הצעד הבא: ${summary.nextStep(hasAnyWeight: state.weights.isNotEmpty)}',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (state.weights.isEmpty) ...[
                        const Text(
                          'כאן יופיע גרף המשקל שלך.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          key: const Key('add_first_weight'),
                          onPressed: () => _addWeight(context),
                          icon: const Icon(Icons.add),
                          label: const Text('הוסף שקילה ראשונה'),
                        ),
                      ] else ...[
                        Text(
                          'משקל נוכחי: ${state.currentWeight.toStringAsFixed(1)} ק״ג · '
                          'יעד: ${state.targetWeight.toStringAsFixed(1)} ק״ג',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        Text(state.weightTrend, textAlign: TextAlign.center),
                      ],
                      if (state.weights.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        WeightChart(entries: state.weights),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('היום'),
                      const SizedBox(height: 4),
                      // A score of 0 early in the day reads as failure, so
                      // it is only shown once there is something to count.
                      Text(
                        score > 0 ? '$score% מהיעדים היומיים' : 'היום רק מתחילים',
                        key: const Key('consistency_score'),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (nutrition > 0) _progressRow(context, 'תזונה', nutrition),
                      if (workout > 0) _progressRow(context, 'אימון', workout),
                      if (water > 0) _progressRow(context, 'מים', water),
                    ],
                  ),
                ),
              ),
              if (history.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                'היסטוריית שקילות',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
                ...history.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.monitor_weight_outlined),
                        ),
                        title: Text('${entry.weight.toStringAsFixed(1)} ק״ג'),
                        subtitle: Text(
                          '${entry.date.day}/${entry.date.month}/${entry.date.year}',
                        ),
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

  static Widget _weekLine(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: [
            Icon(icon, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(text)),
          ],
        ),
      );

  static int _percent(num current, num target) {
    if (target <= 0) return 0;
    return ((current / target) * 100).clamp(0, 100).round();
  }

  static Widget _progressRow(
    BuildContext context,
    String name,
    int value,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            SizedBox(width: 70, child: Text(name)),
            Expanded(
              child: LinearProgressIndicator(
                value: (value / 100).clamp(0.0, 1.0).toDouble(),
                minHeight: 9,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 42,
              child: Text('$value%', textAlign: TextAlign.end),
            ),
          ],
        ),
      ),
    );
  }

  void _addWeight(BuildContext context) => showAddWeightDialog(context, state);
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
