enum RevelationType {
  makki,
  madani;

  String get arabicLabel => this == RevelationType.makki ? 'مكية' : 'مدنية';
}

class Surah {
  final int number;
  final String name;
  final String englishName;
  final RevelationType revelationType;
  final int ayahCount;

  const Surah({
    required this.number,
    required this.name,
    required this.englishName,
    required this.revelationType,
    required this.ayahCount,
  });

  /// Returns zero-padded 3-digit Surah number, e.g. "001", "036", "114".
  String get paddedNumber => number.toString().padLeft(3, '0');

  /// Standard local MP3 filename, e.g. "001 - سورة الفاتحة.mp3".
  String get standardLocalFileName => '$paddedNumber - سورة $name.mp3';

  /// Display title with prefix, e.g. "سورة الفاتحة".
  String get fullName => 'سورة $name';

  /// Arabic pluralized ayah count label, e.g. "7 آيات" or "286 آية".
  String get ayahCountLabel {
    final unit = (ayahCount >= 3 && ayahCount <= 10) ? 'آيات' : 'آية';
    return '$ayahCount $unit';
  }
}
