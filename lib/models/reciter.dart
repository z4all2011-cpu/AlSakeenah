class Reciter {
  static const String defaultEveryAyahFolder = 'Husary_128kbps';

  final String id;
  final String name;
  final String shortName;
  final String riwayah;
  final String style;
  final String country;
  final String streamBaseUrl;

  /// If true, builds `{baseUrl}/1.mp3` (quranicaudio.com format matching api.quran.com timestamps);
  /// if false, builds `{baseUrl}/001.mp3` (mp3quran.net format).
  final bool useUnpaddedSurahNumber;

  /// Optional recitation ID on api.quran.com for exact ayah-level audio timestamps.
  final int? quranComRecitationId;

  /// Verified folder name on everyayah.com for pinpoint single-ayah MP3 playback (`SSSAAA.mp3`).
  final String? everyAyahFolder;

  const Reciter({
    required this.id,
    required this.name,
    required this.shortName,
    required this.riwayah,
    this.style = 'مرتل',
    required this.country,
    required this.streamBaseUrl,
    this.useUnpaddedSurahNumber = false,
    this.quranComRecitationId,
    this.everyAyahFolder,
  });

  bool get isMujawwad => style == 'مجود';
  bool get hasPreciseTimestamps => quranComRecitationId != null;
  bool get hasDirectEveryAyahVoice => everyAyahFolder != null;

  String get effectiveEveryAyahFolder =>
      everyAyahFolder ?? defaultEveryAyahFolder;

  String get everyAyahVoiceLabel =>
      hasDirectEveryAyahVoice ? shortName : 'محمود خليل الحصري (للآية المنفردة)';

  /// Full display name distinguishing styles for reciters with multiple editions
  /// (e.g. "الشيخ عبدالباسط عبدالصمد (مرتل)" vs "(مجود)").
  String get displayName =>
      shortName.contains('(') || isMujawwad ? '$name ($style)' : name;

  /// Builds the direct streaming MP3 URL for a given Surah number (1..114).
  String getStreamUrl(int surahNumber) {
    final fileNumber = useUnpaddedSurahNumber
        ? surahNumber.toString()
        : surahNumber.toString().padLeft(3, '0');
    final normalizedBase = streamBaseUrl.endsWith('/')
        ? streamBaseUrl
        : '$streamBaseUrl/';
    return '$normalizedBase$fileNumber.mp3';
  }

  /// Builds the exact single-ayah MP3 URL on everyayah.com (e.g. `002025.mp3` for 2:25).
  static String buildEveryAyahUrl(
    String folder,
    int surahNumber,
    int ayahNumber,
  ) {
    final sss = surahNumber.toString().padLeft(3, '0');
    final aaa = ayahNumber.toString().padLeft(3, '0');
    return 'https://everyayah.com/data/$folder/$sss$aaa.mp3';
  }

  String getEveryAyahUrl(int surahNumber, int ayahNumber) =>
      buildEveryAyahUrl(effectiveEveryAyahFolder, surahNumber, ayahNumber);
}
