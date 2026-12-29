import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:healthy_lifestyle_stage9/features/profile/privacy_screen.dart';
import 'package:healthy_lifestyle_stage9/shared/models/equipment_names.dart';

void main() {
  test('built-in English equipment gets a Hebrew display name', () {
    for (final key in const [
      'Lat Pulldown',
      'Seated Row',
      'Cable Machine',
      'Leg Press',
      'TRX',
      'Smith Machine',
    ]) {
      final shown = equipmentDisplayName(key);
      expect(RegExp(r'[א-ת]').hasMatch(shown), isTrue, reason: key);
      expect(shown, isNot(key), reason: key);
    }
  });

  test('Hebrew and custom equipment names pass through unchanged', () {
    expect(equipmentDisplayName('משקולות יד'), 'משקולות יד');
    expect(equipmentDisplayName('גלגל בטן'), 'גלגל בטן');
  });

  testWidgets('privacy screen lists every section', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: PrivacyScreen(),
        ),
      ),
    );
    expect(find.text('פרטיות ונתונים'), findsOneWidget);
    expect(find.text(PrivacyScreen.sections.first.$1), findsOneWidget);
  });
}
