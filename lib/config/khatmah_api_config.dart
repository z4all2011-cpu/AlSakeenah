/// إعدادات نقطة الاتصال الخاصة بميزة «الختمة الجماعية» (Cloudflare Worker + D1).
class KhatmahApiConfig {
  KhatmahApiConfig._();

  /// الرابط الحي للـ Worker المنشور على Cloudflare.
  static const String baseUrl =
      'https://alsakeenah-khatmah.z4all2011.workers.dev';

  static String inviteWebUrl(String code) => '$baseUrl/k/${code.toUpperCase()}';

  static String deepLinkUrl(String code) =>
      'alsakeenah://khatmah/${code.toUpperCase()}';
}
