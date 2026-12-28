# FIT HAPPENS — README לעוזר

מסמך היכרות קצר לעוזר (אדם או AI) שמקבל גישה לפרויקט. **אין כאן סודות.** אל תבקש ואל תעביר ערכי מפתחות; מספיקה גישת קריאה לריפו.

## 1. קוד המקור
- GitHub: https://github.com/shmulik33-star/healthy-lifestyle-app (ענף ראשי: `main`).
- הקוד נמצא בריפו הזה, ולא בתיקייה מקומית ספציפית.
- הקובץ `CLAUDE.md` בשורש הריפו מכיל את כללי הפרויקט המחייבים והיסטוריית שינויים. קרא אותו ראשון.

## 2. טכנולוגיה
- Flutter Web 3.44.9 (Dart SDK `>=3.9.0 <4.0.0`).
- `AppState extends ChangeNotifier` מרכזי, מפוצל ל-part files: `app_state_nutrition`, `_shopping`, `_fitness`, `_profile`.
- אחסון מקומי ב-SharedPreferences (עיקרון local-first: האפליקציה חייבת לעבוד offline).
- ניווט עם go_router (`StatefulShellRoute.indexedStack`).
- צד שרת: Cloudflare Pages Functions בתיקיית `functions/`, ו-Workers AI לזיהוי תמונות.

## 3. אירוח ופרסום
- Cloudflare Pages, פרויקט `healthy-lifestyle-app`.
  - Production: https://healthy-lifestyle-app.pages.dev
  - Preview יציב: https://preview.healthy-lifestyle-app.pages.dev (לבדיקות cross-device. לא להשתמש ב-hash URL).
- הפרסום עובד דרך GitHub Actions (`.github/workflows/flutter-ci.yml`) ב-Direct Upload, ולא דרך חיבור ישיר של Cloudflare לריפו. לא ניתן לבצע Retry לפריסה ב-Cloudflare.
- זרימת ה-CI: analyze ← tests ← build ← preview deploy ← smoke ← production deploy (רק ב-`main`).
- לפרסום גרסה חדשה: ענף ← PR ← CI ירוק ← בדיקה ידנית ← merge ל-`main` ← אימות production.

## 4. Backend ומסד נתונים
- **Appwrite Cloud** (פרנקפורט), פרויקט `healthy-lifestyle-app-clean`, מזהה `6ac5fccb0004756daef1`.
- Auth ואחסון נתונים עוברים דרך מתאם same-origin תחת `/api/cloud/*` (`functions/_shared/appwrite-cloud.mjs`). מפתח השרת נשאר ב-Cloudflare ולא נחשף ללקוח.
- בחשבון Appwrite קיים גם פרויקט `healthy-lifestyle-app` (בלי clean). הוא לא בשימוש; אין למחוק או לשחזר אותו בלי לבדוק קודם מה יש בו.
- Supabase (`healthy-lifestyle-app`) הוא מקור ההגירה הישן בלבד, לא production. פרויקט Supabase `architect-ai-cloud-pilot` אינו קשור, ואסור לגעת בו.
- הערה: הפרויקט ב-Appwrite בתוכנית החינמית עלול להיות מושהה מחוסר פעילות. אם ההתחברות נכשלת עם `cloud_unavailable` (503), בדוק שהפרויקט לא מושהה, וצריך לשחזר אותו בקונסול (Restore).

## 5. משתני סביבה (שמות בלבד)
- **Cloudflare Pages, Production:** `APPWRITE_API_KEY` (secret), `APPWRITE_ORIGIN`, `APPWRITE_PREVIEW_ENABLED`.
- **Bindings בפונקציות:** `AUTH_RATE_LIMITER`, `LOGIN_LIMIT`.
- **GitHub Actions secrets:** `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`, `CLOUDFLARE_WORKERS_API_TOKEN` (ו-`GITHUB_TOKEN` אוטומטי).
- **זמן build:** `--dart-define=CLOUD_BACKEND=appwrite`.
- סקריפטי מיגרציה ב-`tool/` משתמשים גם ב-`APPWRITE_PRODUCTION_READY` ובעוד כמה `APPWRITE_*`; הם לא נדרשים להרצה רגילה.

## 6. הרצה מקומית
```
flutter pub get
flutter test
flutter run -d chrome --dart-define=CLOUD_BACKEND=appwrite
```
- בהרצה מקומית האפליקציה עובדת offline בלי ענן. התחברות וסנכרון דורשים את ה-Functions וה-secrets של Cloudflare, שלא נטענים מקומית. לבדיקות ענן יש להשתמש ב-preview.
- דרושה התחברות/הרשמה כדי לעבור את מסך הכניסה.

## כללי עבודה חשובים
- אל תתחיל rewrite ואל תמחק SharedPreferences.
- אל תכניס ל-client מפתחות (`APPWRITE_API_KEY`, טוקני Cloudflare).
- יום לוגי מתחיל ב-`dayStartMinutes` (ברירת מחדל 05:00), לא בחצות.
- UI בעברית תקנית, RTL.
- שינוי שנוגע בנתוני משתמש: PR, CI ירוק ובדיקה ידנית לפני merge.
