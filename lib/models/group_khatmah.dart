/// حالة جزء واحد داخل الختمة الجماعية.
enum GroupPartStatus {
  available,
  reading,
  completed;

  static GroupPartStatus fromApi(String? raw) {
    switch (raw) {
      case 'reading':
        return GroupPartStatus.reading;
      case 'completed':
        return GroupPartStatus.completed;
      default:
        return GroupPartStatus.available;
    }
  }
}

/// نموذج جزء/حزب واحد داخل ختمة جماعية.
class GroupKhatmahPart {
  final int partNumber;
  final GroupPartStatus status;
  final String? readerName;
  final bool isMine;
  final int updatedAt;

  const GroupKhatmahPart({
    required this.partNumber,
    required this.status,
    this.readerName,
    this.isMine = false,
    required this.updatedAt,
  });

  factory GroupKhatmahPart.fromJson(Map<String, dynamic> json) {
    return GroupKhatmahPart(
      partNumber: (json['partNumber'] as num?)?.toInt() ?? 1,
      status: GroupPartStatus.fromApi(json['status'] as String?),
      readerName: json['readerName'] as String?,
      isMine: json['isMine'] as bool? ?? false,
      updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'partNumber': partNumber,
        'status': status.name,
        'readerName': readerName,
        'isMine': isMine,
        'updatedAt': updatedAt,
      };
}

/// نموذج الختمة الجماعية الكامل مع الأجزاء ونسبة الإنجاز.
class GroupKhatmah {
  final String code;
  final String title;
  final String dedication;
  final int partsCount; // 30 or 60
  final String creatorName;
  final String? targetDate;
  final int createdAt;
  final int updatedAt;
  final bool isCreator;
  final List<GroupKhatmahPart> parts;

  const GroupKhatmah({
    required this.code,
    required this.title,
    required this.dedication,
    required this.partsCount,
    required this.creatorName,
    this.targetDate,
    required this.createdAt,
    required this.updatedAt,
    required this.isCreator,
    required this.parts,
  });

  int get completedCount =>
      parts.where((p) => p.status == GroupPartStatus.completed).length;

  int get readingCount =>
      parts.where((p) => p.status == GroupPartStatus.reading).length;

  int get availableCount =>
      parts.where((p) => p.status == GroupPartStatus.available).length;

  double get progress =>
      partsCount > 0 ? (completedCount / partsCount).clamp(0.0, 1.0) : 0.0;

  int get progressPercent => (progress * 100).round();

  bool get isCompleted => partsCount > 0 && completedCount >= partsCount;

  String get unitSingular => partsCount == 60 ? 'حزب' : 'جزء';

  String get unitPlural => partsCount == 60 ? 'حزباً' : 'جزءاً';

  /// أول جزء يحجزه المستخدم حالياً وقيد القراءة.
  GroupKhatmahPart? get activeReadingPartForMe {
    for (final p in parts) {
      if (p.isMine && p.status == GroupPartStatus.reading) return p;
    }
    return null;
  }

  /// جميع الأجزاء التي يحجزها المستخدم حالياً.
  List<GroupKhatmahPart> get myParts =>
      parts.where((p) => p.isMine).toList(growable: false);

  factory GroupKhatmah.fromJson(Map<String, dynamic> json) {
    final rawParts = json['parts'] as List<dynamic>? ?? const [];
    final parsedParts = rawParts
        .whereType<Map<String, dynamic>>()
        .map(GroupKhatmahPart.fromJson)
        .toList()
      ..sort((a, b) => a.partNumber.compareTo(b.partNumber));

    return GroupKhatmah(
      code: (json['code'] as String? ?? '').toUpperCase(),
      title: json['title'] as String? ?? 'ختمة جماعية',
      dedication: json['dedication'] as String? ?? '',
      partsCount: (json['partsCount'] as num?)?.toInt() == 60 ? 60 : 30,
      creatorName: json['creatorName'] as String? ?? 'مشارك',
      targetDate: json['targetDate'] as String?,
      createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
      updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
      isCreator: json['isCreator'] as bool? ?? false,
      parts: parsedParts,
    );
  }

  Map<String, dynamic> toJson() => {
        'code': code,
        'title': title,
        'dedication': dedication,
        'partsCount': partsCount,
        'creatorName': creatorName,
        'targetDate': targetDate,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'isCreator': isCreator,
        'parts': parts.map((p) => p.toJson()).toList(),
      };
}

/// ملخص محفوظ محلياً لقائمة «ختماتي» (يعمل أوفلاين ويعرض آخر حالة مخبّأة).
class SavedGroupKhatmahEntry {
  final String code;
  final String title;
  final String dedication;
  final int partsCount;
  final int completedCount;
  final bool isCreator;
  final int lastOpenedAt;

  const SavedGroupKhatmahEntry({
    required this.code,
    required this.title,
    required this.dedication,
    required this.partsCount,
    required this.completedCount,
    required this.isCreator,
    required this.lastOpenedAt,
  });

  double get progress =>
      partsCount > 0 ? (completedCount / partsCount).clamp(0.0, 1.0) : 0.0;

  int get progressPercent => (progress * 100).round();

  factory SavedGroupKhatmahEntry.fromKhatmah(GroupKhatmah k) {
    return SavedGroupKhatmahEntry(
      code: k.code,
      title: k.title,
      dedication: k.dedication,
      partsCount: k.partsCount,
      completedCount: k.completedCount,
      isCreator: k.isCreator,
      lastOpenedAt: DateTime.now().millisecondsSinceEpoch,
    );
  }

  factory SavedGroupKhatmahEntry.fromJson(Map<String, dynamic> json) {
    return SavedGroupKhatmahEntry(
      code: (json['code'] as String? ?? '').toUpperCase(),
      title: json['title'] as String? ?? 'ختمة جماعية',
      dedication: json['dedication'] as String? ?? '',
      partsCount: (json['partsCount'] as num?)?.toInt() == 60 ? 60 : 30,
      completedCount: (json['completedCount'] as num?)?.toInt() ?? 0,
      isCreator: json['isCreator'] as bool? ?? false,
      lastOpenedAt: (json['lastOpenedAt'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'code': code,
        'title': title,
        'dedication': dedication,
        'partsCount': partsCount,
        'completedCount': completedCount,
        'isCreator': isCreator,
        'lastOpenedAt': lastOpenedAt,
      };
}
