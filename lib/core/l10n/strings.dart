/// Minimal English + Arabic (RTL) localization dictionary for Waynote v0.3.
class WaynoteStrings {
  WaynoteStrings(this.isArabic);
  final bool isArabic;

  String get appName => isArabic ? 'وينوت' : 'Waynote';
  String get nowTab => isArabic ? 'الآن' : 'Now';
  String get exploreTab => isArabic ? 'استكشف' : 'Explore';
  String get mapTab => isArabic ? 'الخريطة' : 'Map';
  String get journalTab => isArabic ? 'مذكراتي' : 'Journal';
  String get youTab => isArabic ? 'أنت' : 'You';

  // Legacy aliases used in sheets/tests
  String get areaTab => nowTab;
  String get browseTab => exploreTab;
  String get savedTab => isArabic ? 'المحفوظات' : 'Saved';
  String get tripsTab => isArabic ? 'الرحلات' : 'Trips';
  String get healthTab => isArabic ? 'الموقع' : 'Location';

  String get pause => isArabic ? 'إيقاف مؤقت' : 'Pause';
  String get paused => isArabic ? 'متوقف' : 'Paused';
  String get mustSee => isArabic ? 'لا تفوت' : 'Worth seeing';
  String get mustTry => isArabic ? 'تجارب محلية' : 'Worth trying';
  String get reportMistake => isArabic ? 'أبلغ عن خطأ' : 'Report a mistake';
  String get openInMaps => isArabic ? 'افتح في الخرائط' : 'Open in Maps';
  String get checkBeforeYouGo => isArabic ? 'تحقق قبل الذهاب' : 'Check before you go';
  String get sponsored => isArabic ? 'ممول' : 'Sponsored';
  String get locationHealth => isArabic ? 'الموقع والخصوصية' : 'Arrival Sensing';
  String get deleteLocalData => isArabic ? 'حذف جميع البيانات المحلية' : 'Delete all local data';
  String get manualArea => isArabic ? 'اختيار المنطقة يدوياً' : 'Switch area';
  String get verifiedTwoSources => isArabic ? 'مصدران موثقان ✓' : '2 sources ✓';
  String get writeMoment => isArabic ? 'اكتب لحظة هادئة' : 'Save a quiet note';
  String get goDeeper => isArabic ? 'تفاصيل ومصادر' : 'Go deeper · Sources & customs';
  String get osmCredit => '© OpenStreetMap · © CARTO · ODbL';
}
