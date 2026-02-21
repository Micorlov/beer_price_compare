# Beer Price Compare

אפליקציית Flutter להשוואת מחירי בירה לפי עיר, על בסיס נתונים חיים מתוך API שקיפות מחירים רשמי של קמעונאים (ללא שימוש ב־chp).

## מה האפליקציה עושה

- בחירת עיר מתוך רשימה.
- בחירת סוג בירה מתוך רשימה.
- שליפת תוצאות בזמן אמת מתוך `prices.shufersal.co.il/FileObject/UpdateCategory` וקבצי `PriceFull` הרשמיים.
- הצגת רשימת מחירים ממוינת מהזול ליקר.

## הרצה

```bash
cd /Users/michael/Documents/New\ project/beer_price_compare
flutter pub get
flutter run
```

## בדיקות

```bash
flutter analyze
flutter test
```
