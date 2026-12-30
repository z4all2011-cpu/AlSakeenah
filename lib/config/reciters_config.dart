import '../models/reciter.dart';

/// ملف إعدادات القراء وروابط البث الصوتي المباشر (MP3).
/// يمكنك تعديل الروابط أو إضافة قراء جدد بسهولة من هذا الملف فقط.
///
/// جميع الروابط التالية تم التحقق من صلاحيتها (200 audio/mpeg) من خوادم mp3quran.net
/// بصيغة 001.mp3 .. 114.mp3 (المصحف الكامل 114 سورة)، مع ربط معرّفات التوقيت الدقيق
/// للآيات (api.quran.com) للقراء المدعومين، والتتبع التناسبي الذكي لبقية القراء.
class RecitersConfig {
  RecitersConfig._();

  static const List<Reciter> reciters = [
    Reciter(
      id: 'al_zain_mohammed_ahmed',
      name: 'الشيخ الزين محمد أحمد',
      shortName: 'الزين محمد أحمد',
      riwayah: 'حفص عن عاصم',
      style: 'مرتل',
      country: 'السودان',
      streamBaseUrl: 'https://cdn.mp3quran.net/audio/zain-ahmad/r1/',
    ),
    Reciter(
      id: 'noreen_mohammed_siddiq',
      name: 'الشيخ نورين محمد صديق',
      shortName: 'نورين محمد صديق',
      riwayah: 'الدوري عن أبي عمرو',
      style: 'مرتل',
      country: 'السودان',
      streamBaseUrl: 'https://cdn.mp3quran.net/audio/noreen-siddiq/r1/',
    ),
    Reciter(
      id: 'abdulrahman_al_sudais',
      name: 'الشيخ عبدالرحمن السديس',
      shortName: 'عبدالرحمن السديس',
      riwayah: 'حفص عن عاصم',
      style: 'مرتل',
      country: 'الحرم المكي',
      streamBaseUrl: 'https://cdn.mp3quran.net/audio/abdulrahman-sudais/r1/',
      quranComRecitationId: 3,
    ),
    Reciter(
      id: 'mishary_rashid_alafasy',
      name: 'الشيخ مشاري راشد العفاسي',
      shortName: 'مشاري العفاسي',
      riwayah: 'حفص عن عاصم',
      style: 'مرتل',
      country: 'الكويت',
      streamBaseUrl: 'https://cdn.mp3quran.net/audio/mishary-alafasy/r1/',
      quranComRecitationId: 7,
    ),
    Reciter(
      id: 'maher_al_muaiqly',
      name: 'الشيخ ماهر المعيقلي',
      shortName: 'ماهر المعيقلي',
      riwayah: 'حفص عن عاصم',
      style: 'مرتل',
      country: 'الحرم المكي',
      streamBaseUrl: 'https://cdn.mp3quran.net/audio/maher-muaiqly/r1/',
    ),
    Reciter(
      id: 'yasser_al_dosari',
      name: 'الشيخ ياسر الدوسري',
      shortName: 'ياسر الدوسري',
      riwayah: 'حفص عن عاصم',
      style: 'مرتل',
      country: 'الحرم المكي',
      streamBaseUrl: 'https://cdn.mp3quran.net/audio/yasser-dosari/r1/',
    ),
    Reciter(
      id: 'saad_al_ghamdi',
      name: 'الشيخ سعد الغامدي',
      shortName: 'سعد الغامدي',
      riwayah: 'حفص عن عاصم',
      style: 'مرتل',
      country: 'السعودية',
      streamBaseUrl: 'https://cdn.mp3quran.net/audio/saad-ghamdi/r1/',
    ),
    Reciter(
      id: 'abdulbasit_abdulsamad_mujawwad',
      name: 'الشيخ عبدالباسط عبدالصمد',
      shortName: 'عبدالباسط (مجود)',
      riwayah: 'حفص عن عاصم',
      style: 'مجود',
      country: 'مصر',
      streamBaseUrl: 'https://cdn.mp3quran.net/audio/abdulbasit-abdulsamad/r1/',
      quranComRecitationId: 1,
    ),
    Reciter(
      id: 'abdulbasit_abdulsamad_murattal',
      name: 'الشيخ عبدالباسط عبدالصمد',
      shortName: 'عبدالباسط (مرتل)',
      riwayah: 'حفص عن عاصم',
      style: 'مرتل',
      country: 'مصر',
      streamBaseUrl: 'https://cdn.mp3quran.net/audio/abdulbasit-abdulsamad/r3/',
      quranComRecitationId: 2,
    ),
    Reciter(
      id: 'mahmoud_khalil_al_hussary',
      name: 'الشيخ محمود خليل الحصري',
      shortName: 'محمود خليل الحصري',
      riwayah: 'حفص عن عاصم',
      style: 'مرتل',
      country: 'مصر',
      streamBaseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-husary/r1/',
      quranComRecitationId: 6,
    ),
  ];

  static Reciter get defaultReciter => reciters.first;

  static Reciter findById(String? id) {
    if (id == null) return defaultReciter;
    for (final reciter in reciters) {
      if (reciter.id == id) return reciter;
    }
    return defaultReciter;
  }
}
