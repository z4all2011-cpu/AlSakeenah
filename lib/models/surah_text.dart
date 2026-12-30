class AyahText {
  final int numberInSurah;
  final String text;
  final int page;
  final int juz;

  const AyahText({
    required this.numberInSurah,
    required this.text,
    this.page = 1,
    this.juz = 1,
  });

  Map<String, dynamic> toJson() => {
        'numberInSurah': numberInSurah,
        'text': text,
        'page': page,
        'juz': juz,
      };

  factory AyahText.fromJson(Map<String, dynamic> json) {
    return AyahText(
      numberInSurah: (json['numberInSurah'] as num).toInt(),
      text: (json['text'] as String).replaceAll('\uFEFF', '').trim(),
      page: (json['page'] as num?)?.toInt() ?? 1,
      juz: (json['juz'] as num?)?.toInt() ?? 1,
    );
  }
}

/// مجموعة آيات تنتمي إلى صفحة واحدة من صفحات المصحف القياسي (1..604).
class MushafPageGroup {
  final int pageNumber;
  final int juzNumber;
  final List<AyahText> ayahs;
  final bool isFirstPageOfSurah;

  const MushafPageGroup({
    required this.pageNumber,
    required this.juzNumber,
    required this.ayahs,
    required this.isFirstPageOfSurah,
  });

  bool containsAyah(int ayahNumber) =>
      ayahs.any((a) => a.numberInSurah == ayahNumber);
}

class SurahText {
  final int surahNumber;
  final String surahName;
  final List<AyahText> ayahs;
  final bool fromCache;

  const SurahText({
    required this.surahNumber,
    required this.surahName,
    required this.ayahs,
    this.fromCache = false,
  });

  /// Whether a dedicated Bismillah header should be displayed above Ayah 1.
  /// (Surah 1 includes Bismillah as Ayah 1; Surah 9 At-Tawbah has no Bismillah.)
  bool get showBismillahHeader => surahNumber != 1 && surahNumber != 9;

  /// Groups ayahs into authentic Madinah Mushaf pages preserving verse order.
  List<MushafPageGroup> get pages {
    if (ayahs.isEmpty) return const [];
    final groups = <MushafPageGroup>[];
    var currentPage = ayahs.first.page;
    var currentJuz = ayahs.first.juz;
    var buffer = <AyahText>[];

    for (final ayah in ayahs) {
      if (ayah.page != currentPage && buffer.isNotEmpty) {
        groups.add(
          MushafPageGroup(
            pageNumber: currentPage,
            juzNumber: currentJuz,
            ayahs: List.unmodifiable(buffer),
            isFirstPageOfSurah: groups.isEmpty,
          ),
        );
        currentPage = ayah.page;
        currentJuz = ayah.juz;
        buffer = [ayah];
      } else {
        buffer.add(ayah);
      }
    }

    if (buffer.isNotEmpty) {
      groups.add(
        MushafPageGroup(
          pageNumber: currentPage,
          juzNumber: currentJuz,
          ayahs: List.unmodifiable(buffer),
          isFirstPageOfSurah: groups.isEmpty,
        ),
      );
    }
    return groups;
  }

  /// Returns the zero-based page index inside [pages] containing [ayahNumber].
  int pageIndexForAyah(int ayahNumber) {
    final p = pages;
    for (var i = 0; i < p.length; i++) {
      if (p[i].containsAyah(ayahNumber)) return i;
    }
    return 0;
  }

  SurahText copyWith({bool? fromCache}) => SurahText(
        surahNumber: surahNumber,
        surahName: surahName,
        ayahs: ayahs,
        fromCache: fromCache ?? this.fromCache,
      );

  Map<String, dynamic> toJson() => {
        'surahNumber': surahNumber,
        'surahName': surahName,
        'ayahs': ayahs.map((a) => a.toJson()).toList(),
      };

  factory SurahText.fromJson(
    Map<String, dynamic> json, {
    bool fromCache = false,
  }) {
    final rawAyahs = (json['ayahs'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(AyahText.fromJson)
        .toList();

    return SurahText(
      surahNumber: (json['surahNumber'] as num).toInt(),
      surahName: json['surahName'] as String? ?? '',
      ayahs: rawAyahs,
      fromCache: fromCache,
    );
  }

  /// Parses the AlQuran Cloud API response (`quran-uthmani`) including Mushaf
  /// page and juz metadata, stripping any duplicated leading Bismillah on Ayah 1.
  factory SurahText.fromAlQuranApi(Map<String, dynamic> apiData) {
    final surahNumber = (apiData['number'] as num).toInt();
    final surahName = apiData['name'] as String? ?? '';
    final rawList = (apiData['ayahs'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>();

    final ayahs = <AyahText>[];
    for (final item in rawList) {
      final numInSurah = (item['numberInSurah'] as num).toInt();
      final page = (item['page'] as num?)?.toInt() ?? 1;
      final juz = (item['juz'] as num?)?.toInt() ?? 1;
      var text = (item['text'] as String? ?? '').replaceAll('\uFEFF', '').trim();
      if (numInSurah == 1 && surahNumber != 1 && surahNumber != 9) {
        text = stripLeadingBismillah(text);
      }
      ayahs.add(
        AyahText(
          numberInSurah: numInSurah,
          text: text,
          page: page,
          juz: juz,
        ),
      );
    }

    return SurahText(
      surahNumber: surahNumber,
      surahName: surahName,
      ayahs: ayahs,
      fromCache: false,
    );
  }

  /// Strips the Uthmani Bismillah prefix returned by AlQuran Cloud on Ayah 1
  /// of non-Fatihah surahs so it does not duplicate the Bismillah header.
  static String stripLeadingBismillah(String text) {
    const uthmaniBismillah = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';
    if (text.startsWith(uthmaniBismillah)) {
      return text.substring(uthmaniBismillah.length).trim();
    }
    final regex = RegExp(
      r'^ب[\u064B-\u065F\u0670]*س[\u064B-\u065F\u0670]*م[\u064B-\u065F\u0670]*\s+'
      r'[اٱ][\u064B-\u065F\u0670]*ل[\u064B-\u065F\u0670]*ل[\u064B-\u065F\u0670]*ه[\u064B-\u065F\u0670]*\s+'
      r'[اٱ][\u064B-\u065F\u0670]*ل[\u064B-\u065F\u0670]*ر[\u064B-\u065F\u0670]*ح[\u064B-\u065F\u0670]*م[\u064B-\u065F\u0670]*ن[\u064B-\u065F\u0670]*\s+'
      r'[اٱ][\u064B-\u065F\u0670]*ل[\u064B-\u065F\u0670]*ر[\u064B-\u065F\u0670]*ح[\u064B-\u065F\u0670]*ي[\u064B-\u065F\u0670]*م[\u064B-\u065F\u0670]*\s*',
    );
    return text.replaceFirst(regex, '').trim();
  }

  /// Converts an integer into Arabic-Indic digits for Mushaf markers, e.g. 293 -> "٢٩٣".
  static String toArabicDigits(int number) {
    const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return number
        .toString()
        .split('')
        .map((ch) {
          final idx = int.tryParse(ch);
          return idx != null ? digits[idx] : ch;
        })
        .join();
  }
}
