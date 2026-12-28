import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:healthy_lifestyle_stage9/shared/models/app_state.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('weight single source of truth', () {
    test('repeated same-day weigh-ins merge into one entry, latest wins', () {
      final state = AppState()..dayStartMinutes = 0;
      state.addWeight(90);
      state.addWeight(89.5);
      state.addWeight(89.5);
      expect(state.weights, hasLength(1));
      expect(state.weights.single.weight, 89.5);
      expect(state.currentWeight, 89.5);
    });

    test('older days are kept when a new weigh-in is recorded', () {
      final state = AppState()..dayStartMinutes = 0;
      state.weights.add(
        WeightEntry(DateTime.now().subtract(const Duration(days: 7)), 92),
      );
      state.addWeight(90);
      expect(state.weights, hasLength(2));
      expect(state.currentWeight, 90);
      // History stays sorted by date regardless of insertion order.
      expect(state.weights.first.weight, 92);
      expect(state.weights.last.weight, 90);
    });

    test('profile weight edit records a history entry', () {
      final state = AppState()..dayStartMinutes = 0;
      state.addWeight(90);
      state.updateProfile(
        name: 'בדיקה',
        weight: 88,
        target: 80,
        calories: 2000,
        protein: 120,
      );
      expect(state.currentWeight, 88);
      expect(state.weights, hasLength(1)); // same logical day merged
      expect(state.weights.single.weight, 88);
    });

    test('unchanged profile save does not fabricate a weigh-in', () {
      final state = AppState()..dayStartMinutes = 0;
      state.weights.add(
        WeightEntry(DateTime.now().subtract(const Duration(days: 3)), 90),
      );
      state.currentWeight = 90;
      state.updateProfile(
        name: 'בדיקה',
        weight: 90,
        target: 80,
        calories: 2000,
        protein: 120,
      );
      expect(state.weights, hasLength(1));
    });

    test('cloud sync derives currentWeight from latest dated entry',
        () async {
      final state = AppState();
      await state.applyCloudSyncState({
        'profile': {'currentWeight': 95.0},
        'weights': [
          {
            'date': DateTime.now()
                .subtract(const Duration(days: 1))
                .toIso8601String(),
            'weight': 91.0,
          },
          {
            'date': DateTime.now()
                .subtract(const Duration(days: 10))
                .toIso8601String(),
            'weight': 93.0,
          },
        ],
      });
      // Headline follows the newest history entry, not the stale scalar.
      expect(state.currentWeight, 91);
    });

    test('no history keeps the stored scalar (legacy account)', () async {
      final state = AppState();
      await state.applyCloudSyncState({
        'profile': {'currentWeight': 95.0},
        'weights': <dynamic>[],
      });
      expect(state.currentWeight, 95);
    });
  });
}
