// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_l10n.dart';

// ignore_for_file: type=lint

/// The translations for Hebrew (`he`).
class AppL10nHe extends AppL10n {
  AppL10nHe([String locale = 'he']) : super(locale);

  @override
  String get vault => 'כספת';

  @override
  String get phone => 'טלפון';

  @override
  String get settings => 'הגדרות';

  @override
  String get search => 'חיפוש';

  @override
  String get more => 'עוד';

  @override
  String get cancel => 'ביטול';

  @override
  String get create => 'יצירה';

  @override
  String get delete => 'מחיקה';

  @override
  String get rename => 'שינוי שם';

  @override
  String get open => 'פתיחה';

  @override
  String get share => 'שיתוף';

  @override
  String get add => 'הוספה';

  @override
  String get loading => 'טוען…';

  @override
  String get name => 'שם';

  @override
  String get nameEmpty => 'יש להקליד שם.';

  @override
  String get nameSlash => 'שם לא יכול לכלול / או \\.';

  @override
  String get nameDots => 'אי אפשר להשתמש בשם הזה.';

  @override
  String get nameTooLong => 'השם ארוך מדי.';

  @override
  String nameTaken(String name) {
    return '\"$name\" כבר קיים כאן.';
  }

  @override
  String get newFolder => 'תיקייה חדשה';

  @override
  String get sortBy => 'מיון לפי';

  @override
  String get sortName => 'שם';

  @override
  String get sortNewest => 'החדש ביותר';

  @override
  String get sortLargest => 'הגדול ביותר';

  @override
  String itemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count פריטים',
      two: '2 פריטים',
      one: 'פריט אחד',
      zero: 'ריקה',
    );
    return '$_temp0';
  }

  @override
  String get folderEmpty => 'התיקייה ריקה';

  @override
  String get nothingFound => 'לא נמצא דבר';

  @override
  String get noFoldersHere => 'אין כאן תיקיות';

  @override
  String get somethingWentWrong => 'משהו השתבש. דבר לא השתנה.';

  @override
  String get cantMoveIntoItself => 'אי אפשר להעביר תיקייה לתוך עצמה.';

  @override
  String get moveTo => 'העברה אל…';

  @override
  String get copyTo => 'העתקה אל…';

  @override
  String get moveHere => 'העברה לכאן';

  @override
  String get copyHere => 'העתקה לכאן';

  @override
  String get saveHere => 'שמירה כאן';

  @override
  String get moving => 'מעביר…';

  @override
  String get copying => 'מעתיק…';

  @override
  String get deleting => 'מוחק…';

  @override
  String get encrypting => 'מצפין…';

  @override
  String get decrypting => 'מפענח…';

  @override
  String progressBytes(String done, String total) {
    return '$done מתוך $total';
  }

  @override
  String progressOf(int index, int count) {
    return '$index מתוך $count';
  }

  @override
  String deleteTitle(String name) {
    return 'למחוק את \"$name\"?';
  }

  @override
  String get openInAnotherApp => 'פתיחה באפליקציה אחרת';

  @override
  String get noAppToOpen => 'אין בטלפון אפליקציה שפותחת קובץ מהסוג הזה.';

  @override
  String get cantShowFile => 'אי אפשר להציג את הקובץ הזה כאן.';

  @override
  String get searchVault => 'חיפוש בכספת';

  @override
  String get searchVaultHint => 'חיפוש בכספת';

  @override
  String get vaultEmptyTitle => 'הכספת ריקה';

  @override
  String get vaultEmptyBody =>
      'קבצים שמוסיפים מוצפנים בטלפון הזה לפני שהם נשמרים. רק לך יש גישה אליהם.';

  @override
  String get cantOpenVault => 'לא ניתן לפתוח את הכספת.';

  @override
  String get addToVault => 'הוספה לכספת';

  @override
  String get addFiles => 'הוספת קבצים';

  @override
  String addedToVault(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count קבצים נוספו לכספת. המקור עדיין בטלפון.',
      one: 'קובץ אחד נוסף לכספת. המקור עדיין בטלפון.',
    );
    return '$_temp0';
  }

  @override
  String get moveToVault => 'העברה לכספת';

  @override
  String get copyToVault => 'העתקה לכספת';

  @override
  String get movedToVault => 'הועבר לכספת';

  @override
  String get copiedToVault => 'הועתק לכספת';

  @override
  String get deleteVaultFileBody =>
      'הקובץ יימחק מהכספת בכל המכשירים שלך. אי אפשר לבטל את הפעולה.';

  @override
  String deleteVaultFolderBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'התיקייה ו-$count הקבצים שבה יימחקו בכל המכשירים שלך. אי אפשר לבטל את הפעולה.',
      one:
          'התיקייה והקובץ שבה יימחקו בכל המכשירים שלך. אי אפשר לבטל את הפעולה.',
      zero: 'התיקייה תימחק בכל המכשירים שלך.',
    );
    return '$_temp0';
  }

  @override
  String get openElsewhereBody =>
      'עותק מפוענח נמסר לאפליקציה האחרת. האפליקציה הזו מוחקת את העותק שלה כשהכספת ננעלת, אבל האפליקציה האחרת עשויה לשמור עותק משלה.';

  @override
  String get saveToPhone => 'שמירה בטלפון';

  @override
  String savedAs(String name) {
    return 'נשמר בשם \"$name\"';
  }

  @override
  String vaultHolds(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count קבצים, $size',
      one: 'קובץ אחד, $size',
      zero: 'ריקה',
    );
    return '$_temp0';
  }

  @override
  String get vaultLocked => 'הכספת נעולה. יש לפתוח אותה ולנסות שוב.';

  @override
  String get fileNotOnDevice =>
      'הקובץ עדיין לא סיים לעלות מהמכשיר שהוסיף אותו.';

  @override
  String get accountStorageFull => 'האחסון בחשבון מלא, ולכן הקובץ לא נוסף.';

  @override
  String get phoneAccessTitle => 'עיון בקבצים שבטלפון';

  @override
  String get phoneAccessBody =>
      'כדי להציג את Download, Documents ושאר התיקיות, אנדרואיד מבקש להפעיל \"גישה לכל הקבצים\" עבור ZT Files. הקבצים נשארים בטלפון: שום דבר מכאן לא מועלה.';

  @override
  String get allowAccess => 'מתן גישה';

  @override
  String get phoneAccessSetting => 'גישה לקבצים בטלפון';

  @override
  String get phoneAccessOn => 'מותרת';

  @override
  String get phoneAccessOff => 'לא מותרת';

  @override
  String get phoneUnavailable => 'אחסון הטלפון אינו זמין במכשיר הזה.';

  @override
  String get phoneStorageError => 'אחסון הטלפון סירב לפעולה. דבר לא השתנה.';

  @override
  String get cantOpenFolder => 'אי אפשר לפתוח את התיקייה הזו.';

  @override
  String get searchThisFolder => 'חיפוש בתיקייה הזו';

  @override
  String get showHidden => 'הצגת קבצים מוסתרים';

  @override
  String get deletePhoneFileBody =>
      'הקובץ יימחק מהטלפון. אי אפשר לבטל את הפעולה.';

  @override
  String get deletePhoneFolderBody =>
      'התיקייה וכל מה שבה יימחקו מהטלפון. אי אפשר לבטל את הפעולה.';

  @override
  String get extractAll => 'חילוץ הכול';

  @override
  String get extractToPhone => 'חילוץ לטלפון…';

  @override
  String get extractToVault => 'חילוץ לכספת…';

  @override
  String get extractHere => 'חילוץ לכאן';

  @override
  String get extracting => 'מחלץ…';

  @override
  String extractedTo(String name) {
    return 'חולץ אל \"$name\"';
  }

  @override
  String get extractedToVault => 'חולץ לכספת, מוצפן';

  @override
  String lockedLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count קבצים שמוגנים בסיסמה לא חולצו.',
      one: 'קובץ אחד שמוגן בסיסמה לא חולץ.',
    );
    return '$_temp0';
  }

  @override
  String zipLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count פריטים לא מוצגים: השמות שלהם מובילים אל מחוץ לקובץ ה-zip, או שהם קישורים.',
      one:
          'פריט אחד לא מוצג: השם שלו מוביל אל מחוץ לקובץ ה-zip, או שהוא קישור.',
    );
    return '$_temp0';
  }

  @override
  String get zipEmpty => 'קובץ ה-zip ריק';

  @override
  String get zipUnreadable =>
      'אי אפשר לקרוא את קובץ ה-zip הזה. ייתכן שהוא פגום, או שהוא לא קובץ zip.';

  @override
  String get zipTooLarge =>
      'קובץ ה-zip הזה גדול מדי לחילוץ כאן, או שהוא ארוז בצורה שעלולה למלא את הטלפון.';

  @override
  String get zipItemLocked =>
      'הקובץ הזה מוגן בסיסמה בתוך ה-zip. ‏ZT Files עדיין לא פותחת קבצים כאלה.';

  @override
  String get compressToZip => 'דחיסה ל-zip';

  @override
  String get compressing => 'דוחס…';
}
