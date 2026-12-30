import '../models/reciter.dart';

/// ملف إعدادات القراء وروابط البث الصوتي المباشر (MP3).
///
/// - القراء أصحاب التوقيت الدقيق (`quranComRecitationId`) مربوطون مباشرة بملفاتهم المتطابقة
///   مع توقيتات `api.quran.com` على `download.quranicaudio.com` لضمان تتبع دقيق بالملي ثانية بدون أي إزاحة.
/// - القراء الآخرون مربوطون بـ `cdn.mp3quran.net` مع دعم الصوت المنفصل لكل آية عبر `everyayah.com`.
/// - جميع الروابط (السور الكاملة ومجلدات EveryAyah) تم التحقق من صلاحيتها عملياً (`200 audio/mpeg`).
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
      streamBaseUrl:
          'https://download.quranicaudio.com/qdc/abdurrahmaan_as_sudais/murattal/',
      useUnpaddedSurahNumber: true,
      quranComRecitationId: 3,
      everyAyahFolder: 'Abdurrahmaan_As-Sudais_192kbps',
    ),
    Reciter(
      id: 'mishary_rashid_alafasy',
      name: 'الشيخ مشاري راشد العفاسي',
      shortName: 'مشاري العفاسي',
      riwayah: 'حفص عن عاصم',
      style: 'مرتل',
      country: 'الكويت',
      streamBaseUrl:
          'https://download.quranicaudio.com/qdc/mishari_al_afasy/murattal/',
      useUnpaddedSurahNumber: true,
      quranComRecitationId: 7,
      everyAyahFolder: 'Alafasy_128kbps',
    ),
    Reciter(
      id: 'maher_al_muaiqly',
      name: 'الشيخ ماهر المعيقلي',
      shortName: 'ماهر المعيقلي',
      riwayah: 'حفص عن عاصم',
      style: 'مرتل',
      country: 'الحرم المكي',
      streamBaseUrl: 'https://cdn.mp3quran.net/audio/maher-muaiqly/r1/',
      everyAyahFolder: 'MaherAlMuaiqly128kbps',
    ),
    Reciter(
      id: 'yasser_al_dosari',
      name: 'الشيخ ياسر الدوسري',
      shortName: 'ياسر الدوسري',
      riwayah: 'حفص عن عاصم',
      style: 'مرتل',
      country: 'الحرم المكي',
      streamBaseUrl: 'https://cdn.mp3quran.net/audio/yasser-dosari/r1/',
      everyAyahFolder: 'Yasser_Ad-Dussary_128kbps',
    ),
    Reciter(
      id: 'saad_al_ghamdi',
      name: 'الشيخ سعد الغامدي',
      shortName: 'سعد الغامدي',
      riwayah: 'حفص عن عاصم',
      style: 'مرتل',
      country: 'السعودية',
      streamBaseUrl: 'https://cdn.mp3quran.net/audio/saad-ghamdi/r1/',
      everyAyahFolder: 'Ghamadi_40kbps',
    ),
    Reciter(
      id: 'abdulbasit_abdulsamad_mujawwad',
      name: 'الشيخ عبدالباسط عبدالصمد',
      shortName: 'عبدالباسط (مجود)',
      riwayah: 'حفص عن عاصم',
      style: 'مجود',
      country: 'مصر',
      streamBaseUrl:
          'https://download.quranicaudio.com/qdc/abdul_baset/mujawwad/',
      useUnpaddedSurahNumber: true,
      quranComRecitationId: 1,
      everyAyahFolder: 'Abdul_Basit_Mujawwad_128kbps',
    ),
    Reciter(
      id: 'abdulbasit_abdulsamad_murattal',
      name: 'الشيخ عبدالباسط عبدالصمد',
      shortName: 'عبدالباسط (مرتل)',
      riwayah: 'حفص عن عاصم',
      style: 'مرتل',
      country: 'مصر',
      streamBaseUrl:
          'https://download.quranicaudio.com/qdc/abdul_baset/murattal/',
      useUnpaddedSurahNumber: true,
      quranComRecitationId: 2,
      everyAyahFolder: 'Abdul_Basit_Murattal_192kbps',
    ),
    Reciter(
      id: 'mahmoud_khalil_al_hussary',
      name: 'الشيخ محمود خليل الحصري',
      shortName: 'محمود خليل الحصري',
      riwayah: 'حفص عن عاصم',
      style: 'مرتل',
      country: 'مصر',
      streamBaseUrl:
          'https://download.quranicaudio.com/qdc/khalil_al_husary/murattal/',
      useUnpaddedSurahNumber: true,
      quranComRecitationId: 6,
      everyAyahFolder: 'Husary_128kbps',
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
