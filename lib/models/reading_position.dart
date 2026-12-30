/// موضع القراءة المحفوظ تلقائياً في المصحف (آخر سورة وصفحة وآية).
class ReadingPosition {
  final int surahNumber;
  final int pageNumber;
  final int pageIndex;
  final int ayahNumber;
  final DateTime updatedAt;

  const ReadingPosition({
    required this.surahNumber,
    required this.pageNumber,
    required this.pageIndex,
    required this.ayahNumber,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'surahNumber': surahNumber,
        'pageNumber': pageNumber,
        'pageIndex': pageIndex,
        'ayahNumber': ayahNumber,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory ReadingPosition.fromJson(Map<String, dynamic> json) {
    return ReadingPosition(
      surahNumber: (json['surahNumber'] as num).toInt(),
      pageNumber: (json['pageNumber'] as num?)?.toInt() ?? 1,
      pageIndex: (json['pageIndex'] as num?)?.toInt() ?? 0,
      ayahNumber: (json['ayahNumber'] as num?)?.toInt() ?? 1,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

/// علامة مرجعية يدوية (فاصل) يحفظها المستخدم على آية محددة.
class AyahBookmark {
  final int surahNumber;
  final int pageNumber;
  final int ayahNumber;
  final String excerpt;
  final DateTime createdAt;

  const AyahBookmark({
    required this.surahNumber,
    required this.pageNumber,
    required this.ayahNumber,
    this.excerpt = '',
    required this.createdAt,
  });

  String get id => '${surahNumber}_$ayahNumber';

  Map<String, dynamic> toJson() => {
        'surahNumber': surahNumber,
        'pageNumber': pageNumber,
        'ayahNumber': ayahNumber,
        'excerpt': excerpt,
        'createdAt': createdAt.toIso8601String(),
      };

  factory AyahBookmark.fromJson(Map<String, dynamic> json) {
    return AyahBookmark(
      surahNumber: (json['surahNumber'] as num).toInt(),
      pageNumber: (json['pageNumber'] as num?)?.toInt() ?? 1,
      ayahNumber: (json['ayahNumber'] as num).toInt(),
      excerpt: json['excerpt'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
