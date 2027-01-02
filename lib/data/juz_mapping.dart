/// خريطة ثابتة 100% أوفلاين لبدايات الأجزاء الثلاثين (1–30) والأحزاب الستين (1–60)
/// وفق مصحف المدينة المنورة (رواية حفص عن عاصم — 604 صفحات).
class QuranPartStart {
  final int partNumber;
  final int surahNumber;
  final int ayahNumber;
  final int mushafPage;
  final String label;

  const QuranPartStart({
    required this.partNumber,
    required this.surahNumber,
    required this.ayahNumber,
    required this.mushafPage,
    required this.label,
  });
}

class JuzMapping {
  JuzMapping._();

  /// بدايات الأجزاء الـ 30 بالضبط (سورة، آية، صفحة).
  static const List<QuranPartStart> juzStarts = [
    QuranPartStart(partNumber: 1, surahNumber: 1, ayahNumber: 1, mushafPage: 1, label: 'الجزء الأول'),
    QuranPartStart(partNumber: 2, surahNumber: 2, ayahNumber: 142, mushafPage: 22, label: 'الجزء الثاني'),
    QuranPartStart(partNumber: 3, surahNumber: 2, ayahNumber: 253, mushafPage: 42, label: 'الجزء الثالث'),
    QuranPartStart(partNumber: 4, surahNumber: 3, ayahNumber: 93, mushafPage: 62, label: 'الجزء الرابع'),
    QuranPartStart(partNumber: 5, surahNumber: 4, ayahNumber: 24, mushafPage: 82, label: 'الجزء الخامس'),
    QuranPartStart(partNumber: 6, surahNumber: 4, ayahNumber: 148, mushafPage: 102, label: 'الجزء السادس'),
    QuranPartStart(partNumber: 7, surahNumber: 5, ayahNumber: 82, mushafPage: 121, label: 'الجزء السابع'),
    QuranPartStart(partNumber: 8, surahNumber: 6, ayahNumber: 111, mushafPage: 142, label: 'الجزء الثامن'),
    QuranPartStart(partNumber: 9, surahNumber: 7, ayahNumber: 88, mushafPage: 162, label: 'الجزء التاسع'),
    QuranPartStart(partNumber: 10, surahNumber: 8, ayahNumber: 41, mushafPage: 182, label: 'الجزء العاشر'),
    QuranPartStart(partNumber: 11, surahNumber: 9, ayahNumber: 93, mushafPage: 201, label: 'الجزء الحادي عشر'),
    QuranPartStart(partNumber: 12, surahNumber: 11, ayahNumber: 6, mushafPage: 222, label: 'الجزء الثاني عشر'),
    QuranPartStart(partNumber: 13, surahNumber: 12, ayahNumber: 53, mushafPage: 242, label: 'الجزء الثالث عشر'),
    QuranPartStart(partNumber: 14, surahNumber: 15, ayahNumber: 1, mushafPage: 262, label: 'الجزء الرابع عشر'),
    QuranPartStart(partNumber: 15, surahNumber: 17, ayahNumber: 1, mushafPage: 282, label: 'الجزء الخامس عشر'),
    QuranPartStart(partNumber: 16, surahNumber: 18, ayahNumber: 75, mushafPage: 302, label: 'الجزء السادس عشر'),
    QuranPartStart(partNumber: 17, surahNumber: 21, ayahNumber: 1, mushafPage: 322, label: 'الجزء السابع عشر'),
    QuranPartStart(partNumber: 18, surahNumber: 23, ayahNumber: 1, mushafPage: 342, label: 'الجزء الثامن عشر'),
    QuranPartStart(partNumber: 19, surahNumber: 25, ayahNumber: 21, mushafPage: 362, label: 'الجزء التاسع عشر'),
    QuranPartStart(partNumber: 20, surahNumber: 27, ayahNumber: 56, mushafPage: 382, label: 'الجزء العشرون'),
    QuranPartStart(partNumber: 21, surahNumber: 29, ayahNumber: 46, mushafPage: 402, label: 'الجزء الحادي والعشرون'),
    QuranPartStart(partNumber: 22, surahNumber: 33, ayahNumber: 31, mushafPage: 422, label: 'الجزء الثاني والعشرون'),
    QuranPartStart(partNumber: 23, surahNumber: 36, ayahNumber: 28, mushafPage: 442, label: 'الجزء الثالث والعشرون'),
    QuranPartStart(partNumber: 24, surahNumber: 39, ayahNumber: 32, mushafPage: 462, label: 'الجزء الرابع والعشرون'),
    QuranPartStart(partNumber: 25, surahNumber: 41, ayahNumber: 47, mushafPage: 482, label: 'الجزء الخامس والعشرون'),
    QuranPartStart(partNumber: 26, surahNumber: 46, ayahNumber: 1, mushafPage: 502, label: 'الجزء السادس والعشرون'),
    QuranPartStart(partNumber: 27, surahNumber: 51, ayahNumber: 31, mushafPage: 522, label: 'الجزء السابع والعشرون'),
    QuranPartStart(partNumber: 28, surahNumber: 58, ayahNumber: 1, mushafPage: 542, label: 'الجزء الثامن والعشرون'),
    QuranPartStart(partNumber: 29, surahNumber: 67, ayahNumber: 1, mushafPage: 562, label: 'الجزء التاسع والعشرون'),
    QuranPartStart(partNumber: 30, surahNumber: 78, ayahNumber: 1, mushafPage: 582, label: 'الجزء الثلاثون'),
  ];

  /// بدايات الأحزاب الزوجية (2, 4, 6, ... 60)؛ أما الأحزاب الفردية فتبدأ تماماً من بداية الجزء المقابل.
  static const Map<int, (int surah, int ayah, int page)> _evenHizbStarts = {
    2: (2, 75, 11),
    4: (2, 203, 32),
    6: (3, 15, 51),
    8: (3, 171, 72),
    10: (4, 88, 92),
    12: (5, 27, 112),
    14: (6, 36, 132),
    16: (7, 1, 151),
    18: (7, 171, 173),
    20: (9, 34, 192),
    22: (10, 26, 212),
    24: (11, 84, 231),
    26: (13, 19, 251),
    28: (16, 51, 272),
    30: (18, 1, 293),
    32: (20, 1, 312),
    34: (22, 1, 332),
    36: (24, 21, 352),
    38: (26, 111, 372),
    40: (28, 51, 392),
    42: (31, 22, 413),
    44: (34, 24, 431),
    46: (37, 145, 451),
    48: (40, 41, 471),
    50: (43, 24, 491),
    52: (48, 18, 513),
    54: (55, 1, 531),
    56: (62, 1, 553),
    58: (72, 1, 572),
    60: (87, 1, 591),
  };

  static QuranPartStart forJuz(int juzNumber) {
    final safe = juzNumber.clamp(1, 30);
    return juzStarts[safe - 1];
  }

  static QuranPartStart forHizb(int hizbNumber) {
    final safe = hizbNumber.clamp(1, 60);
    if (safe.isOdd) {
      final juz = juzStarts[(safe + 1) ~/ 2 - 1];
      return QuranPartStart(
        partNumber: safe,
        surahNumber: juz.surahNumber,
        ayahNumber: juz.ayahNumber,
        mushafPage: juz.mushafPage,
        label: 'الحزب $safe',
      );
    }
    final even = _evenHizbStarts[safe]!;
    return QuranPartStart(
      partNumber: safe,
      surahNumber: even.$1,
      ayahNumber: even.$2,
      mushafPage: even.$3,
      label: 'الحزب $safe',
    );
  }

  /// يُعيد نقطة بداية الجزء أو الحزب حسب تقسيم الختمة (30 أو 60).
  static QuranPartStart startForPart({
    required int partNumber,
    required int partsCount,
  }) {
    return partsCount == 60 ? forHizb(partNumber) : forJuz(partNumber);
  }

  static String shortUnitLabel({
    required int partNumber,
    required int partsCount,
  }) {
    return partsCount == 60 ? 'حزب $partNumber' : 'جزء $partNumber';
  }

  static String fullUnitLabel({
    required int partNumber,
    required int partsCount,
  }) {
    return partsCount == 60 ? 'الحزب $partNumber' : 'الجزء $partNumber';
  }
}
