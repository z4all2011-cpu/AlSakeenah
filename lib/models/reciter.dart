class Reciter {
  final String id;
  final String name;
  final String shortName;
  final String riwayah;
  final String style;
  final String country;
  final String streamBaseUrl;

  /// Optional recitation ID on api.quran.com for exact ayah-level audio timestamps.
  final int? quranComRecitationId;

  const Reciter({
    required this.id,
    required this.name,
    required this.shortName,
    required this.riwayah,
    this.style = 'مرتل',
    required this.country,
    required this.streamBaseUrl,
    this.quranComRecitationId,
  });

  bool get isMujawwad => style == 'مجود';
  bool get hasPreciseTimestamps => quranComRecitationId != null;

  /// Full display name distinguishing styles for reciters with multiple editions
  /// (e.g. "الشيخ عبدالباسط عبدالصمد (مرتل)" vs "(مجود)").
  String get displayName =>
      shortName.contains('(') || isMujawwad ? '$name ($style)' : name;

  /// Builds the direct streaming MP3 URL for a given Surah number (1..114).
  String getStreamUrl(int surahNumber) {
    final padded = surahNumber.toString().padLeft(3, '0');
    final normalizedBase = streamBaseUrl.endsWith('/')
        ? streamBaseUrl
        : '$streamBaseUrl/';
    return '$normalizedBase$padded.mp3';
  }
}
