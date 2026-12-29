import 'package:flutter/material.dart';

/// Plain-language summary of what the app does with the user's data.
/// Every point here describes behaviour that exists in the code today; keep
/// it in step with the app (new data flows must be added here).
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const sections = <(String, String)>[
    (
      'הנתונים נשמרים אצלך קודם',
      'הפרופיל, הארוחות, המזווה, המשקל והאימונים נשמרים במכשיר שלך ועובדים גם בלי '
          'אינטרנט.',
    ),
    (
      'סנכרון בין מכשירים',
      'כשאתה מחובר לחשבון, הנתונים האלה מסתנכרנים לענן כדי שיהיו זמינים בכל מכשיר. '
          'השרת נמצא באירופה (פרנקפורט). ההתחברות נשמרת בעוגייה מאובטחת, והסיסמה '
          'אינה נשמרת באפליקציה.',
    ),
    (
      'מאמן AI וזיהוי בצילום',
      'כשאתה שואל את המאמן, מעריך ארוחה או מצלם ציוד או תווית תזונה, השאלה או '
          'התמונה נשלחות לשירות AI של Cloudflare כדי לקבל תשובה. למאמן נשלח גם '
          'הקשר בסיסי: המטרה, יעדי הקלוריות והחלבון, מה אכלת היום והאימון של היום. '
          'התשובות של ה־AI מוצגות לך לבדיקה ולעריכה ואינן נשמרות אוטומטית.',
    ),
    (
      'סריקת ברקוד',
      'בסריקת ברקוד, מספר הברקוד נשלח למאגר הציבורי Open Food Facts כדי להביא את '
          'פרטי המוצר.',
    ),
    (
      'כשרות',
      'הגדרות הכשרות נקבעות רק לפי הבחירה שלך בפרופיל. האפליקציה לא מסיקה כשרות '
          'מתמונה או מ־AI.',
    ),
    (
      'התנתקות ומחיקה',
      'ההתנתקות מהפרופיל משאירה עותק מקומי של הנתונים במכשיר. אפשר למחוק פריטים '
          'בודדים (ארוחות, מזונות, מוצרים) מתוך האפליקציה. מחיקת חשבון מלאה, כולל '
          'הנתונים בענן, עדיין אינה זמינה בתוך האפליקציה.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('פרטיות ונתונים')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final (title, body) in sections)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(body),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
