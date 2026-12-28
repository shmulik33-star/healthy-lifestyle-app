enum KosherFoodType { meat, dairy, pareve }

/// A sensible one-tap portion of a food: which household unit, how many of
/// it, and the resulting grams. Used by quick-log surfaces (the snack
/// sheet) that log without asking the user to pick a unit first.
typedef FoodPortion = ({String unit, double quantity, double grams});

enum KosherStatus { kosher, notKosher, unknown }

const foodCategories = <String>[
  'בשר ועוף',
  'דגים',
  'ביצים',
  'מוצרי חלב',
  'לחמים ודגנים',
  'קטניות',
  'ירקות',
  'פירות',
  'אגוזים וזרעים',
  'ממרחים ורטבים',
  'חטיפים וממתקים',
  'משקאות',
  'מאפים ומזון מוכן',
  'מזון קפוא',
  'אחר',
];

bool isKnownFoodCategory(String category) => foodCategories.contains(category);

String kosherLabel(KosherFoodType type) => switch (type) {
  KosherFoodType.meat => 'בשרי',
  KosherFoodType.dairy => 'חלבי',
  KosherFoodType.pareve => 'פרווה',
};

String kosherStatusLabel(KosherStatus status) => switch (status) {
  KosherStatus.kosher => 'כשר',
  KosherStatus.notKosher => 'לא כשר',
  KosherStatus.unknown => 'כשרות לא ידועה',
};

class FoodItem {
  const FoodItem({
    required this.id,
    required this.name,
    required this.category,
    required this.type,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatPer100g,
    required this.units,
    this.categoryDetail = '',
    this.kosherStatus = KosherStatus.kosher,
    this.userCreated = false,
    this.barcode,
  });

  final String id;
  final String name;
  final String category;
  final String categoryDetail;
  final KosherFoodType type;
  final KosherStatus kosherStatus;
  final double caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatPer100g;
  final Map<String, double> units;
  final bool userCreated;

  /// Product barcode (EAN/UPC), when this food was added via barcode scan
  /// (see the "quick add" flow). Null for hand-entered and built-in catalog
  /// foods -- optional and additive, so existing saved foods without one
  /// keep loading exactly as before.
  final String? barcode;

  String get displayCategory =>
      category == 'אחר' && categoryDetail.trim().isNotEmpty
          ? 'אחר · ${categoryDetail.trim()}'
          : category;

  double gramsFor(String unit, double quantity) => (units[unit] ?? 1) * quantity;
  int caloriesFor(String unit, double quantity) =>
      (gramsFor(unit, quantity) * caloriesPer100g / 100).round();
  double proteinFor(String unit, double quantity) =>
      gramsFor(unit, quantity) * proteinPer100g / 100;
  double carbsFor(String unit, double quantity) =>
      gramsFor(unit, quantity) * carbsPer100g / 100;
  double fatFor(String unit, double quantity) =>
      gramsFor(unit, quantity) * fatPer100g / 100;

  /// The portion a one-tap quick log should use. Never blindly the first
  /// unit in [units]: a custom food whose first unit is 'גרם' (1g) used to
  /// show as a 5-calorie snack and log a single gram. Instead pick the
  /// household unit closest to a ~100g serving (log-scale, so 50g and 200g
  /// are equally close), ignoring spoon/gram-sized units when a real
  /// serving unit exists. When only tiny units exist, scale the quantity
  /// up to a ~100g portion instead of logging one gram.
  FoodPortion get defaultPortion {
    final entries = units.entries.where((e) => e.value > 0).toList();
    if (entries.isEmpty) {
      return (unit: 'מנה', quantity: 1, grams: 100);
    }
    final servings = entries.where((e) => e.value >= 15).toList();
    if (servings.isNotEmpty) {
      servings.sort((a, b) {
        double distance(double grams) =>
            (grams / 100).abs() < 1 ? 100 / grams : grams / 100;
        return distance(a.value).compareTo(distance(b.value));
      });
      final best = servings.first;
      return (unit: best.key, quantity: 1, grams: best.value);
    }
    final largest = entries.reduce((a, b) => a.value >= b.value ? a : b);
    final quantity = (100 / largest.value).ceilToDouble();
    return (
      unit: largest.key,
      quantity: quantity,
      grams: largest.value * quantity,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'categoryDetail': categoryDetail,
        'type': type.name,
        'kosherStatus': kosherStatus.name,
        'caloriesPer100g': caloriesPer100g,
        'proteinPer100g': proteinPer100g,
        'carbsPer100g': carbsPer100g,
        'fatPer100g': fatPer100g,
        'units': units,
        'userCreated': userCreated,
        'barcode': barcode,
      };

  factory FoodItem.fromJson(Map<String, dynamic> json) {
    final rawCategory = json['category']?.toString().trim() ?? '';
    final rawDetail = json['categoryDetail']?.toString().trim() ?? '';
    final category = isKnownFoodCategory(rawCategory) ? rawCategory : 'אחר';
    final categoryDetail = category == 'אחר'
        ? (rawDetail.isNotEmpty
            ? rawDetail
            : rawCategory != 'אחר'
                ? rawCategory
                : '')
        : rawDetail;

    return FoodItem(
      id: json['id']?.toString() ??
          'custom_${DateTime.now().microsecondsSinceEpoch}',
      name: json['name']?.toString() ?? 'מזון חדש',
      category: category,
      categoryDetail: categoryDetail,
      type: KosherFoodType.values.firstWhere(
        (value) => value.name == json['type'],
        orElse: () => KosherFoodType.pareve,
      ),
      kosherStatus: KosherStatus.values.firstWhere(
        (value) => value.name == json['kosherStatus'],
        orElse: () => KosherStatus.unknown,
      ),
      caloriesPer100g: (json['caloriesPer100g'] ?? 0).toDouble(),
      proteinPer100g: (json['proteinPer100g'] ?? 0).toDouble(),
      carbsPer100g: (json['carbsPer100g'] ?? 0).toDouble(),
      fatPer100g: (json['fatPer100g'] ?? 0).toDouble(),
      units: Map<String, double>.from(
        ((json['units'] as Map?) ?? {'מנה': 100}).map(
          (key, value) => MapEntry(
            key.toString(),
            (value as num).toDouble(),
          ),
        ),
      ),
      userCreated: json['userCreated'] == true,
      barcode: json['barcode']?.toString(),
    );
  }
}


/// Plain-Hebrew sanity warnings for a hand-entered custom food, shown
/// before saving so a typo (calories for a whole package typed as
/// per-100g, a missing decimal point) doesn't quietly poison every
/// future log. Warnings only -- the user can always save anyway, and
/// existing foods are never altered automatically.
List<String> foodSanityWarnings({
  required double caloriesPer100g,
  required double proteinPer100g,
  required double carbsPer100g,
  required double fatPer100g,
  required double unitGrams,
  String name = '',
  KosherFoodType? kosherType,
}) {
  final warnings = <String>[];
  if (caloriesPer100g <= 0) {
    warnings.add('לא הוזנו קלוריות ל־100 גרם.');
  } else if (caloriesPer100g > 900) {
    warnings.add(
      'הקלוריות ל־100 גרם גבוהות מאוד (${caloriesPer100g.round()}) — '
      'אפילו שמן הוא כ־900. אולי הוזנו קלוריות לחבילה שלמה?',
    );
  }
  final macros = {
    'חלבון': proteinPer100g,
    'פחמימות': carbsPer100g,
    'שומן': fatPer100g,
  };
  macros.forEach((label, value) {
    if (value < 0 || value > 100) {
      warnings.add('$label ל־100 גרם לא יכול להיות ${value.round()} גרם.');
    }
  });
  final macroTotal = proteinPer100g + carbsPer100g + fatPer100g;
  if (macroTotal > 105) {
    warnings.add(
      'סך החלבון, הפחמימות והשומן הוא ${macroTotal.round()} גרם '
      'ל־100 גרם מזון — יותר מהמזון עצמו.',
    );
  }
  if (caloriesPer100g > 0 && macroTotal > 0) {
    final macroCalories =
        proteinPer100g * 4 + carbsPer100g * 4 + fatPer100g * 9;
    final diff = (macroCalories - caloriesPer100g).abs();
    if (diff > 60 && diff > caloriesPer100g * 0.45) {
      warnings.add(
        'הקלוריות (${caloriesPer100g.round()}) לא מסתדרות עם הערכים '
        'התזונתיים (כ־${macroCalories.round()} קלוריות מהחלבון, '
        'הפחמימות והשומן).',
      );
    }
  }
  // Kosher-label sanity: a name that plainly says dairy/meat but is
  // classified otherwise (e.g. "גבינה במרקם שמנת" marked pareve, seen in
  // preview QA) would slip into a meat meal plan. Warning only -- the
  // user's explicit classification always wins (golden rule #4), and
  // pareve substitutes exist, so saving anyway stays possible.
  if (kosherType != null && name.trim().isNotEmpty) {
    final n = name.replaceAll('חלבון', '');
    const dairyWords = ['גבינה', 'יוגורט', 'קוטג', 'שמנת', 'חמאה', 'חלב'];
    const meatWords = ['בקר', 'עוף', 'הודו', 'כבש', 'בשר'];
    if (kosherType != KosherFoodType.dairy &&
        dairyWords.any(n.contains)) {
      warnings.add(
        'השם מרמז על מוצר חלבי, אבל הסיווג הכשרותי אינו חלבי. '
        'אם זה באמת חלבי, כדאי לתקן את הסיווג כדי שלא ייכנס '
        'לתפריט אחרי ארוחה בשרית.',
      );
    } else if (kosherType != KosherFoodType.meat &&
        meatWords.any(n.contains)) {
      warnings.add(
        'השם מרמז על מוצר בשרי, אבל הסיווג הכשרותי אינו בשרי. '
        'אם זה באמת בשרי, כדאי לתקן את הסיווג.',
      );
    }
  }
  if (unitGrams <= 0) {
    warnings.add('משקל המידה הביתית חייב להיות גדול מאפס.');
  } else if (unitGrams > 2000) {
    warnings.add(
      'המידה הביתית שוקלת ${unitGrams.round()} גרם — נשמע כמו חבילה '
      'שלמה, לא מנה אחת.',
    );
  }
  return warnings;
}
