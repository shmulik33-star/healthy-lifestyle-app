import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../shared/models/app_state.dart';
import '../../shared/models/food.dart';
import 'barcode_scanner_screen.dart';
import 'nutrition_label_ai_service.dart';
import 'open_food_facts_service.dart';

/// How the barcode-scan option gets a barcode back -- same pattern as
/// QuickAddFoodSheet's own BarcodeScan typedef (not imported from there to
/// avoid a circular import: quick_add_food_sheet.dart imports this file).
/// The real implementation pushes [BarcodeScannerScreen] (a live camera);
/// tests substitute a function that hands back a barcode directly.
typedef BarcodeScan = Future<String?> Function(NavigatorState navigator);

Future<String?> _pushBarcodeScanner(NavigatorState navigator) =>
    navigator.push<String>(
      MaterialPageRoute<String>(builder: (_) => const BarcodeScannerScreen()),
    );

class AddFoodToCatalogScreen extends StatefulWidget {
  const AddFoodToCatalogScreen({
    super.key,
    required this.state,
    this.editingFood,
    this.prefill,
    this.scanBarcode = _pushBarcodeScanner,
  });
  final AppState state;
  // When set, the screen edits this existing custom food in place (same id
  // on save) instead of creating a new one, and offers a delete action.
  final FoodItem? editingFood;
  // When set (and editingFood is not), prefills a *new* food's name/macros/
  // barcode from an external source (e.g. Open Food Facts via barcode
  // scan) for the user to review and correct -- same "AI/external data
  // fills the form, never saves it" rule as the nutrition-label flow (see
  // CLAUDE.md golden rule #5). Its id, category and kosher fields are
  // never read: kosher status in particular must stay an explicit user
  // choice (golden rule #4), so it's left at the form's own manual
  // default regardless of what a prefill draft carries.
  final FoodItem? prefill;
  final BarcodeScan scanBarcode;

  @override
  State<AddFoodToCatalogScreen> createState() => _AddFoodToCatalogScreenState();
}

class _AddFoodToCatalogScreenState extends State<AddFoodToCatalogScreen> {
  final name = TextEditingController();
  final categoryDetail = TextEditingController();
  final calories = TextEditingController();
  final protein = TextEditingController();
  final carbs = TextEditingController();
  final fat = TextEditingController();
  final unitName = TextEditingController(text: 'מנה');
  final unitGrams = TextEditingController(text: '100');

  String category = 'אחר';
  KosherFoodType kosherType = KosherFoodType.pareve;
  String? _barcode;

  Uint8List? _labelImageBytes;
  bool _scanningLabel = false;
  String _aiMessage = '';
  String _aiCode = '';
  double _aiConfidence = 0;

  @override
  void initState() {
    super.initState();
    final food = widget.editingFood;
    if (food != null) {
      name.text = food.name;
      categoryDetail.text = food.categoryDetail;
      calories.text = _formatNumber(food.caloriesPer100g);
      protein.text = _formatNumber(food.proteinPer100g);
      carbs.text = _formatNumber(food.carbsPer100g);
      fat.text = _formatNumber(food.fatPer100g);
      category = food.category;
      kosherType = food.type;
      _barcode = food.barcode;
      // units holds {customUnitName: grams, 'גרם': 1} — recover the
      // non-gram entry the user originally defined, if any.
      final customUnitEntries =
          food.units.entries.where((entry) => entry.key != 'גרם');
      if (customUnitEntries.isNotEmpty) {
        final customUnit = customUnitEntries.first;
        unitName.text = customUnit.key;
        unitGrams.text = _formatNumber(customUnit.value);
      }
      return;
    }

    final prefill = widget.prefill;
    if (prefill == null) return;
    _applyPrefill(prefill);
  }

  // Only name/macros/barcode are copied -- category and kosher fields
  // deliberately stay at the form's own manual defaults (see the `prefill`
  // field doc above). Shared by initState (widget.prefill) and the in-screen
  // barcode scan below, so both fill the form the same way.
  void _applyPrefill(FoodItem source) {
    if (source.name.isNotEmpty) name.text = source.name;
    if (source.caloriesPer100g > 0) calories.text = _formatNumber(source.caloriesPer100g);
    if (source.proteinPer100g > 0) protein.text = _formatNumber(source.proteinPer100g);
    if (source.carbsPer100g > 0) carbs.text = _formatNumber(source.carbsPer100g);
    if (source.fatPer100g > 0) fat.text = _formatNumber(source.fatPer100g);
    _barcode = source.barcode;
  }

  Future<void> _scanBarcodeForCatalog() async {
    final navigator = Navigator.of(context);
    final barcode = await widget.scanBarcode(navigator);
    if (barcode == null || barcode.isEmpty || !navigator.mounted || !mounted) {
      return;
    }

    // Local check first, no network: a barcode already in the catalog/custom
    // foods means there's nothing to fill in -- don't overwrite whatever the
    // user already typed.
    final existing = widget.state.foodByBarcode(barcode);
    if (existing != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('כבר קיים במאגר בשם ${existing.name}.')),
      );
      return;
    }

    unawaited(
      showDialog<void>(
        context: navigator.context,
        // This screen can be reached through go_router's per-tab nested
        // Navigator, so useRootNavigator must be false -- otherwise the
        // dialog opens on a different Navigator than the one that closes
        // it and never actually goes away (see CLAUDE.md golden rule #14).
        useRootNavigator: false,
        barrierDismissible: false,
        builder: (_) => const Center(
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(width: 16),
                  Text('בודק מול Open Food Facts…'),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    OpenFoodFactsProduct? product;
    String? errorMessage;
    try {
      product = await OpenFoodFactsService.lookup(barcode);
    } on OpenFoodFactsException catch (error) {
      errorMessage = error.message;
    } catch (_) {
      errorMessage = 'קרתה תקלה בבדיקה מול Open Food Facts.';
    } finally {
      if (navigator.mounted) navigator.pop(); // close the loading dialog
    }

    if (!mounted) return;

    setState(() {
      _applyPrefill(
        FoodItem(
          id: '',
          name: product?.name ?? '',
          category: category,
          type: kosherType,
          caloriesPer100g: product?.caloriesPer100g ?? 0,
          proteinPer100g: product?.proteinPer100g ?? 0,
          carbsPer100g: product?.carbsPer100g ?? 0,
          fatPer100g: product?.fatPer100g ?? 0,
          units: const {'גרם': 1},
          barcode: barcode,
        ),
      );
    });

    if (product?.found != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            errorMessage != null
                ? '$errorMessage אפשר למלא ידנית.'
                : 'לא מצאנו את המוצר הזה במאגר Open Food Facts. אפשר למלא ידנית.',
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    for (final c in [
      name,
      categoryDetail,
      calories,
      protein,
      carbs,
      fat,
      unitName,
      unitGrams,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String _formatNumber(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(1);

  String _mimeTypeFor(XFile file) {
    final reported = file.mimeType?.toLowerCase();
    if (reported == 'image/jpeg' ||
        reported == 'image/png' ||
        reported == 'image/webp') {
      return reported!;
    }
    final path = file.path.toLowerCase();
    if (path.endsWith('.png')) return 'image/png';
    if (path.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  Future<void> _pickLabelPhoto(ImageSource source) async {
    if (_scanningLabel) return;
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 82,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _labelImageBytes = bytes;
        _aiMessage = '';
        _aiCode = '';
        _aiConfidence = 0;
      });
      await _recognizeLabel(bytes, _mimeTypeFor(file));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _aiMessage = 'לא הצלחתי לפתוח את התמונה. אפשר לנסות שוב או להזין ידנית.';
        _aiCode = 'image_pick_failed';
      });
    }
  }

  Future<void> _recognizeLabel(Uint8List bytes, String mimeType) async {
    setState(() {
      _scanningLabel = true;
      _aiMessage = 'מפענח את התווית…';
      _aiCode = '';
      _aiConfidence = 0;
    });

    try {
      final suggestion = await NutritionLabelAiService.recognize(
        imageBytes: bytes,
        mimeType: mimeType,
      );
      if (!mounted) return;

      if (!suggestion.recognized) {
        setState(() {
          _aiMessage = suggestion.reason.isNotEmpty
              ? suggestion.reason
              : 'לא זוהתה טבלת ערכים תזונתיים ברורה. אפשר לצלם מקרוב יותר או להזין ידנית.';
          _aiConfidence = suggestion.confidence;
        });
        return;
      }

      if (name.text.trim().isEmpty && suggestion.name.isNotEmpty) {
        name.text = suggestion.name;
      }
      if (suggestion.caloriesPer100g > 0) {
        calories.text = _formatNumber(suggestion.caloriesPer100g);
      }
      if (suggestion.proteinPer100g > 0) {
        protein.text = _formatNumber(suggestion.proteinPer100g);
      }
      if (suggestion.carbsPer100g > 0) {
        carbs.text = _formatNumber(suggestion.carbsPer100g);
      }
      if (suggestion.fatPer100g > 0) {
        fat.text = _formatNumber(suggestion.fatPer100g);
      }
      if (suggestion.servingName.isNotEmpty && suggestion.servingGrams > 0) {
        unitName.text = suggestion.servingName;
        unitGrams.text = _formatNumber(suggestion.servingGrams);
      }

      setState(() {
        _aiConfidence = suggestion.confidence;
        _aiMessage = suggestion.reason.isNotEmpty
            ? suggestion.reason
            : 'הערכים זוהו והועתקו לטופס. יש לבדוק אותם לפני השמירה.';
      });
    } on NutritionLabelAiException catch (error) {
      if (!mounted) return;
      setState(() {
        _aiMessage = error.message;
        _aiCode = error.code;
      });
    } finally {
      if (mounted) setState(() => _scanningLabel = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final showKosherTypeField =
        widget.state.kosherEnabled && widget.state.meatDairySeparationEnabled;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.editingFood == null ? 'הוסף מזון למאגר' : 'עריכת מזון'),
        actions: [
          if (widget.editingFood != null)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'מחק מזון',
              onPressed: _confirmDelete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.editingFood == null) ...[
            OutlinedButton.icon(
              key: const Key('add_food_scan_barcode'),
              onPressed: _scanBarcodeForCatalog,
              icon: const Icon(Icons.qr_code_scanner_outlined),
              label: const Text('סרוק ברקוד'),
            ),
            const SizedBox(height: 12),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'צילום תווית + AI',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'צלם את טבלת הערכים התזונתיים מקרוב. ה־AI יציע ערכים ל־100 גרם, '
                    'אבל לא ישמור דבר לבד — אפשר לתקן הכול לפני הלחיצה על „שמור במאגר”.',
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          key: const Key('nutrition_label_camera'),
                          onPressed: _scanningLabel
                              ? null
                              : () => _pickLabelPhoto(ImageSource.camera),
                          icon: const Icon(Icons.photo_camera_outlined),
                          label: const Text('צלם תווית'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('nutrition_label_gallery'),
                          onPressed: _scanningLabel
                              ? null
                              : () => _pickLabelPhoto(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('מהגלריה'),
                        ),
                      ),
                    ],
                  ),
                  if (_labelImageBytes != null) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        height: 220,
                        width: double.infinity,
                        color: Theme.of(context).colorScheme.surfaceContainerLowest,
                        child: Image.memory(
                          _labelImageBytes!,
                          key: const Key('nutrition_label_preview'),
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'התמונה המלאה שנבחרה מוצגת כאן ונשלחת ל־AI ללא חיתוך.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                  if (_scanningLabel || _aiMessage.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      key: const Key('nutrition_label_ai_status'),
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_scanningLabel)
                            const LinearProgressIndicator()
                          else
                            Text(_aiMessage),
                          if (!_scanningLabel && _aiConfidence > 0) ...[
                            const SizedBox(height: 4),
                            Text(
                              'רמת ביטחון: ${(_aiConfidence * 100).round()}%',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                          if (!_scanningLabel && _aiCode.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'קוד אבחון: $_aiCode',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (_barcode != null) ...[
            const SizedBox(height: 12),
            Card(
              key: const Key('food_barcode_card'),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(Icons.qr_code_scanner, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('ברקוד נסרק: $_barcode'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          const Text('פרטי המזון', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          TextField(
            key: const Key('add_food_name_field'),
            controller: name,
            decoration: const InputDecoration(
              labelText: 'שם המזון',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: category,
            decoration: const InputDecoration(
              labelText: 'קטגוריה',
              border: OutlineInputBorder(),
            ),
            items: foodCategories
                .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                .toList(),
            onChanged: (v) => setState(() => category = v ?? 'אחר'),
          ),
          if (category == 'אחר') ...[
            const SizedBox(height: 10),
            TextField(
              controller: categoryDetail,
              decoration: const InputDecoration(
                labelText: 'פרט קטגוריה',
                hintText: 'לדוגמה: מאכלי שבת, אוכל מוכן, תוספות',
                border: OutlineInputBorder(),
              ),
            ),
          ],
          if (showKosherTypeField) ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<KosherFoodType>(
              initialValue: kosherType,
              decoration: const InputDecoration(
                labelText: 'סיווג כשרותי',
                border: OutlineInputBorder(),
              ),
              items: KosherFoodType.values
                  .map(
                    (v) => DropdownMenuItem(
                      value: v,
                      child: Text(kosherLabel(v)),
                    ),
                  )
                  .toList(),
              onChanged: (v) =>
                  setState(() => kosherType = v ?? KosherFoodType.pareve),
            ),
          ],
          const SizedBox(height: 16),
          const Text(
            'ערכים ל־100 גרם',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _num(calories, 'קלוריות')),
              const SizedBox(width: 8),
              Expanded(child: _num(protein, 'חלבון')),
            ],
          ),
          Row(
            children: [
              Expanded(child: _num(carbs, 'פחמימות')),
              const SizedBox(width: 8),
              Expanded(child: _num(fat, 'שומן')),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'מידה ביתית ראשונה',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: unitName,
                  decoration: const InputDecoration(
                    labelText: 'שם המידה',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: _num(unitGrams, 'גרם למידה')),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save_outlined),
            label: Text(widget.editingFood == null ? 'שמור במאגר' : 'שמור שינויים'),
          ),
        ],
      ),
    );
  }

  Widget _num(TextEditingController controller, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
          ),
        ),
      );

  Future<void> _save() async {
    final n = name.text.trim();
    if (n.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('יש להזין שם מזון.')),
      );
      return;
    }
    final detail = categoryDetail.text.trim();
    if (category == 'אחר' && detail.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('בחרת „אחר”. יש לפרט את הקטגוריה.')),
      );
      return;
    }
    final grams = double.tryParse(unitGrams.text.replaceAll(',', '.')) ?? 100;
    double parse(TextEditingController c) =>
        double.tryParse(c.text.replaceAll(',', '.')) ?? 0;
    final warnings = foodSanityWarnings(
      caloriesPer100g: parse(calories),
      proteinPer100g: parse(protein),
      carbsPer100g: parse(carbs),
      fatPer100g: parse(fat),
      unitGrams: grams,
      name: n,
      kosherType: kosherType,
    );
    if (warnings.isNotEmpty) {
      final saveAnyway = await showDialog<bool>(
        context: context,
        // Tab Navigator, not root -- golden rule #14.
        useRootNavigator: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('רגע, משהו לא מסתדר'),
          content: Text(
            '${warnings.join('\n')}\n\nאפשר לתקן, או לשמור בכל זאת אם '
            'הערכים נכונים.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('חזרה לתיקון'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('שמור בכל זאת'),
            ),
          ],
        ),
      );
      if (saveAnyway != true || !mounted) return;
    }
    // Editing keeps the same id so cloud sync treats this as an update to
    // the existing row (see CloudSyncService.syncCustomFoods), not a new
    // food alongside the old one.
    final id = widget.editingFood?.id ??
        'custom_${DateTime.now().microsecondsSinceEpoch}';
    final food = FoodItem(
      id: id,
      name: n,
      category: category,
      categoryDetail: category == 'אחר' ? detail : '',
      type: kosherType,
      // Kosher status is no longer a user-facing choice in this form -- the
      // single user this app serves keeps kosher, so every food saved here
      // is simply marked kosher (see CLAUDE.md golden rule #4: never infer
      // kosher status from AI/external data, but this is neither -- it's a
      // fixed default for a household that keeps kosher).
      kosherStatus: KosherStatus.kosher,
      caloriesPer100g: parse(calories),
      proteinPer100g: parse(protein),
      carbsPer100g: parse(carbs),
      fatPer100g: parse(fat),
      units: {
        unitName.text.trim().isEmpty ? 'מנה' : unitName.text.trim(): grams,
        'גרם': 1,
      },
      userCreated: true,
      barcode: _barcode,
    );
    widget.state.addCustomFood(food);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.editingFood == null ? '$n נוסף למאגר' : '$n עודכן',
        ),
      ),
    );
    Navigator.pop(context);
  }

  Future<void> _confirmDelete() async {
    final food = widget.editingFood;
    if (food == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('למחוק את המזון?'),
        content: Text('"${food.name}" יימחק מהמאגר האישי שלך בכל המכשירים.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('ביטול'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('מחק'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    widget.state.deleteCustomFood(food);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${food.name} נמחק')),
    );
    Navigator.pop(context);
  }
}
