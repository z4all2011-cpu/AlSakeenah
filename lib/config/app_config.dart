/// ملف الإعدادات المركزية لتطبيق "السكينة - تلاوات قرآنية".
/// يمكنك تعديل اسم حساب GitHub أو اسم المستودع من هنا فقط لتغيير مصدر التحديثات.
class AppConfig {
  AppConfig._();

  static const String appName = 'السكينة';
  static const String appFullTitle = 'السكينة - تلاوات قرآنية';

  /// إعدادات مستودع GitHub Releases للتحديث المباشر داخل التطبيق.
  static const String githubOwner = 'z4all2011-cpu';
  static const String githubRepo = 'AlSakeenah';

  static String get latestReleaseApiUrl =>
      'https://api.github.com/repos/$githubOwner/$githubRepo/releases/latest';

  static String get releasesPageUrl =>
      'https://github.com/$githubOwner/$githubRepo/releases';

  static String get latestReleaseWebUrl =>
      'https://github.com/$githubOwner/$githubRepo/releases/latest';

  static String get shareAppMessage => '''تطبيق «$appFullTitle»
استمع إلى القرآن الكريم كاملاً بصوت نخبة من القرّاء، مع مصحف عثماني وتتبّع صوتي وإمكانية التحميل للعمل بدون إنترنت.

صدقة جارية عن روح المرحوم بإذن الله تعالى أمين محمد عمر الفرا — نسألكم الدعاء له بالرحمة والمغفرة.

رابط التحميل المباشر لآخر إصدار:
$latestReleaseWebUrl''';

  static const String userAgent = 'AlSakeenah-Android-App';

  /// كلمة البحث المفضلة لاختيار ملف الـ APK الأنسب عند وجود عدة ملفات split-per-abi.
  static const String preferredAbiKeyword = 'arm64';
}
