/// Hebrew display names for the built-in equipment.
///
/// The English strings ('Lat Pulldown', ...) are persisted/synced map keys
/// in `AppState.equipment` and exercise `equipment` fields, so they must not
/// be renamed. Screens show [equipmentDisplayName] instead; the English name
/// stays in parentheses where a gym user would recognize it on the machine.
const Map<String, String> _equipmentDisplayNames = {
  'Lat Pulldown': 'מכונת פולי עליון (Lat Pulldown)',
  'Seated Row': 'מכונת חתירה בישיבה (Seated Row)',
  'Cable Machine': 'מכונת כבלים (Cable Machine)',
  'Leg Press': 'מכונת לחיצת רגליים (Leg Press)',
  'TRX': 'רצועות TRX',
  'Smith Machine': 'מכונת סמית׳ (Smith Machine)',
};

/// Display name for an equipment key; unknown/custom names (already chosen
/// by the user, or Hebrew built-ins) are returned unchanged.
String equipmentDisplayName(String key) => _equipmentDisplayNames[key] ?? key;
