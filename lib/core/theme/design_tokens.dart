import 'package:flutter/material.dart';

/// Visual language of the home/progress redesign (warm cream background,
/// white rounded cards, teal primary, orange for the one main action per
/// screen). Local to the screens that adopt it: the rest of the app still
/// uses [AppTheme] until it is moved over screen by screen.
class FitDesign {
  static const cream = Color(0xFFFAF3E8);
  static const teal = Color(0xFF0EA5A4);
  static const tealSoft = Color(0xFFD7F3F1);
  static const orange = Color(0xFFF97316);
  static const orangeSoft = Color(0xFFFFE9D6);
  static const greenSoft = Color(0xFFDDF4E4);
  static const green = Color(0xFF2E9B5B);
  static const textDark = Color(0xFF1F2328);
  static const textMuted = Color(0xFF7A7164);
  static const track = Color(0xFFEFE6D8);

  static const cardRadius = 24.0;
  static const cardGap = 14.0;

  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: const Color(0xFF3B2F1E).withValues(alpha: .07),
          blurRadius: 22,
          offset: const Offset(0, 8),
        ),
      ];

  static BoxDecoration get card => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(cardRadius),
        boxShadow: cardShadow,
      );

  /// 1840 -> "1,840".
  static String number(num value) {
    final digits = value.round().abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return value < 0 ? '-$buffer' : buffer.toString();
  }

  /// Icon inside a rounded pastel square, as in the mockups.
  static Widget iconBadge(IconData icon, Color background, Color foreground,
          {double size = 40}) =>
      Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(size * .36),
        ),
        child: Icon(icon, color: foreground, size: size * .52),
      );

  /// Small pastel tag, e.g. "420 קק״ל".
  static Widget chip(String text, Color background, Color foreground) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: foreground,
          ),
        ),
      );
}

const hebrewWeekdayNames = [
  'ראשון',
  'שני',
  'שלישי',
  'רביעי',
  'חמישי',
  'שישי',
  'שבת',
];

const hebrewWeekdayLetters = ['א', 'ב', 'ג', 'ד', 'ה', 'ו', 'ש'];

const hebrewMonthNames = [
  'בינואר',
  'בפברואר',
  'במרץ',
  'באפריל',
  'במאי',
  'ביוני',
  'ביולי',
  'באוגוסט',
  'בספטמבר',
  'באוקטובר',
  'בנובמבר',
  'בדצמבר',
];

/// "יום שלישי, 30 בדצמבר" for a (logical) date.
String hebrewDayAndDate(DateTime date) =>
    'יום ${hebrewWeekdayNames[date.weekday % 7]}, ${date.day} ${hebrewMonthNames[date.month - 1]}';
