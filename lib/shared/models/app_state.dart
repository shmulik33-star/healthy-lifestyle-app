import 'dart:convert';
import 'package:flutter/widgets.dart';
import '../data/food_catalog.dart';
import '../storage/app_local_storage.dart';
import 'food.dart';

part 'app_state_coach.dart';
part 'app_state_fitness.dart';
part 'exercise_catalog.dart';
part 'app_state_kosher.dart';
part 'app_state_nutrition.dart';
part 'app_state_profile.dart';
part 'app_state_shopping.dart';

/// Stable key for a meal entry used to track deletions across devices.
///
/// Meals have no `id` field, so deletions are tracked by the same content
/// key the cloud-sync merge already uses to identify "the same meal" when
/// unioning local and remote lists (see `_mealKey` in cloud_sync_service.dart
/// — keep these two in sync if either changes).
String mealTombstoneKey(MealEntry meal) => jsonEncode({
      'foodId': meal.foodId,
      'name': meal.name,
      'quantity': meal.quantity,
      'unit': meal.unit,
      'grams': meal.grams,
      'time': meal.time.toIso8601String(),
    });

/// Decodes a `{id: isoDateString}` map back into `{id: DateTime}`,
/// skipping any entries that fail to parse rather than throwing.
Map<String, DateTime> decodeTombstoneMap(dynamic raw) {
  if (raw is! Map) return {};
  final result = <String, DateTime>{};
  for (final entry in raw.entries) {
    final parsed = DateTime.tryParse(entry.value?.toString() ?? '');
    if (parsed != null) result[entry.key.toString()] = parsed;
  }
  return result;
}

Map<String, String> _encodeTombstoneMap(Map<String, DateTime> map) =>
    map.map((key, value) => MapEntry(key, value.toIso8601String()));

class MealEntry {
  MealEntry({required this.foodId, required this.name, required this.quantity, required this.unit, required this.grams, required this.calories, required this.protein, required this.carbs, required this.fat, required this.type, required this.time, this.fromHome = true});
  final String foodId;
  final String name;
  final double quantity;
  final String unit;
  final double grams;
  final int calories;
  final double protein;
  final double carbs;
  final double fat;
  final KosherFoodType type;
  final DateTime time;

  /// Whether this meal was eaten from home-cooked/home-stocked food, as
  /// opposed to eaten out / ordered in. Only home meals draw down the
  /// pantry (see `consumeFromPantryByMeal`) — a restaurant meal shouldn't
  /// silently deplete stock that's still sitting in the kitchen. Defaults to
  /// true so older records without this field keep their existing behavior.
  final bool fromHome;

  Map<String,dynamic> toJson() => {'foodId':foodId,'name':name,'quantity':quantity,'unit':unit,'grams':grams,'calories':calories,'protein':protein,'carbs':carbs,'fat':fat,'type':type.name,'time':time.toIso8601String(),'fromHome':fromHome};
  factory MealEntry.fromJson(Map<String,dynamic> j) => MealEntry(foodId:j['foodId']??'', name:j['name']??'', quantity:(j['quantity']??1).toDouble(), unit:j['unit']??'יחידה', grams:(j['grams']??0).toDouble(), calories:j['calories']??0, protein:(j['protein']??0).toDouble(), carbs:(j['carbs']??0).toDouble(), fat:(j['fat']??0).toDouble(), type:KosherFoodType.values.firstWhere((e)=>e.name==j['type'],orElse:()=>KosherFoodType.pareve), time:DateTime.tryParse(j['time']??'')??DateTime.now(), fromHome:j['fromHome']??true);
}

/// One (food, quantity, unit) combination the user has logged before,
/// ranked by `AppState.quickLogSuggestions` for the "quick log" chips in
/// `AddMealSheet`. A pure derived view over `AppState.meals` -- not stored
/// or synced anywhere itself.
class QuickLogSuggestion {
  const QuickLogSuggestion({
    required this.foodId,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.calories,
    required this.fromHome,
  });

  final String foodId;
  final String name;
  final double quantity;
  final String unit;
  final int calories;
  final bool fromHome;
}

class WeightEntry {
  WeightEntry(this.date,this.weight);
  final DateTime date;
  final double weight;
  Map<String,dynamic> toJson()=>{'date':date.toIso8601String(),'weight':weight};
  factory WeightEntry.fromJson(Map<String,dynamic> j)=>WeightEntry(DateTime.tryParse(j['date']??'')??DateTime.now(),(j['weight']??0).toDouble());
}

class PlannedMeal {
  PlannedMeal({required this.title, required this.description, required this.type, required this.calories, required this.shopping, this.protein = 0, this.shoppingGrams = const {}});
  final String title;
  final String description;
  final KosherFoodType type;
  final int calories;
  final double protein;

  /// Legacy meal-count map (food name -> number of planned meals).
  /// Kept for compatibility with plans saved before [shoppingGrams]
  /// existed; new code should read [shoppingGrams] instead.
  final Map<String,int> shopping;

  /// Exact portion grams per food name, used by the smart shopping
  /// list so planned need is in the same dimension (grams) as actual
  /// consumption and pantry stock. Additive field: older saved plans
  /// without it still load, and the shopping logic estimates their
  /// portion grams from calories (see `_shoppingTotalsFor`).
  final Map<String,double> shoppingGrams;

  Map<String,dynamic> toJson()=>{'title':title,'description':description,'type':type.name,'calories':calories,'protein':protein,'shopping':shopping,'shoppingGrams':shoppingGrams};
  factory PlannedMeal.fromJson(Map<String,dynamic> j)=>PlannedMeal(
    title:j['title']??'',
    description:j['description']??'',
    type:KosherFoodType.values.firstWhere((e)=>e.name==j['type'],orElse:()=>KosherFoodType.pareve),
    calories:j['calories']??0,
    protein:(j['protein']??0).toDouble(),
    shopping:Map<String,int>.from((j['shopping'] as Map?)??{}),
    shoppingGrams:((j['shoppingGrams'] as Map?)??{}).map(
      (key,value)=>MapEntry(key.toString(),(value as num).toDouble()),
    ),
  );
}

class PlannedDay {
  PlannedDay({required this.day, required this.meals});
  final String day;
  final List<PlannedMeal> meals;
  Map<String,dynamic> toJson()=>{'day':day,'meals':meals.map((e)=>e.toJson()).toList()};
  factory PlannedDay.fromJson(Map<String,dynamic> j)=>PlannedDay(day:j['day']??'',meals:((j['meals'] as List?)??[]).map((e)=>PlannedMeal.fromJson(Map<String,dynamic>.from(e))).toList());
}

/// Outcome of [AppState.addPantryItem]. [unitMismatch] means an item with
/// that name already exists in a unit that cannot be converted safely, so
/// nothing was changed (the caller must tell the user instead of silently
/// dropping the quantity or creating a duplicate).
enum PantryAddResult { added, merged, unitMismatch }

class PantryItem {
  PantryItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.category,
    this.foodId = '',
    this.lowStockThreshold = 1,
  });

  final String id;
  String foodId;
  String name;
  double quantity;
  String unit;
  String category;
  double lowStockThreshold;

  bool get isLow => quantity <= lowStockThreshold;

  Map<String, dynamic> toJson() => {
        'id': id,
        'foodId': foodId,
        'name': name,
        'quantity': quantity,
        'unit': unit,
        'category': category,
        'lowStockThreshold': lowStockThreshold,
      };

  factory PantryItem.fromJson(Map<String, dynamic> j) => PantryItem(
        id: j['id'] ?? DateTime.now().microsecondsSinceEpoch.toString(),
        foodId: j['foodId'] ?? '',
        name: j['name'] ?? '',
        quantity: (j['quantity'] ?? 0).toDouble(),
        unit: j['unit'] ?? 'יחידות',
        category: j['category'] ?? 'אחר',
        lowStockThreshold: (j['lowStockThreshold'] ?? 1).toDouble(),
      );
}

class ShoppingItem {
  ShoppingItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.category,
    this.source = 'ידני',
    this.reason = '',
    this.checked = false,
    this.haveAtHome = 0,
    this.haveAtHomeOverride = false,
  });
  final String id;
  String name;
  double quantity;
  String unit;
  String category;
  String source;
  String reason;
  bool checked;
  double haveAtHome;

  /// True once the user has manually set [haveAtHome] via the edit dialog.
  /// While true, the smart list keeps that value instead of recomputing it
  /// from [AppState.pantryItems] on the next rebuild (see
  /// `_smartShoppingItemsFor` in app_state_shopping.dart).
  bool haveAtHomeOverride;

  Map<String,dynamic> toJson()=>{
    'id':id,'name':name,'quantity':quantity,'unit':unit,'category':category,
    'source':source,'reason':reason,'checked':checked,'haveAtHome':haveAtHome,
    'haveAtHomeOverride':haveAtHomeOverride,
  };
  factory ShoppingItem.fromJson(Map<String,dynamic> j)=>ShoppingItem(
    id:j['id']??DateTime.now().microsecondsSinceEpoch.toString(),
    name:j['name']??'', quantity:(j['quantity']??1).toDouble(),
    unit:j['unit']??'יחידה', category:j['category']??'אחר',
    source:j['source']??'ידני', reason:j['reason']??'',
    checked:j['checked']==true, haveAtHome:(j['haveAtHome']??0).toDouble(),
    haveAtHomeOverride:j['haveAtHomeOverride']==true,
  );
}

/// User-created equipment item (manual entry or AI photo recognition).
///
/// Historically this lived only in a device-local store
/// (`EquipmentStore`/`stage12_custom_equipment_v1` in
/// `features/equipment/equipment_item.dart`) that `cloud_sync_service.dart`
/// never touched, so custom equipment never reached a second device. It now
/// lives on `AppState` like `PantryItem`/`ShoppingItem` so it rides the same
/// snapshot + tombstone sync path. See PROJECT_BRIEF.md section 6.6.
/// `features/equipment/equipment_item.dart` re-exports this class so no
/// import in feature code needs to change.
class CustomEquipmentItem {
  const CustomEquipmentItem({
    required this.id,
    required this.name,
    required this.category,
    this.categoryDetail = '',
    this.quantity = 1,
    this.notes = '',
    this.available = true,
    this.source = 'manual',
  });

  final String id;
  final String name;
  final String category;
  final String categoryDetail;
  final int quantity;
  final String notes;
  final bool available;
  final String source;

  CustomEquipmentItem copyWith({
    String? name,
    String? category,
    String? categoryDetail,
    int? quantity,
    String? notes,
    bool? available,
    String? source,
  }) =>
      CustomEquipmentItem(
        id: id,
        name: name ?? this.name,
        category: category ?? this.category,
        categoryDetail: categoryDetail ?? this.categoryDetail,
        quantity: quantity ?? this.quantity,
        notes: notes ?? this.notes,
        available: available ?? this.available,
        source: source ?? this.source,
      );

  String get displayCategory =>
      category == 'אחר' && categoryDetail.trim().isNotEmpty
          ? 'אחר · ${categoryDetail.trim()}'
          : category;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'categoryDetail': categoryDetail,
        'quantity': quantity,
        'notes': notes,
        'available': available,
        'source': source,
      };

  factory CustomEquipmentItem.fromJson(Map<String, dynamic> json) =>
      CustomEquipmentItem(
        id: json['id']?.toString() ??
            DateTime.now().microsecondsSinceEpoch.toString(),
        name: json['name']?.toString() ?? '',
        category: json['category']?.toString() ?? 'אחר',
        categoryDetail: json['categoryDetail']?.toString() ?? '',
        quantity: ((json['quantity'] as num?) ?? 1)
            .toInt()
            .clamp(1, 99)
            .toInt(),
        notes: json['notes']?.toString() ?? '',
        available: json['available'] != false,
        source: json['source']?.toString() ?? 'manual',
      );
}

class WorkoutExercise {
  const WorkoutExercise(this.name,this.sets,this.reps,this.equipment,this.muscleGroup,{this.imageUrl,this.imageUrl2});
  final String name;
  final int sets;
  final int reps;
  final String equipment;
  final String muscleGroup;
  // Optional demo-image URLs: two static reference frames (start/end
  // position), not an animated GIF -- see ExerciseCatalogItem in
  // exercise_catalog.dart for where these come from. The UI alternates
  // between them to fake motion (see _ExerciseThumbnail in
  // fitness_screen.dart). Null for exercises with no catalog match; the UI
  // falls back to a plain icon in that case.
  final String? imageUrl;
  final String? imageUrl2;
}

/// One logged set (weight+reps) for an exercise, kept permanently so the
/// UI can show "last time" defaults and (later) progressive-overload/PR
/// tracking -- not scoped to "today's workout" the way _completedExercises
/// in FitnessScreen is. Keyed by exercise *name* (nameHe), not a catalog
/// id: WorkoutExercise (what both the rule-based planner in
/// app_state_fitness.dart and the AI-picked path in FitnessScreen actually
/// produce) never carries ExerciseCatalogItem.id through, so name is the
/// only identifier stable across both workout sources.
class SetLog {
  const SetLog({
    required this.id,
    required this.dayKey,
    required this.exerciseName,
    required this.setIndex,
    required this.weightKg,
    required this.reps,
    required this.completed,
    required this.isWarmup,
    required this.completedAt,
  });

  final String id;
  final String dayKey;
  final String exerciseName;
  final int setIndex;
  final double weightKg;
  final int reps;
  final bool completed;
  final bool isWarmup;
  final DateTime completedAt;

  SetLog copyWith({
    double? weightKg,
    int? reps,
    bool? completed,
    bool? isWarmup,
    DateTime? completedAt,
  }) =>
      SetLog(
        id: id,
        dayKey: dayKey,
        exerciseName: exerciseName,
        setIndex: setIndex,
        weightKg: weightKg ?? this.weightKg,
        reps: reps ?? this.reps,
        completed: completed ?? this.completed,
        isWarmup: isWarmup ?? this.isWarmup,
        completedAt: completedAt ?? this.completedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'dayKey': dayKey,
        'exerciseName': exerciseName,
        'setIndex': setIndex,
        'weightKg': weightKg,
        'reps': reps,
        'completed': completed,
        'isWarmup': isWarmup,
        'completedAt': completedAt.toIso8601String(),
      };

  factory SetLog.fromJson(Map<String, dynamic> j) => SetLog(
        id: j['id']?.toString() ?? '',
        dayKey: j['dayKey']?.toString() ?? '',
        exerciseName: j['exerciseName']?.toString() ?? '',
        setIndex: (j['setIndex'] as num?)?.toInt() ?? 0,
        weightKg: (j['weightKg'] as num?)?.toDouble() ?? 0,
        reps: (j['reps'] as num?)?.toInt() ?? 0,
        completed: j['completed'] == true,
        isWarmup: j['isWarmup'] == true,
        completedAt: DateTime.tryParse(j['completedAt']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
      );
}

class DailySnapshot {
  const DailySnapshot({
    required this.dayKey,
    required this.waterCups,
    required this.steps,
    required this.workoutCompleted,
  });

  final String dayKey;
  final int waterCups;
  final int steps;
  final bool workoutCompleted;

  Map<String,dynamic> toJson()=>{
    'dayKey':dayKey,
    'waterCups':waterCups,
    'steps':steps,
    'workoutCompleted':workoutCompleted,
  };

  factory DailySnapshot.fromJson(Map<String,dynamic> j)=>DailySnapshot(
    dayKey:j['dayKey']??'',
    waterCups:j['waterCups']??0,
    steps:j['steps']??0,
    workoutCompleted:j['workoutCompleted']==true,
  );
}

class AppState extends ChangeNotifier {
  AppState(){ if (weeklyPlan.isEmpty) generateWeeklyPlan(save:false); }
  // Empty, not a placeholder name -- this used to default to the original
  // developer's own name ('שמוליק'), which meant every brand-new install or
  // freshly-signed-up account greeted the person with someone else's name
  // until they happened to visit the profile screen and changed it.
  String firstName = '';
  // Zero, not a plausible-looking placeholder body -- same reasoning as
  // firstName above: these used to default to specific numbers (age 50,
  // 175cm, 105kg -> 90kg) that looked like a real person's data to anyone
  // who hadn't filled in their own profile yet.
  int age = 0;
  double heightCm = 0;
  double currentWeight = 0;
  double targetWeight = 0;
  int calorieTarget = 1900;
  int proteinTarget = 120;
  int carbTarget = 150;
  int fatTarget = 70;
  int waterCups = 0;
  int waterTarget = 9;
  int steps = 0;
  int stepsTarget = 7000;
  bool workoutCompleted = false;

  /// Today's AI-picked workout, if the user asked for one this session.
  /// Deliberately transient (not in the saved JSON, no format change): it
  /// exists only so home and fitness show the same workout.
  List<WorkoutExercise>? sessionAiWorkout;
  int dayStartMinutes = 300;
  String dailyStateKey = '';
  final List<DailySnapshot> dailyHistory = [];
  bool kosherEnabled = true;
  bool meatDairySeparationEnabled = true;
  int meatWaitMinutes = 360;
  // Minutes between in-app water reminders; 0 = off. Same pattern as
  // meatWaitMinutes: a plain profile field, last-writer-wins on cloud sync,
  // no timer state of its own persisted (the timer itself only exists while
  // the app is open -- see AppStateGate).
  int waterReminderMinutes = 0;
  final List<FoodItem> customFoods = [];
  // Food IDs the user has marked as disliked, so AI/smart suggestions never
  // propose them again. A full-replace set (like `equipment`), not a
  // tombstoned list -- there's no "delete" to race, only "in the set or
  // not". Rides along inside the `profile` section of the cloud sync
  // snapshot for that reason (see AppStateCloudSyncBridge.exportCloudSyncState).
  final Set<String> foodDislikes = {};
  String primaryGoal = 'ירידה במשקל';
  String activityLevel = 'בינונית';
  int workoutDaysPerWeek = 3;
  String eatingStyle = 'רגיל';

  final List<MealEntry> meals = [];
  final List<WeightEntry> weights = [];
  final Map<String,bool> equipment = {
    'משקולות יד':true,'ספסל':true,'Lat Pulldown':true,'Seated Row':true,'Cable Machine':true,'Leg Press':true,'הליכון':true,'TRX':false,'Smith Machine':false,'גומיות התנגדות':false,'מזרן':true
  };
  final List<PlannedDay> weeklyPlan = [];
  // Descriptions of recently-assigned weekly-plan meals, oldest first,
  // capped to roughly 3 weeks of slots (see `_recentMealKeysWindow` in
  // app_state_nutrition.dart). Lets `generateWeeklyPlan` avoid re-picking a
  // meal that's still in recent rotation instead of the old fixed
  // `list[i % list.length]` cycle, which handed the same weekday the same
  // meal forever.
  final List<String> recentMealKeys = [];
  // Muscle groups trained on recent AI-picked workout days, oldest first,
  // same LRU-window idea as recentMealKeys above (see
  // `_recentWorkoutGroupsWindow` in app_state_fitness.dart) -- lets the AI
  // fitness planner actually rotate the split instead of suggesting the
  // same muscle group two days running. Local-only, like recentMealKeys:
  // not part of exportCloudSyncState, it's a rotation aid, not user data.
  final List<String> recentWorkoutMuscleGroups = [];
  // Permanent set-logging history (weight+reps per set), synced like other
  // append-mostly logs (meals/weights) -- see SetLog above. Never deleted by
  // the user in this MVP, so unlike pantry/shopping it doesn't need a
  // deletion-tombstone map.
  final List<SetLog> workoutSetLogs = [];
  final Map<String,bool> shoppingChecked = {};
  final List<ShoppingItem> shoppingItems = [];
  bool shoppingInitialized = false;
  // Whether this account has completed (or explicitly skipped) the
  // first-run onboarding wizard (see OnboardingWizardScreen). Synced via
  // the cloud profile snapshot (like other profile flags) so a second
  // device signing into the same account doesn't see it again; resets to
  // false for a genuinely new account via the same resetForNewAccount ->
  // fresh-AppState-default path every other profile field uses (rule #15).
  bool onboardingCompleted = false;
  // One-shot, in-memory-only signal (deliberately NOT in _toJson/_readJson
  // or the cloud snapshot -- it's a same-session UI cue, not user data):
  // set when the onboarding wizard's "סיים" finishes, consumed by
  // HomeScreen to push ProfileScreen once so the user can review/confirm
  // the calorie & protein suggestion and the other profile settings the
  // wizard doesn't cover, then immediately reset to false.
  bool pendingOpenProfileAfterOnboarding = false;
  final List<PantryItem> pantryItems = [];
  final List<CustomEquipmentItem> customEquipment = [];
  // Local-device-only marker: whether migrateLegacyCustomEquipment has ever
  // run on this device. NOT part of the cloud sync snapshot — this guards a
  // one-time local import, not user data. Deliberately not inferred from
  // "customEquipment is empty", because it would otherwise be empty again
  // after the user deletes everything post-migration, which would make a
  // later app start re-import (and resurrect) already-deleted legacy items.
  bool customEquipmentMigrated = false;

  // Deletion tombstones: id/key -> when it was deleted (UTC). Kept locally
  // and synced to the cloud so that a deletion made on one device isn't
  // silently un-done by the union-merge on another device. See
  // PROJECT_BRIEF.md section 6.5 for the bug this fixes.
  final Map<String, DateTime> deletedCustomFoodIds = {};
  final Map<String, DateTime> deletedPantryItemIds = {};
  final Map<String, DateTime> deletedShoppingItemIds = {};
  final Map<String, DateTime> deletedMealKeys = {};
  final Map<String, DateTime> deletedCustomEquipmentIds = {};

  // Last-known "true" modification time per custom food id — set to `now()`
  // on every local add/edit, and to the cloud row's own `updated_at` when a
  // value is pulled down from sync (never `now()` for a pull, or a pulled
  // value would look like a fresh local edit and immediately bounce back up
  // next cycle). Used by CloudSyncService.syncCustomFoods for last-writer-
  // wins conflict resolution on edits — see PROJECT_BRIEF.md 6.3.
  final Map<String, DateTime> customFoodUpdatedAt = {};

  static const _storageKey = 'stage10_state_v1';
  static const _backupStorageKey = 'stage10_state_v1_backup';
  static const _oldStorageKey = 'stage9_state_v1';
  static const _schemaVersion = 1;

  static Map<String,dynamic> _decodeAndMigrate(String raw) {
    final decoded=jsonDecode(raw);
    if(decoded is! Map){
      throw const FormatException('Saved AppState is not a JSON object');
    }
    var data=Map<String,dynamic>.from(decoded);
    var version=(data['schemaVersion'] as num?)?.toInt()??0;
    if(version>_schemaVersion){
      throw StateError('Saved AppState schema $version is newer than supported $_schemaVersion');
    }
    while(version<_schemaVersion){
      switch(version){
        case 0:
          data={...data,'schemaVersion':1};
          version=1;
          break;
        default:
          throw StateError('No AppState migration from schema $version');
      }
    }
    return data;
  }

  static bool _isValidStoredState(String raw) {
    try {
      _decodeAndMigrate(raw);
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<AppState> load() async {
    final state = AppState();
    final primary = await AppLocalStorage.readString(_storageKey) ??
        await AppLocalStorage.readString(_oldStorageKey);
    final backup = await AppLocalStorage.readString(_backupStorageKey);
    var loaded=false;

    if(primary!=null){
      try {
        state._readJson(_decodeAndMigrate(primary));
        loaded=true;
      } catch (error, stack) {
        debugPrint('AppState: failed to load primary saved state: $error');
        debugPrintStack(stackTrace:stack);
      }
    }

    if(!loaded && backup!=null){
      try {
        state._readJson(_decodeAndMigrate(backup));
        loaded=true;
        debugPrint('AppState: recovered local data from backup.');
      } catch (error, stack) {
        debugPrint('AppState: failed to load backup saved state: $error');
        debugPrintStack(stackTrace:stack);
      }
    }

    if(!loaded){
      if (state.currentWeight > 0) {
        state.weights.add(WeightEntry(DateTime.now(), state.currentWeight));
      }
      state.dailyStateKey=state.dayKeyAt(DateTime.now());
      state.generateWeeklyPlan(save:false);
    } else if (state.dailyStateKey.isEmpty) {
      state.dailyStateKey=state.dayKeyAt(DateTime.now());
    } else {
      state.ensureCurrentDay(now:DateTime.now(),notify:false,save:false);
    }

    if (state.weeklyPlan.isEmpty) state.generateWeeklyPlan(save:false);
    await state._save();
    return state;
  }

  Future<void> _previewSaveTail = Future<void>.value();

  Future<void> _save() {
    final encoded=jsonEncode(_toJson());
    if (const String.fromEnvironment('CLOUD_BACKEND', defaultValue: 'supabase') == 'appwrite') {
      // Preview writes must finish in snapshot order: a pending automatic save
      // must never overwrite the durable conflict copy with an older snapshot.
      final operation = _previewSaveTail.then((_) => _persistSnapshot(encoded));
      _previewSaveTail = operation.catchError((Object _) {});
      return operation;
    }
    return _persistSnapshot(encoded);
  }

  Future<void> _persistSnapshot(String encoded) async {
    final previous=await AppLocalStorage.readString(_storageKey);
    if(previous!=null && previous!=encoded && _isValidStoredState(previous)){
      await AppLocalStorage.writeString(_backupStorageKey,previous);
    }
    await AppLocalStorage.writeString(_storageKey,encoded);
  }

  /// Wipes every local field back to a brand-new device's defaults --
  /// name, profile, goals, meals, pantry, shopping list, weight history,
  /// custom foods, everything. Used only when the user explicitly creates a
  /// *new* account (see CloudSyncScreen._signUp): without this, whatever
  /// local/offline data already sat on this device (this app is local-first
  /// by design -- CLAUDE.md golden rule #2) would get swept into the brand
  /// new account's cloud snapshot on the first sync, so a fresh signup would
  /// show a stranger's name and history instead of a clean slate. Signing
  /// IN to an *existing* account must never call this -- that path relies on
  /// exactly the opposite behavior (merging this device's local copy with
  /// the account's cloud data).
  ///
  /// Reuses _toJson()/_readJson() against a throwaway default AppState so
  /// this can't drift out of sync with the real field list: `fresh._toJson()`
  /// has no null values, so none of _readJson's `?? current value` fallbacks
  /// can keep old data around.
  Future<void> resetForNewAccount() async {
    final fresh = AppState();
    _readJson(fresh._toJson());
    sessionAiWorkout = null;
    weights.clear();
    // Only seed a first weight-history point once there's an actual weight
    // to record -- currentWeight is 0 (unset) right after this reset, and a
    // 0kg entry would just be a fake data point on the weight graph.
    if (currentWeight > 0) {
      weights.add(WeightEntry(DateTime.now(), currentWeight));
    }
    dailyStateKey = dayKeyAt(DateTime.now());
    generateWeeklyPlan(save: false);
    notifyListeners();
    await _save();
  }

  Map<String,dynamic> _toJson()=>{
    'schemaVersion':_schemaVersion,
    'firstName':firstName,'age':age,'heightCm':heightCm,'currentWeight':currentWeight,'targetWeight':targetWeight,
    'calorieTarget':calorieTarget,'proteinTarget':proteinTarget,'carbTarget':carbTarget,'fatTarget':fatTarget,
    'waterCups':waterCups,'waterTarget':waterTarget,'steps':steps,'stepsTarget':stepsTarget,'workoutCompleted':workoutCompleted,
    'dayStartMinutes':dayStartMinutes,'dailyStateKey':dailyStateKey,'dailyHistory':dailyHistory.map((e)=>e.toJson()).toList(),
    'kosherEnabled':kosherEnabled,'meatDairySeparationEnabled':meatDairySeparationEnabled,'meatWaitMinutes':meatWaitMinutes,
    'waterReminderMinutes':waterReminderMinutes,
    'customFoods':customFoods.map((e)=>e.toJson()).toList(),
    'foodDislikes':foodDislikes.toList(),
    'primaryGoal':primaryGoal,'activityLevel':activityLevel,'workoutDaysPerWeek':workoutDaysPerWeek,'eatingStyle':eatingStyle,
    'meals':meals.map((e)=>e.toJson()).toList(),'weights':weights.map((e)=>e.toJson()).toList(),'equipment':equipment,
    'weeklyPlan':weeklyPlan.map((e)=>e.toJson()).toList(),'recentMealKeys':recentMealKeys,
    'recentWorkoutMuscleGroups':recentWorkoutMuscleGroups,
    'workoutSetLogs':workoutSetLogs.map((e)=>e.toJson()).toList(),
    'shoppingChecked':shoppingChecked,
    'shoppingItems':shoppingItems.map((e)=>e.toJson()).toList(),'shoppingInitialized':shoppingInitialized,
    'onboardingCompleted':onboardingCompleted,
    'pantryItems':pantryItems.map((e)=>e.toJson()).toList(),
    'customEquipment':customEquipment.map((e)=>e.toJson()).toList(),
    'customEquipmentMigrated':customEquipmentMigrated,
    'deletedCustomFoodIds': _encodeTombstoneMap(deletedCustomFoodIds),
    'deletedPantryItemIds': _encodeTombstoneMap(deletedPantryItemIds),
    'deletedShoppingItemIds': _encodeTombstoneMap(deletedShoppingItemIds),
    'deletedMealKeys': _encodeTombstoneMap(deletedMealKeys),
    'deletedCustomEquipmentIds': _encodeTombstoneMap(deletedCustomEquipmentIds),
    'customFoodUpdatedAt': _encodeTombstoneMap(customFoodUpdatedAt),
  };

  void _readJson(Map<String,dynamic> j) {
    firstName=j['firstName']??firstName; age=j['age']??age; heightCm=(j['heightCm']??heightCm).toDouble(); currentWeight=(j['currentWeight']??currentWeight).toDouble(); targetWeight=(j['targetWeight']??targetWeight).toDouble();
    calorieTarget=j['calorieTarget']??calorieTarget; proteinTarget=j['proteinTarget']??proteinTarget; carbTarget=j['carbTarget']??carbTarget; fatTarget=j['fatTarget']??fatTarget;
    waterCups=j['waterCups']??waterCups; waterTarget=j['waterTarget']??waterTarget; steps=j['steps']??steps; stepsTarget=j['stepsTarget']??stepsTarget; workoutCompleted=j['workoutCompleted']??workoutCompleted;
    dayStartMinutes=((j['dayStartMinutes']??dayStartMinutes) as num).toInt().clamp(0,1439);
    dailyStateKey=j['dailyStateKey']??dailyStateKey;
    dailyHistory..clear()..addAll(((j['dailyHistory'] as List?)??[]).map((e)=>DailySnapshot.fromJson(Map<String,dynamic>.from(e))));
    kosherEnabled=j['kosherEnabled']??kosherEnabled;
    meatDairySeparationEnabled=j['meatDairySeparationEnabled']??meatDairySeparationEnabled;
    meatWaitMinutes=j['meatWaitMinutes']??meatWaitMinutes;
    waterReminderMinutes=j['waterReminderMinutes']??waterReminderMinutes;
    customFoods..clear()..addAll(((j['customFoods'] as List?)??[]).map((e)=>FoodItem.fromJson(Map<String,dynamic>.from(e))));
    foodDislikes..clear()..addAll(((j['foodDislikes'] as List?)??[]).map((e)=>e.toString()));
    deletedCustomFoodIds..clear()..addAll(decodeTombstoneMap(j['deletedCustomFoodIds']));
    deletedPantryItemIds..clear()..addAll(decodeTombstoneMap(j['deletedPantryItemIds']));
    deletedShoppingItemIds..clear()..addAll(decodeTombstoneMap(j['deletedShoppingItemIds']));
    deletedMealKeys..clear()..addAll(decodeTombstoneMap(j['deletedMealKeys']));
    deletedCustomEquipmentIds..clear()..addAll(decodeTombstoneMap(j['deletedCustomEquipmentIds']));
    customFoodUpdatedAt..clear()..addAll(decodeTombstoneMap(j['customFoodUpdatedAt']));
    primaryGoal=j['primaryGoal']??primaryGoal; activityLevel=j['activityLevel']??activityLevel; workoutDaysPerWeek=j['workoutDaysPerWeek']??workoutDaysPerWeek; eatingStyle=j['eatingStyle']??eatingStyle;
    meals..clear()..addAll(((j['meals'] as List?)??[]).map((e)=>MealEntry.fromJson(Map<String,dynamic>.from(e))));
    weights..clear()..addAll(((j['weights'] as List?)??[]).map((e)=>WeightEntry.fromJson(Map<String,dynamic>.from(e))));
    _syncCurrentWeightFromHistory(this);
    if (j['equipment'] is Map) { for (final e in Map<String,dynamic>.from(j['equipment']).entries) { equipment[e.key]=e.value==true; } }
    weeklyPlan..clear()..addAll(((j['weeklyPlan'] as List?)??[]).map((e)=>PlannedDay.fromJson(Map<String,dynamic>.from(e))));
    recentMealKeys..clear()..addAll(((j['recentMealKeys'] as List?)??[]).map((e)=>e.toString()));
    recentWorkoutMuscleGroups..clear()..addAll(((j['recentWorkoutMuscleGroups'] as List?)??[]).map((e)=>e.toString()));
    workoutSetLogs..clear()..addAll(((j['workoutSetLogs'] as List?)??[]).map((e)=>SetLog.fromJson(Map<String,dynamic>.from(e))));
    shoppingChecked.clear();
    if (j['shoppingChecked'] is Map) { for (final e in Map<String,dynamic>.from(j['shoppingChecked']).entries) { shoppingChecked[e.key]=e.value==true; } }
    shoppingItems..clear()..addAll(((j['shoppingItems'] as List?)??[]).map((e)=>ShoppingItem.fromJson(Map<String,dynamic>.from(e))));
    shoppingInitialized=j['shoppingInitialized']==true;
    onboardingCompleted=j['onboardingCompleted']==true;
    pantryItems..clear()..addAll(((j['pantryItems'] as List?)??[]).map((e)=>PantryItem.fromJson(Map<String,dynamic>.from(e))));
    customEquipment..clear()..addAll(((j['customEquipment'] as List?)??[]).map((e)=>CustomEquipmentItem.fromJson(Map<String,dynamic>.from(e))));
    customEquipmentMigrated=j['customEquipmentMigrated']==true;
  }

  DateTime logicalDayDateAt(DateTime time) {
    final shifted=time.subtract(Duration(minutes:dayStartMinutes));
    return DateTime(shifted.year,shifted.month,shifted.day);
  }

  String dayKeyAt(DateTime time) {
    final d=logicalDayDateAt(time);
    String two(int v)=>v.toString().padLeft(2,'0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }

  DateTime dayStartAt(DateTime time) {
    final d=logicalDayDateAt(time);
    final hour=dayStartMinutes~/60;
    final minute=dayStartMinutes.remainder(60);
    return DateTime(d.year,d.month,d.day,hour,minute);
  }

  DateTime dayEndAt(DateTime time) {
    final d=logicalDayDateAt(time);
    final next=DateTime(d.year,d.month,d.day+1);
    final hour=dayStartMinutes~/60;
    final minute=dayStartMinutes.remainder(60);
    return DateTime(next.year,next.month,next.day,hour,minute);
  }

  String get dayStartTimeLabel {
    final h=(dayStartMinutes~/60).toString().padLeft(2,'0');
    final m=dayStartMinutes.remainder(60).toString().padLeft(2,'0');
    return '$h:$m';
  }

  bool ensureCurrentDay({DateTime? now,bool notify=true,bool save=true}) {
    final current=now??DateTime.now();
    final key=dayKeyAt(current);
    if(dailyStateKey.isEmpty){
      dailyStateKey=key;
      if(save)_save();
      return false;
    }
    if(dailyStateKey==key)return false;

    dailyHistory.removeWhere((e)=>e.dayKey==dailyStateKey);
    dailyHistory.add(DailySnapshot(
      dayKey:dailyStateKey,
      waterCups:waterCups,
      steps:steps,
      workoutCompleted:workoutCompleted,
    ));
    if(dailyHistory.length>120){
      dailyHistory.removeRange(0,dailyHistory.length-120);
    }
    waterCups=0;
    steps=0;
    workoutCompleted=false;
    dailyStateKey=key;
    if(notify)notifyListeners();
    if(save)_save();
    return true;
  }

  void setDayStartMinutes(int minutes){
    dayStartMinutes=minutes.clamp(0,1439);
    dailyStateKey=dayKeyAt(DateTime.now());
    notifyListeners();
    _save();
  }

  List<MealEntry> mealsForDayAt(DateTime now) => _nutritionMealsForDayAt(this, now);
  int get caloriesEaten => _nutritionCaloriesEaten(this);
  double get proteinEaten => _nutritionProteinEaten(this);
  double get carbsEaten => _nutritionCarbsEaten(this);
  double get fatEaten => _nutritionFatEaten(this);
  int get remainingCalories => _nutritionRemainingCalories(this);
  double get remainingProtein => _nutritionRemainingProtein(this);
  List<MealEntry> get todayMeals => mealsForDayAt(DateTime.now());
  List<FoodItem> get allFoods => _nutritionAllFoods(this);
  List<QuickLogSuggestion> quickLogSuggestions(DateTime now) =>
      _nutritionQuickLogSuggestions(this, now);

  DateTime? get lastMeatTime => _kosherLastMeatTime(this);
  DateTime? get dairyAllowedAt => _kosherDairyAllowedAt(this);
  bool get dairyAllowed => _kosherDairyAllowed(this);
  Duration get dairyRemaining => _kosherDairyRemaining(this);

  bool foodAllowedForRecommendations(FoodItem food) =>
      _kosherFoodAllowedForRecommendations(this, food);

  // A disliked food is a ranking signal, not a filter -- see the "not eaten
  // today" / "in pantry" tiers in _nutritionSmartFoodSuggestions and
  // smart_nutrition_screen._recommendations, which rank by this instead of
  // excluding on it. A hard filter here could empty out the whole allowed
  // pool (only 29 catalog items) once enough foods are disliked, on top of
  // whatever kosher restrictions already apply.
  bool isFoodDisliked(FoodItem food) => foodDislikes.contains(food.id);

  FoodItem foodById(String id) => _nutritionFoodById(this, id);
  FoodItem? foodByBarcode(String barcode) => _nutritionFoodByBarcode(this, barcode);
  /// Logs a planned meal's fixed side (the veggie salad is a phrase with a
  /// calorie value, not a catalog food) as its own entry, so what the home
  /// card promised is exactly what lands in today's log. Never touches the
  /// pantry (`fromHome: false`), since it matches no stocked item.
  void addPlannedSide({required String name,required int calories,required double grams}) {
    ensureCurrentDay();
    meals.add(MealEntry(foodId:'',name:name,quantity:1,unit:'מנה',grams:grams,calories:calories,protein:0,carbs:0,fat:0,type:KosherFoodType.pareve,time:DateTime.now(),fromHome:false));
    notifyListeners();
    _save();
  }

  void addFood(FoodItem food,double quantity,String unit,{bool fromHome = true}) =>
      _nutritionAddFood(this, food, quantity, unit, fromHome: fromHome);
  void addCustomFood(FoodItem food) => _nutritionAddCustomFood(this, food);

  /// Persist a separately identified conflict copy before authorizing any
  /// replacement in the cloud. Never match/replace another food by its name.
  Future<void> preserveFoodConflictCopy(FoodItem food) async {
    if (customFoods.any((item) => item.id == food.id) ||
        deletedCustomFoodIds.containsKey(food.id)) {
      throw StateError('conflict_copy_id_exists');
    }
    customFoods.add(food);
    customFoodUpdatedAt[food.id] = DateTime.now().toUtc();
    await _save();
    notifyListeners();
  }
  void setFoodDisliked(FoodItem food, bool disliked) =>
      _nutritionSetFoodDisliked(this, food, disliked);
  void applyRemoteCustomFood(FoodItem food, DateTime remoteUpdatedAt, {bool matchByName = true}) =>
      _nutritionApplyRemoteCustomFood(this, food, remoteUpdatedAt, matchByName: matchByName);
  void deleteCustomFood(FoodItem food) => _nutritionDeleteCustomFood(this, food);

  // IDs are the source of truth whenever they exist. Name matching is only
  // a compatibility fallback for legacy or manually entered pantry data.
  static String _normalizeFoodName(String value)=>value
      .trim()
      .toLowerCase()
      .replaceAll('׳','')
      .replaceAll("'",'')
      .replaceAll(RegExp(r'\s+'),' ');

  static bool _sameFoodName(String a,String b){
    final rawA=_normalizeFoodName(a);
    final rawB=_normalizeFoodName(b);
    if(rawA==rawB)return true;
    const eggAliases={'ביצה','ביצים','egg','eggs'};
    return eggAliases.contains(rawA) && eggAliases.contains(rawB);
  }

  String _foodIdForUniqueName(String name){
    final matches=allFoods.where((food)=>_sameFoodName(food.name,name)).toList();
    return matches.length==1 ? matches.single.id : '';
  }

  void removeMeal(MealEntry meal) => _nutritionRemoveMeal(this, meal);
  void addWater(){ensureCurrentDay();if(waterCups<20)waterCups++;notifyListeners();_save();}
  void completeWorkout(){ensureCurrentDay();workoutCompleted=true;notifyListeners();_save();}
  void toggleEquipment(String name,bool value){equipment[name]=value;notifyListeners();_save();}

  /// Marks the first-run onboarding wizard as done (or explicitly
  /// skipped) and persists it -- AppStateGate stops showing
  /// OnboardingWizardScreen once this is true. Call after any profile
  /// fields the wizard collected have already been set directly on this
  /// instance (same "set fields, then notify+save once" pattern as
  /// _profileAddWeight/toggleEquipment above), so this single call covers
  /// both.
  void finishOnboarding(){onboardingCompleted=true;notifyListeners();_save();}

  void updateProfile({
    required String name,required double weight,required double target,
    required int calories,required int protein,String? goal,String? activity,
    int? workoutDays,String? style,bool? keepKosher,bool? separateMeatDairy,
    int? waitMinutes,int? dailyStartMinutes,int? waterReminderMinutes,
    int? waterTarget,
  }) => _profileUpdate(
    this,
    name:name,
    weight:weight,
    target:target,
    calories:calories,
    protein:protein,
    goal:goal,
    activity:activity,
    workoutDays:workoutDays,
    style:style,
    keepKosher:keepKosher,
    separateMeatDairy:separateMeatDairy,
    waitMinutes:waitMinutes,
    dailyStartMinutes:dailyStartMinutes,
    waterReminderMinutes:waterReminderMinutes,
    waterTarget:waterTarget,
  );

  bool get shouldRemindToDrink => _profileShouldRemindToDrink(this);

  int suggestedCalories() => _profileSuggestedCalories(this);
  int suggestedProtein() => _profileSuggestedProtein(this);
  String get dailyInsight => _nutritionDailyInsight(this);
  String get weightTrend => _profileWeightTrend(this);
  void addWeight(double value) => _profileAddWeight(this, value);
  void generateWeeklyPlan({bool save=true}) =>
      _nutritionGenerateWeeklyPlan(this, save: save);

  /// Planned shopping need in grams per food name (eggs: unit count).
  Map<String,double> get shoppingTotals => _shoppingTotalsFor(this);
  void toggleShopping(String item,bool value){shoppingChecked[item]=value;notifyListeners();_save();}
  Map<String,double> get last7DayConsumption => _last7DayConsumptionFor(this);

  void buildSmartShoppingList({bool force=false}) {
    if(shoppingInitialized && !force) return;
    // Compute the replacement list before clearing: _smartShoppingItemsFor
    // reads the current shoppingItems (checked state, manual haveAtHome
    // overrides) to carry them into the rebuilt list, so it must run against
    // the still-populated list. A `..clear()..addAll(_smartShoppingItemsFor(this))`
    // cascade evaluates clear() before the addAll argument, which would hand
    // it an already-empty list.
    final next = _smartShoppingItemsFor(this);
    shoppingItems
      ..clear()
      ..addAll(next);
    shoppingInitialized=true;
    notifyListeners();
    _save();
  }

  void addShoppingItem(String name,double quantity,String unit,String category){
    shoppingItems.add(ShoppingItem(
      id:DateTime.now().microsecondsSinceEpoch.toString(),name:name,
      quantity:quantity,unit:unit,category:category,source:'ידני',
    ));
    shoppingInitialized=true; notifyListeners(); _save();
  }
  void updateShoppingItem(ShoppingItem item,{String? name,double? quantity,String? unit,String? category,double? haveAtHome}){
    if(name!=null)item.name=name;if(quantity!=null)item.quantity=quantity;if(unit!=null)item.unit=unit;
    if(category!=null)item.category=category;
    if(haveAtHome!=null){item.haveAtHome=haveAtHome;item.haveAtHomeOverride=true;}
    notifyListeners();_save();
  }
  void deleteShoppingItem(ShoppingItem item){
    shoppingItems.remove(item);
    deletedShoppingItemIds[item.id] = DateTime.now().toUtc();
    notifyListeners();_save();
  }
  void toggleSmartShopping(ShoppingItem item,bool value){item.checked=value;notifyListeners();_save();}

  PantryItem? pantryByName(String name) => _pantryByExactName(this, name);

  /// Finds the pantry entry that [name] (or [foodId]) refers to. Food id
  /// first; the exact normalized name is only the fallback (rule #6). When
  /// the new name has no unique catalog id, an equal-named entry still
  /// matches even if that entry carries an id -- otherwise the same product
  /// was added twice (once with an id, once without).
  PantryItem? pantryItemNamed(String name,{String foodId=''}){
    if(foodId.isEmpty){
      foodId=_foodIdForUniqueName(name);
    }
    for(final p in pantryItems){
      final isSame=foodId.isNotEmpty
          ? (p.foodId.isNotEmpty ? p.foodId==foodId : _sameFoodName(p.name,name))
          : _sameFoodName(p.name,name);
      if(isSame) return p;
    }
    return null;
  }

  PantryAddResult addPantryItem(
    String name,
    double quantity,
    String unit,
    String category, {
    double? lowStockThreshold,
    String foodId = '',
  }) {
    if(foodId.isEmpty){
      foodId=_foodIdForUniqueName(name);
    }
    final existing=pantryItemNamed(name,foodId:foodId);
    if (existing != null) {
      // Convert into the existing entry's unit instead of adding raw
      // numbers across dimensions (e.g. 500 גרם bought must not become
      // +500 יחידות). If conversion is impossible, change nothing and say
      // so -- never drop the quantity silently or create a duplicate.
      FoodItem? food;
      for(final candidate in allFoods){
        if((foodId.isNotEmpty && candidate.id==foodId) ||
            _sameFoodName(candidate.name,name)){ food=candidate; break; }
      }
      final converted=_convertQuantityUnit(quantity,unit,existing.unit,food);
      if(converted==null) return PantryAddResult.unitMismatch;
      existing.quantity += converted;
      if(foodId.isNotEmpty) existing.foodId=foodId;
      // Adding stock to an existing item is stock only: its category and
      // alert threshold stay as the user set them (the threshold is edited
      // through updatePantryItem). A category is only filled when empty.
      if (existing.category.isEmpty) existing.category = category;
      notifyListeners();
      _save();
      return PantryAddResult.merged;
    }
    pantryItems.add(PantryItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      foodId: foodId,
      name: name,
      quantity: quantity,
      unit: unit,
      category: category,
      lowStockThreshold: lowStockThreshold ?? 1,
    ));
    notifyListeners();
    _save();
    return PantryAddResult.added;
  }

  void updatePantryItem(
    PantryItem item, {
    String? name,
    double? quantity,
    String? unit,
    String? category,
    double? lowStockThreshold,
  }) {
    if (name != null && name != item.name) {
      item.name = name;
      item.foodId = _foodIdForUniqueName(name);
    } else if (name != null) {
      item.name = name;
    }
    if (quantity != null) item.quantity = quantity;
    if (unit != null) item.unit = unit;
    if (category != null) item.category = category;
    if (lowStockThreshold != null) item.lowStockThreshold = lowStockThreshold;
    notifyListeners();
    _save();
  }

  void deletePantryItem(PantryItem item) {
    pantryItems.remove(item);
    deletedPantryItemIds[item.id] = DateTime.now().toUtc();
    notifyListeners();
    _save();
  }

  // Custom equipment: added/edited by the user (manually or via AI photo
  // recognition). Adds a new item by id, or replaces the existing one with
  // the same id — matching the addPantryItem/updatePantryItem split, but as
  // a single upsert since the UI editor always has the full replacement item
  // on hand (see EquipmentScreen).
  void upsertCustomEquipmentItem(CustomEquipmentItem item) {
    final index = customEquipment.indexWhere((e) => e.id == item.id);
    if (index >= 0) {
      customEquipment[index] = item;
    } else {
      customEquipment.add(item);
    }
    notifyListeners();
    _save();
  }

  void deleteCustomEquipmentItem(CustomEquipmentItem item) {
    customEquipment.removeWhere((e) => e.id == item.id);
    deletedCustomEquipmentIds[item.id] = DateTime.now().toUtc();
    notifyListeners();
    _save();
  }

  /// One-time import of equipment created before this field existed on
  /// `AppState`, when it lived only in the local-only `EquipmentStore`
  /// (`stage12_custom_equipment_v1`). Guarded by `customEquipmentMigrated`
  /// (not by "is customEquipment empty") so a second call — e.g. the next
  /// app start, which reloads the same never-cleared legacy store — can't
  /// duplicate items or resurrect ones the user has since deleted: once
  /// migrated, the flag alone blocks every later call, even after the user
  /// deletes everything and the list is empty again.
  void migrateLegacyCustomEquipment(List<CustomEquipmentItem> legacyItems) {
    if (customEquipmentMigrated) return;
    customEquipmentMigrated = true;
    if (legacyItems.isNotEmpty) {
      customEquipment.addAll(legacyItems);
    }
    notifyListeners();
    _save();
  }

  void addPurchasedShoppingToPantry() {
    final bought = shoppingItems.where((x) => x.checked).toList();
    final unconvertible = <ShoppingItem>{};
    for (final item in bought) {
      final r = addPantryItem(item.name, item.quantity, item.unit, item.category);
      // A purchase that cannot be converted into the pantry's unit stays on
      // the shopping list rather than vanishing.
      if (r == PantryAddResult.unitMismatch) unconvertible.add(item);
    }
    shoppingItems.removeWhere((x) => x.checked && !unconvertible.contains(x));
    notifyListeners();
    _save();
  }

  void consumeFromPantryByMeal(MealEntry meal) {
    PantryItem? item;
    for(final p in pantryItems){
      if(meal.foodId.isNotEmpty && p.foodId==meal.foodId){ item=p; break; }
    }
    if(item==null){
      for(final p in pantryItems){
        if(meal.foodId.isNotEmpty && p.foodId.isNotEmpty) continue;
        if(_sameFoodName(p.name,meal.name)){ item=p; break; }
      }
    }
    if(item==null) return;

    double used=meal.quantity;
    if(meal.foodId=='egg' || _sameFoodName(meal.name,'ביצה')){
      used=meal.grams/50.0;
    }else if(item.unit.contains('גרם')){
      used=meal.grams;
    }else if(item.unit.contains('ק״ג') || item.unit.contains('קג')){
      used=meal.grams/1000.0;
    }
    item.quantity=(item.quantity-used).clamp(0,double.infinity).toDouble();
  }

  List<PantryItem> get lowStockPantry =>
      pantryItems.where((p) => p.isLow).toList();

  String get pantryInsight {
    if (pantryItems.isEmpty) {
      return 'המזווה עדיין ריק. אפשר להוסיף מוצרים ידנית או להעביר אליו פריטים שסומנו כנקנו.';
    }
    if (lowStockPantry.isNotEmpty) {
      return '${lowStockPantry.length} מוצרים עומדים להיגמר.';
    }
    return 'המלאי בבית נראה טוב כרגע.';
  }

  List<WorkoutExercise> get todayWorkout => _fitnessTodayWorkout(this);
  WorkoutExercise alternativeFor(WorkoutExercise current) =>
      _fitnessAlternativeFor(this, current);
  List<String> get smartFoodSuggestions => _nutritionSmartFoodSuggestions(this);
  List<FoodItem> get smartSnackSuggestions => _nutritionSmartSnackSuggestions(this);
  String get kosherStateText => _kosherStateText(this);

  Map<String, dynamic> coachAiContext() => _coachAiContext(this);
  Map<String, dynamic> fitnessAiContext() => _fitnessAiContext(this);
  void recordWorkoutMuscleGroups(List<String> groups) {
    _fitnessRecordMuscleGroups(this, groups);
    notifyListeners();
  }

  /// Most recent completed (non-warmup) set logged for this exercise name,
  /// across any day -- used to prefill "last time" weight/reps defaults.
  SetLog? lastSetFor(String exerciseName) {
    SetLog? latest;
    for (final log in workoutSetLogs) {
      if (log.exerciseName != exerciseName || !log.completed || log.isWarmup) {
        continue;
      }
      if (latest == null || log.completedAt.isAfter(latest.completedAt)) {
        latest = log;
      }
    }
    return latest;
  }

  /// Logs or updates one set for [exerciseName] on the current logical day
  /// (see dayKeyAt/rule #3 -- never raw DateTime.day). Replaces any existing
  /// entry with the same exerciseName+setIndex+dayKey so re-finishing a set
  /// (e.g. after editing weight/reps) overwrites rather than duplicates.
  void logSet({
    required String exerciseName,
    required int setIndex,
    required double weightKg,
    required int reps,
    bool isWarmup = false,
  }) {
    // save:false -- this method's own _save() below (after the set is
    // added) already covers persisting the day-key change, and firing both
    // as separate fire-and-forget saves risks the earlier (staler) one
    // finishing last and clobbering the newer write.
    ensureCurrentDay(save: false);
    final dayKey = dailyStateKey;
    final now = DateTime.now();
    workoutSetLogs.removeWhere((log) =>
        log.dayKey == dayKey &&
        log.exerciseName == exerciseName &&
        log.setIndex == setIndex);
    workoutSetLogs.add(SetLog(
      id: '${dayKey}_${exerciseName}_${setIndex}_${now.microsecondsSinceEpoch}',
      dayKey: dayKey,
      exerciseName: exerciseName,
      setIndex: setIndex,
      weightKg: weightKg,
      reps: reps,
      completed: true,
      isWarmup: isWarmup,
      completedAt: now,
    ));
    notifyListeners();
    _save();
  }

  /// Completed sets for [exerciseName] logged today, keyed by setIndex --
  /// what the "2/3 סטים" progress on an exercise row and the set-logging
  /// sheet's pre-filled rows are built from.
  Map<int, SetLog> todaysSetsFor(String exerciseName) {
    final dayKey = dailyStateKey.isEmpty ? dayKeyAt(DateTime.now()) : dailyStateKey;
    final result = <int, SetLog>{};
    for (final log in workoutSetLogs) {
      if (log.dayKey == dayKey && log.exerciseName == exerciseName && log.completed) {
        result[log.setIndex] = log;
      }
    }
    return result;
  }

  String coachResponse(String question){
    final q=question.trim();
    final kosher=kosherStateText;
    if(q.contains('יעד')||q.contains('מטרה')||q.contains('פרופיל')){
      return 'המטרה שהגדרת היא $primaryGoal, עם $workoutDaysPerWeek אימונים בשבוע ורמת פעילות $activityLevel. היעד היומי כרגע הוא $calorieTarget קלוריות ו-$proteinTarget גרם חלבון. אפשר לשנות אותם במסך הפרופיל.';
    }
    if(q.contains('התקדמות')||q.contains('משקל')){
      return '$weightTrend היום ציון הדרך החשוב יותר הוא עקביות: $dailyInsight';
    }
    if(q.contains('אימון')||q.contains('כושר')||q.contains('מכשיר')){
      final names=todayWorkout.map((e)=>e.name).join(', ');
      return '$kosher. לגבי הכושר: לפי הציוד שסימנת, האימון המתאים כרגע כולל $names. אם מכשיר תפוס, אוכל להציע חלופה מאותו סוג תנועה.';
    }
    if(q.contains('רעב')||q.contains('לאכול')||q.contains('נשנ')){
      return '$kosher. נשארו לך כ-$remainingCalories קלוריות וכ-${remainingProtein.toStringAsFixed(0)} גרם חלבון ליעד. הייתי בוחר אחת מהאפשרויות: ${smartFoodSuggestions.join(' / ')}.';
    }
    if(q.contains('שבוע')||q.contains('תפריט')||q.contains('קניות')){
      return 'יש לך תפריט שבועי דינמי ורשימת קניות שנגזרת ממנו. כרגע הרשימה כוללת ${shoppingTotals.length} סוגי מוצרים. אפשר לרענן את התפריט והקניות יחד.';
    }
    return 'היום אכלת $caloriesEaten מתוך $calorieTarget קלוריות ו-${proteinEaten.toStringAsFixed(0)} מתוך $proteinTarget גרם חלבון. $kosher. הצעד הבא שאני מציע: ${smartFoodSuggestions.first}.';
  }
}

class AppStateScope extends InheritedNotifier<AppState> {
  const AppStateScope({super.key,required AppState state,required super.child}):super(notifier:state);
  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppStateScope>();
    final value = scope?.notifier;
    if (value == null) {
      throw FlutterError('AppStateScope לא נמצא או שאין בו AppState פעיל');
    }
    return value;
  }
}
