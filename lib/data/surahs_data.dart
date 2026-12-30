import '../models/surah.dart';

/// قاعدة بيانات سور القرآن الكريم الكاملة (114 سورة)
/// تتضمن رقم السورة، الاسم العربي والإنجليزي، نوعها (مكية/مدنية)، وعدد آياتها (6236 آية).
class SurahsData {
  SurahsData._();

  static const List<Surah> allSurahs = [
    Surah(number: 1, name: 'الفاتحة', englishName: 'Al-Fatihah', revelationType: RevelationType.makki, ayahCount: 7),
    Surah(number: 2, name: 'البقرة', englishName: 'Al-Baqarah', revelationType: RevelationType.madani, ayahCount: 286),
    Surah(number: 3, name: 'آل عمران', englishName: 'Aal-E-Imran', revelationType: RevelationType.madani, ayahCount: 200),
    Surah(number: 4, name: 'النساء', englishName: 'An-Nisa', revelationType: RevelationType.madani, ayahCount: 176),
    Surah(number: 5, name: 'المائدة', englishName: 'Al-Maidah', revelationType: RevelationType.madani, ayahCount: 120),
    Surah(number: 6, name: 'الأنعام', englishName: 'Al-Anam', revelationType: RevelationType.makki, ayahCount: 165),
    Surah(number: 7, name: 'الأعراف', englishName: 'Al-Araf', revelationType: RevelationType.makki, ayahCount: 206),
    Surah(number: 8, name: 'الأنفال', englishName: 'Al-Anfal', revelationType: RevelationType.madani, ayahCount: 75),
    Surah(number: 9, name: 'التوبة', englishName: 'At-Tawbah', revelationType: RevelationType.madani, ayahCount: 129),
    Surah(number: 10, name: 'يونس', englishName: 'Yunus', revelationType: RevelationType.makki, ayahCount: 109),
    Surah(number: 11, name: 'هود', englishName: 'Hud', revelationType: RevelationType.makki, ayahCount: 123),
    Surah(number: 12, name: 'يوسف', englishName: 'Yusuf', revelationType: RevelationType.makki, ayahCount: 111),
    Surah(number: 13, name: 'الرعد', englishName: 'Ar-Rad', revelationType: RevelationType.madani, ayahCount: 43),
    Surah(number: 14, name: 'إبراهيم', englishName: 'Ibrahim', revelationType: RevelationType.makki, ayahCount: 52),
    Surah(number: 15, name: 'الحجر', englishName: 'Al-Hijr', revelationType: RevelationType.makki, ayahCount: 99),
    Surah(number: 16, name: 'النحل', englishName: 'An-Nahl', revelationType: RevelationType.makki, ayahCount: 128),
    Surah(number: 17, name: 'الإسراء', englishName: 'Al-Isra', revelationType: RevelationType.makki, ayahCount: 111),
    Surah(number: 18, name: 'الكهف', englishName: 'Al-Kahf', revelationType: RevelationType.makki, ayahCount: 110),
    Surah(number: 19, name: 'مريم', englishName: 'Maryam', revelationType: RevelationType.makki, ayahCount: 98),
    Surah(number: 20, name: 'طه', englishName: 'Taha', revelationType: RevelationType.makki, ayahCount: 135),
    Surah(number: 21, name: 'الأنبياء', englishName: 'Al-Anbiya', revelationType: RevelationType.makki, ayahCount: 112),
    Surah(number: 22, name: 'الحج', englishName: 'Al-Hajj', revelationType: RevelationType.madani, ayahCount: 78),
    Surah(number: 23, name: 'المؤمنون', englishName: 'Al-Muminun', revelationType: RevelationType.makki, ayahCount: 118),
    Surah(number: 24, name: 'النور', englishName: 'An-Nur', revelationType: RevelationType.madani, ayahCount: 64),
    Surah(number: 25, name: 'الفرقان', englishName: 'Al-Furqan', revelationType: RevelationType.makki, ayahCount: 77),
    Surah(number: 26, name: 'الشعراء', englishName: 'Ash-Shuara', revelationType: RevelationType.makki, ayahCount: 227),
    Surah(number: 27, name: 'النمل', englishName: 'An-Naml', revelationType: RevelationType.makki, ayahCount: 93),
    Surah(number: 28, name: 'القصص', englishName: 'Al-Qasas', revelationType: RevelationType.makki, ayahCount: 88),
    Surah(number: 29, name: 'العنكبوت', englishName: 'Al-Ankabut', revelationType: RevelationType.makki, ayahCount: 69),
    Surah(number: 30, name: 'الروم', englishName: 'Ar-Rum', revelationType: RevelationType.makki, ayahCount: 60),
    Surah(number: 31, name: 'لقمان', englishName: 'Luqman', revelationType: RevelationType.makki, ayahCount: 34),
    Surah(number: 32, name: 'السجدة', englishName: 'As-Sajdah', revelationType: RevelationType.makki, ayahCount: 30),
    Surah(number: 33, name: 'الأحزاب', englishName: 'Al-Ahzab', revelationType: RevelationType.madani, ayahCount: 73),
    Surah(number: 34, name: 'سبأ', englishName: 'Saba', revelationType: RevelationType.makki, ayahCount: 54),
    Surah(number: 35, name: 'فاطر', englishName: 'Fatir', revelationType: RevelationType.makki, ayahCount: 45),
    Surah(number: 36, name: 'يس', englishName: 'Yasin', revelationType: RevelationType.makki, ayahCount: 83),
    Surah(number: 37, name: 'الصافات', englishName: 'As-Saffat', revelationType: RevelationType.makki, ayahCount: 182),
    Surah(number: 38, name: 'ص', englishName: 'Sad', revelationType: RevelationType.makki, ayahCount: 88),
    Surah(number: 39, name: 'الزمر', englishName: 'Az-Zumar', revelationType: RevelationType.makki, ayahCount: 75),
    Surah(number: 40, name: 'غافر', englishName: 'Ghafir', revelationType: RevelationType.makki, ayahCount: 85),
    Surah(number: 41, name: 'فصلت', englishName: 'Fussilat', revelationType: RevelationType.makki, ayahCount: 54),
    Surah(number: 42, name: 'الشورى', englishName: 'Ash-Shura', revelationType: RevelationType.makki, ayahCount: 53),
    Surah(number: 43, name: 'الزخرف', englishName: 'Az-Zukhruf', revelationType: RevelationType.makki, ayahCount: 89),
    Surah(number: 44, name: 'الدخان', englishName: 'Ad-Dukhan', revelationType: RevelationType.makki, ayahCount: 59),
    Surah(number: 45, name: 'الجاثية', englishName: 'Al-Jathiyah', revelationType: RevelationType.makki, ayahCount: 37),
    Surah(number: 46, name: 'الأحقاف', englishName: 'Al-Ahqaf', revelationType: RevelationType.makki, ayahCount: 35),
    Surah(number: 47, name: 'محمد', englishName: 'Muhammad', revelationType: RevelationType.madani, ayahCount: 38),
    Surah(number: 48, name: 'الفتح', englishName: 'Al-Fath', revelationType: RevelationType.madani, ayahCount: 29),
    Surah(number: 49, name: 'الحجرات', englishName: 'Al-Hujurat', revelationType: RevelationType.madani, ayahCount: 18),
    Surah(number: 50, name: 'ق', englishName: 'Qaf', revelationType: RevelationType.makki, ayahCount: 45),
    Surah(number: 51, name: 'الذاريات', englishName: 'Adh-Dhariyat', revelationType: RevelationType.makki, ayahCount: 60),
    Surah(number: 52, name: 'الطور', englishName: 'At-Tur', revelationType: RevelationType.makki, ayahCount: 49),
    Surah(number: 53, name: 'النجم', englishName: 'An-Najm', revelationType: RevelationType.makki, ayahCount: 62),
    Surah(number: 54, name: 'القمر', englishName: 'Al-Qamar', revelationType: RevelationType.makki, ayahCount: 55),
    Surah(number: 55, name: 'الرحمن', englishName: 'Ar-Rahman', revelationType: RevelationType.madani, ayahCount: 78),
    Surah(number: 56, name: 'الواقعة', englishName: 'Al-Waqiah', revelationType: RevelationType.makki, ayahCount: 96),
    Surah(number: 57, name: 'الحديد', englishName: 'Al-Hadid', revelationType: RevelationType.madani, ayahCount: 29),
    Surah(number: 58, name: 'المجادلة', englishName: 'Al-Mujadila', revelationType: RevelationType.madani, ayahCount: 22),
    Surah(number: 59, name: 'الحشر', englishName: 'Al-Hashr', revelationType: RevelationType.madani, ayahCount: 24),
    Surah(number: 60, name: 'الممتحنة', englishName: 'Al-Mumtahanah', revelationType: RevelationType.madani, ayahCount: 13),
    Surah(number: 61, name: 'الصف', englishName: 'As-Saf', revelationType: RevelationType.madani, ayahCount: 14),
    Surah(number: 62, name: 'الجمعة', englishName: 'Al-Jumuah', revelationType: RevelationType.madani, ayahCount: 11),
    Surah(number: 63, name: 'المنافقون', englishName: 'Al-Munafiqun', revelationType: RevelationType.madani, ayahCount: 11),
    Surah(number: 64, name: 'التغابن', englishName: 'At-Taghabun', revelationType: RevelationType.madani, ayahCount: 18),
    Surah(number: 65, name: 'الطلاق', englishName: 'At-Talaq', revelationType: RevelationType.madani, ayahCount: 12),
    Surah(number: 66, name: 'التحريم', englishName: 'At-Tahrim', revelationType: RevelationType.madani, ayahCount: 12),
    Surah(number: 67, name: 'الملك', englishName: 'Al-Mulk', revelationType: RevelationType.makki, ayahCount: 30),
    Surah(number: 68, name: 'القلم', englishName: 'Al-Qalam', revelationType: RevelationType.makki, ayahCount: 52),
    Surah(number: 69, name: 'الحاقة', englishName: 'Al-Haqqah', revelationType: RevelationType.makki, ayahCount: 52),
    Surah(number: 70, name: 'المعارج', englishName: 'Al-Maarij', revelationType: RevelationType.makki, ayahCount: 44),
    Surah(number: 71, name: 'نوح', englishName: 'Nuh', revelationType: RevelationType.makki, ayahCount: 28),
    Surah(number: 72, name: 'الجن', englishName: 'Al-Jinn', revelationType: RevelationType.makki, ayahCount: 28),
    Surah(number: 73, name: 'المزمل', englishName: 'Al-Muzzammil', revelationType: RevelationType.makki, ayahCount: 20),
    Surah(number: 74, name: 'المدثر', englishName: 'Al-Muddaththir', revelationType: RevelationType.makki, ayahCount: 56),
    Surah(number: 75, name: 'القيامة', englishName: 'Al-Qiyamah', revelationType: RevelationType.makki, ayahCount: 40),
    Surah(number: 76, name: 'الإنسان', englishName: 'Al-Insan', revelationType: RevelationType.madani, ayahCount: 31),
    Surah(number: 77, name: 'المرسلات', englishName: 'Al-Mursalat', revelationType: RevelationType.makki, ayahCount: 50),
    Surah(number: 78, name: 'النبأ', englishName: 'An-Naba', revelationType: RevelationType.makki, ayahCount: 40),
    Surah(number: 79, name: 'النازعات', englishName: 'An-Naziat', revelationType: RevelationType.makki, ayahCount: 46),
    Surah(number: 80, name: 'عبس', englishName: 'Abasa', revelationType: RevelationType.makki, ayahCount: 42),
    Surah(number: 81, name: 'التكوير', englishName: 'At-Takwir', revelationType: RevelationType.makki, ayahCount: 29),
    Surah(number: 82, name: 'الانفطار', englishName: 'Al-Infitar', revelationType: RevelationType.makki, ayahCount: 19),
    Surah(number: 83, name: 'المطففين', englishName: 'Al-Mutaffifin', revelationType: RevelationType.makki, ayahCount: 36),
    Surah(number: 84, name: 'الانشقاق', englishName: 'Al-Inshiqaq', revelationType: RevelationType.makki, ayahCount: 25),
    Surah(number: 85, name: 'البروج', englishName: 'Al-Buruj', revelationType: RevelationType.makki, ayahCount: 22),
    Surah(number: 86, name: 'الطارق', englishName: 'At-Tariq', revelationType: RevelationType.makki, ayahCount: 17),
    Surah(number: 87, name: 'الأعلى', englishName: 'Al-Ala', revelationType: RevelationType.makki, ayahCount: 19),
    Surah(number: 88, name: 'الغاشية', englishName: 'Al-Ghashiyah', revelationType: RevelationType.makki, ayahCount: 26),
    Surah(number: 89, name: 'الفجر', englishName: 'Al-Fajr', revelationType: RevelationType.makki, ayahCount: 30),
    Surah(number: 90, name: 'البلد', englishName: 'Al-Balad', revelationType: RevelationType.makki, ayahCount: 20),
    Surah(number: 91, name: 'الشمس', englishName: 'Ash-Shams', revelationType: RevelationType.makki, ayahCount: 15),
    Surah(number: 92, name: 'الليل', englishName: 'Al-Layl', revelationType: RevelationType.makki, ayahCount: 21),
    Surah(number: 93, name: 'الضحى', englishName: 'Ad-Duha', revelationType: RevelationType.makki, ayahCount: 11),
    Surah(number: 94, name: 'الشرح', englishName: 'Ash-Sharh', revelationType: RevelationType.makki, ayahCount: 8),
    Surah(number: 95, name: 'التين', englishName: 'At-Tin', revelationType: RevelationType.makki, ayahCount: 8),
    Surah(number: 96, name: 'العلق', englishName: 'Al-Alaq', revelationType: RevelationType.makki, ayahCount: 19),
    Surah(number: 97, name: 'القدر', englishName: 'Al-Qadr', revelationType: RevelationType.makki, ayahCount: 5),
    Surah(number: 98, name: 'البينة', englishName: 'Al-Bayyinah', revelationType: RevelationType.madani, ayahCount: 8),
    Surah(number: 99, name: 'الزلزلة', englishName: 'Az-Zalzalah', revelationType: RevelationType.madani, ayahCount: 8),
    Surah(number: 100, name: 'العاديات', englishName: 'Al-Adiyat', revelationType: RevelationType.makki, ayahCount: 11),
    Surah(number: 101, name: 'القارعة', englishName: 'Al-Qariah', revelationType: RevelationType.makki, ayahCount: 11),
    Surah(number: 102, name: 'التكاثر', englishName: 'At-Takathur', revelationType: RevelationType.makki, ayahCount: 8),
    Surah(number: 103, name: 'العصر', englishName: 'Al-Asr', revelationType: RevelationType.makki, ayahCount: 3),
    Surah(number: 104, name: 'الهمزة', englishName: 'Al-Humazah', revelationType: RevelationType.makki, ayahCount: 9),
    Surah(number: 105, name: 'الفيل', englishName: 'Al-Fil', revelationType: RevelationType.makki, ayahCount: 5),
    Surah(number: 106, name: 'قريش', englishName: 'Quraysh', revelationType: RevelationType.makki, ayahCount: 4),
    Surah(number: 107, name: 'الماعون', englishName: 'Al-Maun', revelationType: RevelationType.makki, ayahCount: 7),
    Surah(number: 108, name: 'الكوثر', englishName: 'Al-Kawthar', revelationType: RevelationType.makki, ayahCount: 3),
    Surah(number: 109, name: 'الكافرون', englishName: 'Al-Kafirun', revelationType: RevelationType.makki, ayahCount: 6),
    Surah(number: 110, name: 'النصر', englishName: 'An-Nasr', revelationType: RevelationType.madani, ayahCount: 3),
    Surah(number: 111, name: 'المسد', englishName: 'Al-Masad', revelationType: RevelationType.makki, ayahCount: 5),
    Surah(number: 112, name: 'الإخلاص', englishName: 'Al-Ikhlas', revelationType: RevelationType.makki, ayahCount: 4),
    Surah(number: 113, name: 'الفلق', englishName: 'Al-Falaq', revelationType: RevelationType.makki, ayahCount: 5),
    Surah(number: 114, name: 'الناس', englishName: 'An-Nas', revelationType: RevelationType.makki, ayahCount: 6),
  ];

  static Surah findByNumber(int number) {
    final safeIndex = (number - 1).clamp(0, allSurahs.length - 1);
    return allSurahs[safeIndex];
  }

  /// Normalizes Arabic text for forgiving search (removes diacritics, unifies Alef/Taa Marbuta/Ya).
  static String normalizeArabic(String input) {
    var text = input.trim();
    const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
    const persianDigits = '۰۱۲۳۴۵۶۷۸۹';
    for (var i = 0; i < 10; i++) {
      text = text.replaceAll(arabicDigits[i], '$i');
      text = text.replaceAll(persianDigits[i], '$i');
    }
    text = text.replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '');
    text = text.replaceAll(RegExp(r'[أإآٱ]'), 'ا');
    text = text.replaceAll('ة', 'ه').replaceAll('ى', 'ي');
    text = text.replaceFirst(RegExp(r'^سوره\s+'), '');
    return text.trim().toLowerCase();
  }

  /// Normalizes English/transliterated Surah queries (e.g. "kahf", "yaseen", "al-baqara").
  static String normalizeEnglish(String input) {
    var text = input.trim().toLowerCase();
    text = text.replaceFirst(RegExp(r'^(surah|surat|sura)\s+'), '');
    text = text.replaceAll(RegExp(r"[\s\-_'`]"), '');
    text = text
        .replaceAll('ee', 'i')
        .replaceAll('oo', 'u')
        .replaceAll('aa', 'a');
    return text;
  }

  static List<Surah> search(String query) {
    final normalizedAr = normalizeArabic(query);
    if (normalizedAr.isEmpty) return allSurahs;

    final parsedNumber = int.tryParse(normalizedAr);
    final normalizedEn = normalizeEnglish(query);

    return allSurahs.where((surah) {
      if (parsedNumber != null) {
        return surah.number == parsedNumber ||
            surah.number.toString().contains(normalizedAr) ||
            surah.paddedNumber.contains(normalizedAr);
      }

      if (normalizeArabic(surah.name).contains(normalizedAr)) {
        return true;
      }

      if (normalizedEn.isNotEmpty) {
        final targetEn = normalizeEnglish(surah.englishName);
        if (targetEn.contains(normalizedEn)) return true;
        // Also support matching without trailing 'h' (e.g. "fatiha" -> "fatihah", "baqara" -> "baqarah")
        final trimmedTarget = targetEn.endsWith('h')
            ? targetEn.substring(0, targetEn.length - 1)
            : targetEn;
        final trimmedQuery = normalizedEn.endsWith('h') && normalizedEn.length > 2
            ? normalizedEn.substring(0, normalizedEn.length - 1)
            : normalizedEn;
        if (trimmedTarget.contains(trimmedQuery)) return true;
      }

      return false;
    }).toList();
  }
}
