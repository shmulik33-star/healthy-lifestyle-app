// This file is a `part` of AppState's library and intentionally performs
// ChangeNotifier lifecycle calls on the owning AppState instance.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

part of 'app_state.dart';

void _profileUpdate(
  AppState state, {
  required String name,
  required double weight,
  required double target,
  required int calories,
  required int protein,
  String? goal,
  String? activity,
  int? workoutDays,
  String? style,
  bool? keepKosher,
  bool? separateMeatDairy,
  int? waitMinutes,
  int? dailyStartMinutes,
  int? waterReminderMinutes,
  int? waterTarget,
}) {
  state.firstName = name;
  state.targetWeight = target;
  state.calorieTarget = calories;
  state.proteinTarget = protein;
  if (waterTarget != null) state.waterTarget = waterTarget;
  if (goal != null) state.primaryGoal = goal;
  if (activity != null) state.activityLevel = activity;
  if (workoutDays != null) state.workoutDaysPerWeek = workoutDays;
  if (style != null) state.eatingStyle = style;
  if (keepKosher != null) state.kosherEnabled = keepKosher;
  if (separateMeatDairy != null) {
    state.meatDairySeparationEnabled = separateMeatDairy;
  }
  if (waitMinutes != null) state.meatWaitMinutes = waitMinutes;
  if (waterReminderMinutes != null) {
    state.waterReminderMinutes = waterReminderMinutes;
  }
  if (dailyStartMinutes != null) {
    state.dayStartMinutes = dailyStartMinutes.clamp(0, 1439);
    state.dailyStateKey = state.dayKeyAt(DateTime.now());
  }
  // Weight history is the single source of truth: a profile weight edit
  // records a weigh-in (merged into the same logical day) instead of only
  // moving the scalar, which used to diverge from the history headline.
  // An unchanged weight that already matches the latest entry does not
  // fabricate a new weigh-in on every profile save.
  final latest = _latestWeightEntry(state);
  if (weight > 0 &&
      (weight != state.currentWeight ||
          latest == null ||
          latest.weight != weight)) {
    _recordWeight(state, weight);
  } else {
    state.currentWeight = weight;
  }
  state.notifyListeners();
  state.generateWeeklyPlan();
}

/// Whether a water reminder tick (see AppStateGate's in-app-only timer -- there
/// is no push notification here, only a SnackBar while the app is open) is
/// actually worth showing right now: the user turned reminders on, and
/// hasn't already hit today's water target. Kept as a pure function, not
/// entangled with Timer.periodic itself, so it's what gets unit-tested --
/// the timer's own firing isn't something CI can usefully exercise.
bool _profileShouldRemindToDrink(AppState state) =>
    state.waterReminderMinutes > 0 && state.waterCups < state.waterTarget;

int _profileSuggestedCalories(AppState state) {
  final base = (state.currentWeight * 22).round();
  final factor = switch (state.activityLevel) {
    'נמוכה' => 1.15,
    'גבוהה' => 1.45,
    _ => 1.30,
  };
  var estimate = (base * factor).round();
  if (state.primaryGoal == 'ירידה במשקל') estimate -= 350;
  if (state.primaryGoal == 'עלייה במסת שריר') estimate += 200;
  return estimate.clamp(1200, 4000);
}

int _profileSuggestedProtein(AppState state) {
  final factor = state.primaryGoal == 'עלייה במסת שריר' ? 1.8 : 1.5;
  return (state.currentWeight * factor).round().clamp(60, 250);
}

String _profileWeightTrend(AppState state) {
  if (state.weights.length < 2) {
    return 'נדרשות לפחות שתי שקילות כדי לזהות מגמה.';
  }
  final sorted = [...state.weights]
    ..sort((a, b) => a.date.compareTo(b.date));
  final delta = sorted.last.weight - sorted.first.weight;
  if (delta.abs() < 0.2) {
    return 'המשקל יציב יחסית בתקופה המתועדת.';
  }
  return delta < 0
      ? 'ירידה של ${delta.abs().toStringAsFixed(1)} ק״ג בתקופה המתועדת.'
      : 'עלייה של ${delta.toStringAsFixed(1)} ק״ג בתקופה המתועדת.';
}

WeightEntry? _latestWeightEntry(AppState state) {
  if (state.weights.isEmpty) return null;
  final sorted = [...state.weights]
    ..sort((a, b) => a.date.compareTo(b.date));
  return sorted.last;
}

/// Records a weigh-in as the single source of truth for current weight.
/// Entries from the same logical day (per dayStartMinutes, rule #3) merge
/// into one -- the latest value wins -- so repeated same-day weigh-ins no
/// longer pile up as identical history rows. Older days are never touched.
void _recordWeight(AppState state, double value, {DateTime? at}) {
  if (value <= 0) return;
  final now = at ?? DateTime.now();
  final key = state.dayKeyAt(now);
  state.weights.removeWhere((e) => state.dayKeyAt(e.date) == key);
  state.weights.add(WeightEntry(now, value));
  state.weights.sort((a, b) => a.date.compareTo(b.date));
  state.currentWeight = _latestWeightEntry(state)?.weight ?? value;
}

/// After loading persisted/synced data, currentWeight derives from the
/// latest dated history entry so the headline can never disagree with the
/// history. With no history, the stored scalar stands (legacy accounts).
void _syncCurrentWeightFromHistory(AppState state) {
  final latest = _latestWeightEntry(state);
  if (latest != null && latest.weight > 0) {
    state.currentWeight = latest.weight;
  }
}

void _profileAddWeight(AppState state, double value) {
  _recordWeight(state, value);
  state.notifyListeners();
  state._save();
}

DailySnapshot _mergeDailySnapshots(DailySnapshot a, DailySnapshot b) =>
    DailySnapshot(
      dayKey: a.dayKey,
      waterCups: a.waterCups > b.waterCups ? a.waterCups : b.waterCups,
      steps: a.steps > b.steps ? a.steps : b.steps,
      workoutCompleted: a.workoutCompleted || b.workoutCompleted,
    );

/// Stable bridge used by the cloud-sync service.
///
/// The main app snapshot contains profile and list-like personal data. Daily
/// progress has its own conflict-safe cloud table, exposed through the methods
/// below, so counters changed on two devices can be merged instead of replaced.
extension AppStateCloudSyncBridge on AppState {
  Map<String, dynamic> exportCloudSyncState() => {
        'version': 1,
        'profile': {
          'firstName': firstName,
          'age': age,
          'heightCm': heightCm,
          'currentWeight': currentWeight,
          'targetWeight': targetWeight,
          'calorieTarget': calorieTarget,
          'proteinTarget': proteinTarget,
          'carbTarget': carbTarget,
          'fatTarget': fatTarget,
          'waterTarget': waterTarget,
          'stepsTarget': stepsTarget,
          'dayStartMinutes': dayStartMinutes,
          'kosherEnabled': kosherEnabled,
          'meatDairySeparationEnabled': meatDairySeparationEnabled,
          'meatWaitMinutes': meatWaitMinutes,
          'waterReminderMinutes': waterReminderMinutes,
          'primaryGoal': primaryGoal,
          'activityLevel': activityLevel,
          'workoutDaysPerWeek': workoutDaysPerWeek,
          'eatingStyle': eatingStyle,
          'onboardingCompleted': onboardingCompleted,
          'equipment': Map<String, bool>.from(equipment),
          'foodDislikes': foodDislikes.toList(),
        },
        'weights': weights.map((entry) => entry.toJson()).toList(),
        'meals': meals.map((entry) => entry.toJson()).toList(),
        'workoutSetLogs': workoutSetLogs.map((entry) => entry.toJson()).toList(),
        'pantryItems': pantryItems.map((item) => item.toJson()).toList(),
        'customEquipment':
            customEquipment.map((item) => item.toJson()).toList(),
        'shoppingItems': shoppingItems.map((item) => item.toJson()).toList(),
        'shoppingChecked': Map<String, bool>.from(shoppingChecked),
        'shoppingInitialized': shoppingInitialized,
        'deletedPantryItemIds': _encodeTombstoneMap(deletedPantryItemIds),
        'deletedShoppingItemIds': _encodeTombstoneMap(deletedShoppingItemIds),
        'deletedMealKeys': _encodeTombstoneMap(deletedMealKeys),
        'deletedCustomEquipmentIds':
            _encodeTombstoneMap(deletedCustomEquipmentIds),
        // Custom foods themselves live in the user_custom_foods table (see
        // CloudSyncService.syncCustomFoods), but the deletion tombstones ride
        // along in this snapshot so they reach every device the same way the
        // other tombstones above do.
        'deletedCustomFoodIds': _encodeTombstoneMap(deletedCustomFoodIds),
      };

  List<Map<String, dynamic>> exportDailyProgressForCloud() {
    final byDay = <String, DailySnapshot>{};
    for (final snapshot in dailyHistory) {
      if (snapshot.dayKey.isEmpty) continue;
      final existing = byDay[snapshot.dayKey];
      byDay[snapshot.dayKey] = existing == null
          ? snapshot
          : _mergeDailySnapshots(existing, snapshot);
    }

    final currentKey = dailyStateKey.isEmpty
        ? dayKeyAt(DateTime.now())
        : dailyStateKey;
    final current = DailySnapshot(
      dayKey: currentKey,
      waterCups: waterCups,
      steps: steps,
      workoutCompleted: workoutCompleted,
    );
    final existingCurrent = byDay[currentKey];
    byDay[currentKey] = existingCurrent == null
        ? current
        : _mergeDailySnapshots(existingCurrent, current);

    final snapshots = byDay.values.toList()
      ..sort((a, b) => a.dayKey.compareTo(b.dayKey));
    return snapshots.map((snapshot) => snapshot.toJson()).toList();
  }

  Future<void> applyDailyProgressFromCloud(
    List<Map<String, dynamic>> rows,
  ) async {
    final byDay = <String, DailySnapshot>{};
    for (final raw in rows) {
      final snapshot = DailySnapshot.fromJson(raw);
      if (snapshot.dayKey.isEmpty) continue;
      final existing = byDay[snapshot.dayKey];
      byDay[snapshot.dayKey] = existing == null
          ? snapshot
          : _mergeDailySnapshots(existing, snapshot);
    }

    final currentKey = dayKeyAt(DateTime.now());
    final current = byDay.remove(currentKey);
    if (current != null) {
      waterCups = current.waterCups;
      steps = current.steps;
      workoutCompleted = current.workoutCompleted;
    }
    dailyStateKey = currentKey;

    final history = byDay.values.toList()
      ..sort((a, b) => a.dayKey.compareTo(b.dayKey));
    dailyHistory
      ..clear()
      ..addAll(history.length <= 120
          ? history
          : history.sublist(history.length - 120));

    notifyListeners();
    await _save();
  }

  Future<void> applyCloudSyncState(Map<String, dynamic> data) async {
    final profileRaw = data['profile'];
    if (profileRaw is Map) {
      final profile = Map<String, dynamic>.from(profileRaw);
      firstName = profile['firstName'] as String? ?? firstName;
      age = (profile['age'] as num?)?.toInt() ?? age;
      heightCm = (profile['heightCm'] as num?)?.toDouble() ?? heightCm;
      currentWeight =
          (profile['currentWeight'] as num?)?.toDouble() ?? currentWeight;
      targetWeight =
          (profile['targetWeight'] as num?)?.toDouble() ?? targetWeight;
      calorieTarget =
          (profile['calorieTarget'] as num?)?.toInt() ?? calorieTarget;
      proteinTarget =
          (profile['proteinTarget'] as num?)?.toInt() ?? proteinTarget;
      carbTarget = (profile['carbTarget'] as num?)?.toInt() ?? carbTarget;
      fatTarget = (profile['fatTarget'] as num?)?.toInt() ?? fatTarget;
      waterTarget = (profile['waterTarget'] as num?)?.toInt() ?? waterTarget;
      stepsTarget = (profile['stepsTarget'] as num?)?.toInt() ?? stepsTarget;
      dayStartMinutes = ((profile['dayStartMinutes'] as num?)?.toInt() ??
              dayStartMinutes)
          .clamp(0, 1439);
      kosherEnabled = profile['kosherEnabled'] as bool? ?? kosherEnabled;
      meatDairySeparationEnabled =
          profile['meatDairySeparationEnabled'] as bool? ??
              meatDairySeparationEnabled;
      meatWaitMinutes =
          (profile['meatWaitMinutes'] as num?)?.toInt() ?? meatWaitMinutes;
      waterReminderMinutes = (profile['waterReminderMinutes'] as num?)
              ?.toInt() ??
          waterReminderMinutes;
      primaryGoal = profile['primaryGoal'] as String? ?? primaryGoal;
      activityLevel = profile['activityLevel'] as String? ?? activityLevel;
      workoutDaysPerWeek =
          (profile['workoutDaysPerWeek'] as num?)?.toInt() ??
              workoutDaysPerWeek;
      eatingStyle = profile['eatingStyle'] as String? ?? eatingStyle;
      onboardingCompleted =
          profile['onboardingCompleted'] as bool? ?? onboardingCompleted;
      final equipmentRaw = profile['equipment'];
      if (equipmentRaw is Map) {
        equipment.addAll(Map<String, dynamic>.from(equipmentRaw)
            .map((key, value) => MapEntry(key, value == true)));
      }
      final foodDislikesRaw = profile['foodDislikes'];
      if (foodDislikesRaw is List) {
        foodDislikes
          ..clear()
          ..addAll(foodDislikesRaw.map((e) => e.toString()));
      }
      dailyStateKey = dayKeyAt(DateTime.now());
    }

    final weightsRaw = data['weights'];
    if (weightsRaw is List) {
      weights
        ..clear()
        ..addAll(weightsRaw.whereType<Map>().map(
              (item) => WeightEntry.fromJson(Map<String, dynamic>.from(item)),
            ));
      _syncCurrentWeightFromHistory(this);
    }

    final mealsRaw = data['meals'];
    if (mealsRaw is List) {
      meals
        ..clear()
        ..addAll(mealsRaw.whereType<Map>().map(
              (item) => MealEntry.fromJson(Map<String, dynamic>.from(item)),
            ));
    }

    final workoutSetLogsRaw = data['workoutSetLogs'];
    if (workoutSetLogsRaw is List) {
      workoutSetLogs
        ..clear()
        ..addAll(workoutSetLogsRaw.whereType<Map>().map(
              (item) => SetLog.fromJson(Map<String, dynamic>.from(item)),
            ));
    }

    final pantryRaw = data['pantryItems'];
    if (pantryRaw is List) {
      pantryItems
        ..clear()
        ..addAll(pantryRaw.whereType<Map>().map(
              (item) => PantryItem.fromJson(Map<String, dynamic>.from(item)),
            ));
    }

    final customEquipmentRaw = data['customEquipment'];
    if (customEquipmentRaw is List) {
      customEquipment
        ..clear()
        ..addAll(customEquipmentRaw.whereType<Map>().map(
              (item) => CustomEquipmentItem.fromJson(
                Map<String, dynamic>.from(item),
              ),
            ));
    }

    final shoppingRaw = data['shoppingItems'];
    if (shoppingRaw is List) {
      shoppingItems
        ..clear()
        ..addAll(shoppingRaw.whereType<Map>().map(
              (item) => ShoppingItem.fromJson(Map<String, dynamic>.from(item)),
            ));
    }

    final checkedRaw = data['shoppingChecked'];
    if (checkedRaw is Map) {
      shoppingChecked
        ..clear()
        ..addAll(Map<String, dynamic>.from(checkedRaw)
            .map((key, value) => MapEntry(key, value == true)));
    }
    shoppingInitialized =
        data['shoppingInitialized'] as bool? ?? shoppingInitialized;

    // The incoming payload already reflects the merged (local ∪ remote)
    // tombstone set when it comes from CloudSyncService's merge helpers, so
    // this is a plain replace, matching every other list field above.
    deletedPantryItemIds
      ..clear()
      ..addAll(decodeTombstoneMap(data['deletedPantryItemIds']));
    deletedShoppingItemIds
      ..clear()
      ..addAll(decodeTombstoneMap(data['deletedShoppingItemIds']));
    deletedMealKeys
      ..clear()
      ..addAll(decodeTombstoneMap(data['deletedMealKeys']));
    deletedCustomFoodIds
      ..clear()
      ..addAll(decodeTombstoneMap(data['deletedCustomFoodIds']));
    deletedCustomEquipmentIds
      ..clear()
      ..addAll(decodeTombstoneMap(data['deletedCustomEquipmentIds']));

    generateWeeklyPlan(save: false);
    await _save();
  }
}
