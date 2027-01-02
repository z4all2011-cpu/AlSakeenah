import 'dart:math' as math;

/// مستويات التدرّج الذكي في «براعم السكينة»:
/// - البرعم الصغير (2–4 سنوات): بازل 2×2 مع ظل مساعد ومغناطيس تثبيت تلقائي.
/// - المستكشف (5–7 سنوات): بازل 3×2 أو 3×3 مع زر تلميح اختياري.
/// - البطل الصغير (8–12 سنة): بازل 4×3 أو 4×4 مع عدّاد حركات ونجمة إضافية.
enum KidsAdaptiveLevel {
  sprout, // 2-4
  explorer, // 5-7
  hero; // 8-12

  String get arabicTitle {
    switch (this) {
      case KidsAdaptiveLevel.sprout:
        return 'البرعم الصغير';
      case KidsAdaptiveLevel.explorer:
        return 'المستكشف';
      case KidsAdaptiveLevel.hero:
        return 'البطل الصغير';
    }
  }

  String get ageRangeLabel {
    switch (this) {
      case KidsAdaptiveLevel.sprout:
        return '2 – 4 سنوات';
      case KidsAdaptiveLevel.explorer:
        return '5 – 7 سنوات';
      case KidsAdaptiveLevel.hero:
        return '8 – 12 سنة';
    }
  }

  /// عدد الصفوف والأعمدة في بازل القصص بحسب المستوى ورقم القصة.
  (int rows, int cols) puzzleGridForStory(int storyIndex) {
    switch (this) {
      case KidsAdaptiveLevel.sprout:
        return (2, 2); // 4 قطع
      case KidsAdaptiveLevel.explorer:
        return storyIndex.isEven ? (2, 3) : (3, 3); // 6 أو 9 قطع
      case KidsAdaptiveLevel.hero:
        return storyIndex.isEven ? (3, 4) : (4, 4); // 12 أو 16 قطعة
    }
  }

  bool get hasMagneticSnapAndShadow => this == KidsAdaptiveLevel.sprout;
  bool get hasOptionalHint => this != KidsAdaptiveLevel.sprout;
  bool get awardsMoveBonusStar => this == KidsAdaptiveLevel.hero;

  KidsAdaptiveLevel? get nextLevel {
    switch (this) {
      case KidsAdaptiveLevel.sprout:
        return KidsAdaptiveLevel.explorer;
      case KidsAdaptiveLevel.explorer:
        return KidsAdaptiveLevel.hero;
      case KidsAdaptiveLevel.hero:
        return null;
    }
  }

  static KidsAdaptiveLevel fromName(String? raw) {
    for (final lvl in KidsAdaptiveLevel.values) {
      if (lvl.name == raw) return lvl;
    }
    return KidsAdaptiveLevel.sprout;
  }
}

/// ملف طفل مستقل داخل «براعم السكينة».
class KidsProfile {
  final String id;
  final String name;
  final String avatarId;
  final KidsAdaptiveLevel level;
  final int stars;
  final Set<int> memorizedSurahs; // من 78 إلى 114
  final Set<String> completedAdhkarToday;
  final String completedAdhkarDate; // YYYY-MM-DD
  final Set<String> completedPuzzles;
  final Set<String> exploredLetters;
  final bool wuduMastered;
  final Set<String> completedBedtimeStories;
  final int quizRoundsCompleted;
  final bool autoPromotionCelebratedForCurrentLevel;

  const KidsProfile({
    required this.id,
    required this.name,
    required this.avatarId,
    required this.level,
    this.stars = 0,
    this.memorizedSurahs = const {},
    this.completedAdhkarToday = const {},
    this.completedAdhkarDate = '',
    this.completedPuzzles = const {},
    this.exploredLetters = const {},
    this.wuduMastered = false,
    this.completedBedtimeStories = const {},
    this.quizRoundsCompleted = 0,
    this.autoPromotionCelebratedForCurrentLevel = false,
  });

  /// نسبة إنجاز أنشطة المستوى الحالي للترقية التلقائية عند الوصول إلى 80% (0.80):
  /// - البرعم الصغير: استكشاف الحروف (هدف 10) + أذكار اليوم (هدف 4) + بازل القصص (هدف 3) + سورة واحدة
  /// - المستكشف: أذكار اليوم (هدف 6) + بازل القصص (هدف 5) + حفظ سور من جزء عمّ (هدف 5)
  /// - البطل الصغير: بازل القصص (هدف 8) + حفظ سور من جزء عمّ (هدف 15) + أذكار اليوم (هدف 10)
  double levelCompletionRatio() {
    switch (level) {
      case KidsAdaptiveLevel.sprout:
        final lScore = math.min(1.0, exploredLetters.length / 10.0);
        final aScore = math.min(1.0, completedAdhkarToday.length / 4.0);
        final pScore = math.min(1.0, completedPuzzles.length / 3.0);
        final qScore = math.min(1.0, memorizedSurahs.length / 1.0);
        return (lScore + aScore + pScore + qScore) / 4.0;
      case KidsAdaptiveLevel.explorer:
        final aScore = math.min(1.0, completedAdhkarToday.length / 6.0);
        final pScore = math.min(1.0, completedPuzzles.length / 5.0);
        final qScore = math.min(1.0, memorizedSurahs.length / 5.0);
        return (aScore + pScore + qScore) / 3.0;
      case KidsAdaptiveLevel.hero:
        final aScore = math.min(1.0, completedAdhkarToday.length / 10.0);
        final pScore = math.min(1.0, completedPuzzles.length / 8.0);
        final qScore = math.min(1.0, memorizedSurahs.length / 15.0);
        return (aScore + pScore + qScore) / 3.0;
    }
  }

  /// يتحقق مما إذا كان الطفل مؤهلاً للترقية التلقائية للمستوى التالي عند بلوغ 80%.
  bool get shouldAutoPromote =>
      level.nextLevel != null && levelCompletionRatio() >= 0.80;

  KidsProfile copyWith({
    String? id,
    String? name,
    String? avatarId,
    KidsAdaptiveLevel? level,
    int? stars,
    Set<int>? memorizedSurahs,
    Set<String>? completedAdhkarToday,
    String? completedAdhkarDate,
    Set<String>? completedPuzzles,
    Set<String>? exploredLetters,
    bool? wuduMastered,
    Set<String>? completedBedtimeStories,
    int? quizRoundsCompleted,
    bool? autoPromotionCelebratedForCurrentLevel,
  }) {
    return KidsProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      avatarId: avatarId ?? this.avatarId,
      level: level ?? this.level,
      stars: stars ?? this.stars,
      memorizedSurahs: memorizedSurahs ?? this.memorizedSurahs,
      completedAdhkarToday: completedAdhkarToday ?? this.completedAdhkarToday,
      completedAdhkarDate: completedAdhkarDate ?? this.completedAdhkarDate,
      completedPuzzles: completedPuzzles ?? this.completedPuzzles,
      exploredLetters: exploredLetters ?? this.exploredLetters,
      wuduMastered: wuduMastered ?? this.wuduMastered,
      completedBedtimeStories:
          completedBedtimeStories ?? this.completedBedtimeStories,
      quizRoundsCompleted: quizRoundsCompleted ?? this.quizRoundsCompleted,
      autoPromotionCelebratedForCurrentLevel:
          autoPromotionCelebratedForCurrentLevel ??
              this.autoPromotionCelebratedForCurrentLevel,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'avatarId': avatarId,
        'level': level.name,
        'stars': stars,
        'memorizedSurahs': memorizedSurahs.toList()..sort(),
        'completedAdhkarToday': completedAdhkarToday.toList()..sort(),
        'completedAdhkarDate': completedAdhkarDate,
        'completedPuzzles': completedPuzzles.toList()..sort(),
        'exploredLetters': exploredLetters.toList()..sort(),
        'wuduMastered': wuduMastered,
        'completedBedtimeStories': completedBedtimeStories.toList()..sort(),
        'quizRoundsCompleted': quizRoundsCompleted,
        'autoPromotionCelebratedForCurrentLevel':
            autoPromotionCelebratedForCurrentLevel,
      };

  factory KidsProfile.fromJson(Map<String, dynamic> json) {
    return KidsProfile(
      id: json['id'] as String? ?? 'child_default',
      name: json['name'] as String? ?? 'عمر',
      avatarId: json['avatarId'] as String? ?? 'crescent',
      level: KidsAdaptiveLevel.fromName(json['level'] as String?),
      stars: (json['stars'] as num?)?.toInt() ?? 0,
      memorizedSurahs: (json['memorizedSurahs'] as List<dynamic>? ?? const [])
          .map((e) => (e as num).toInt())
          .toSet(),
      completedAdhkarToday:
          (json['completedAdhkarToday'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toSet(),
      completedAdhkarDate: json['completedAdhkarDate'] as String? ?? '',
      completedPuzzles:
          (json['completedPuzzles'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toSet(),
      exploredLetters: (json['exploredLetters'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toSet(),
      wuduMastered: json['wuduMastered'] as bool? ?? false,
      completedBedtimeStories:
          (json['completedBedtimeStories'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toSet(),
      quizRoundsCompleted: (json['quizRoundsCompleted'] as num?)?.toInt() ?? 0,
      autoPromotionCelebratedForCurrentLevel:
          json['autoPromotionCelebratedForCurrentLevel'] as bool? ?? false,
    );
  }
}

/// إعدادات قفل الأهل ومؤقّت النوم الهادئ للشاشة (محفوظة تحت بادئة kids_* فقط).
class KidsParentalSettings {
  final bool isLocked;
  final int bedtimeMinutes; // 0 = إيقاف، 10، 15، 20 دقيقة
  final bool isNightTheme;
  final bool sfxEnabled;

  const KidsParentalSettings({
    this.isLocked = false,
    this.bedtimeMinutes = 0,
    this.isNightTheme = false,
    this.sfxEnabled = true,
  });

  KidsParentalSettings copyWith({
    bool? isLocked,
    int? bedtimeMinutes,
    bool? isNightTheme,
    bool? sfxEnabled,
  }) {
    return KidsParentalSettings(
      isLocked: isLocked ?? this.isLocked,
      bedtimeMinutes: bedtimeMinutes ?? this.bedtimeMinutes,
      isNightTheme: isNightTheme ?? this.isNightTheme,
      sfxEnabled: sfxEnabled ?? this.sfxEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'isLocked': isLocked,
        'bedtimeMinutes': bedtimeMinutes,
        'isNightTheme': isNightTheme,
        'sfxEnabled': sfxEnabled,
      };

  factory KidsParentalSettings.fromJson(Map<String, dynamic> json) {
    final rawMin = (json['bedtimeMinutes'] as num?)?.toInt() ?? 0;
    const allowed = [0, 10, 15, 20];
    return KidsParentalSettings(
      isLocked: json['isLocked'] as bool? ?? false,
      bedtimeMinutes: allowed.contains(rawMin) ? rawMin : 0,
      isNightTheme: json['isNightTheme'] as bool? ?? false,
      sfxEnabled: json['sfxEnabled'] as bool? ?? true,
    );
  }
}

/// سجلّ نشاط يومي خفيف لكل طفل لحساب «ملخص الأهل الأسبوعي» (آخر 7 أيام).
class KidsDailyActivity {
  final int surahsListened;
  final int adhkarSaid;
  final int puzzlesCompleted;
  final int quizRounds;
  final int storiesCompleted;

  const KidsDailyActivity({
    this.surahsListened = 0,
    this.adhkarSaid = 0,
    this.puzzlesCompleted = 0,
    this.quizRounds = 0,
    this.storiesCompleted = 0,
  });

  int get totalActions =>
      surahsListened + adhkarSaid + puzzlesCompleted + quizRounds + storiesCompleted;

  KidsDailyActivity copyWith({
    int? surahsListened,
    int? adhkarSaid,
    int? puzzlesCompleted,
    int? quizRounds,
    int? storiesCompleted,
  }) {
    return KidsDailyActivity(
      surahsListened: surahsListened ?? this.surahsListened,
      adhkarSaid: adhkarSaid ?? this.adhkarSaid,
      puzzlesCompleted: puzzlesCompleted ?? this.puzzlesCompleted,
      quizRounds: quizRounds ?? this.quizRounds,
      storiesCompleted: storiesCompleted ?? this.storiesCompleted,
    );
  }

  Map<String, dynamic> toJson() => {
        'surahs': surahsListened,
        'adhkar': adhkarSaid,
        'puzzles': puzzlesCompleted,
        'quiz': quizRounds,
        'stories': storiesCompleted,
      };

  factory KidsDailyActivity.fromJson(Map<String, dynamic> json) {
    return KidsDailyActivity(
      surahsListened: (json['surahs'] as num?)?.toInt() ?? 0,
      adhkarSaid: (json['adhkar'] as num?)?.toInt() ?? 0,
      puzzlesCompleted: (json['puzzles'] as num?)?.toInt() ?? 0,
      quizRounds: (json['quiz'] as num?)?.toInt() ?? 0,
      storiesCompleted: (json['stories'] as num?)?.toInt() ?? 0,
    );
  }
}

/// ملخص نشاط الطفل خلال آخر 7 أيام لبطاقة الأهل.
class KidsWeeklySummary {
  final int surahsListened;
  final int adhkarSaid;
  final int puzzlesCompleted;
  final int quizRounds;
  final int storiesCompleted;
  final int activeDays;

  const KidsWeeklySummary({
    required this.surahsListened,
    required this.adhkarSaid,
    required this.puzzlesCompleted,
    required this.quizRounds,
    required this.storiesCompleted,
    required this.activeDays,
  });

  int get totalActivities =>
      surahsListened + adhkarSaid + puzzlesCompleted + quizRounds + storiesCompleted;
}

/// سجلّ نشاط العائلة (`kids_activity_log_v1`) مفهرس بـ `childId -> YYYY-MM-DD -> KidsDailyActivity`.
class KidsActivityLog {
  final Map<String, Map<String, KidsDailyActivity>> entries;

  const KidsActivityLog({this.entries = const {}});

  KidsActivityLog record({
    required String childId,
    required String dateKey,
    int surahs = 0,
    int adhkar = 0,
    int puzzles = 0,
    int quiz = 0,
    int stories = 0,
  }) {
    final outer = Map<String, Map<String, KidsDailyActivity>>.from(
      entries.map((k, v) => MapEntry(k, Map<String, KidsDailyActivity>.from(v))),
    );
    final childMap = outer.putIfAbsent(childId, () => {});
    final cur = childMap[dateKey] ?? const KidsDailyActivity();
    childMap[dateKey] = cur.copyWith(
      surahsListened: cur.surahsListened + surahs,
      adhkarSaid: cur.adhkarSaid + adhkar,
      puzzlesCompleted: cur.puzzlesCompleted + puzzles,
      quizRounds: cur.quizRounds + quiz,
      storiesCompleted: cur.storiesCompleted + stories,
    );
    return KidsActivityLog(entries: outer);
  }

  /// يحتفظ بآخر 14 يوماً فقط ليبقى حجم التخزين والنسخ الاحتياطي صغيراً جداً.
  KidsActivityLog pruneOld({DateTime? now, int keepDays = 14}) {
    final cutoff = (now ?? DateTime.now()).subtract(Duration(days: keepDays));
    final cutoffKey = _formatDate(cutoff);
    final cleaned = <String, Map<String, KidsDailyActivity>>{};
    entries.forEach((childId, byDate) {
      final kept = <String, KidsDailyActivity>{};
      byDate.forEach((dateKey, act) {
        if (dateKey.compareTo(cutoffKey) >= 0) {
          kept[dateKey] = act;
        }
      });
      if (kept.isNotEmpty) cleaned[childId] = kept;
    });
    return KidsActivityLog(entries: cleaned);
  }

  KidsWeeklySummary summarizeLast7Days(String childId, {DateTime? now}) {
    final today = now ?? DateTime.now();
    final validKeys = <String>{};
    for (var i = 0; i < 7; i++) {
      validKeys.add(_formatDate(today.subtract(Duration(days: i))));
    }
    final byDate = entries[childId] ?? const {};
    var surahs = 0;
    var adhkar = 0;
    var puzzles = 0;
    var quiz = 0;
    var stories = 0;
    var activeDays = 0;

    byDate.forEach((dateKey, act) {
      if (validKeys.contains(dateKey)) {
        surahs += act.surahsListened;
        adhkar += act.adhkarSaid;
        puzzles += act.puzzlesCompleted;
        quiz += act.quizRounds;
        stories += act.storiesCompleted;
        if (act.totalActions > 0) activeDays += 1;
      }
    });

    return KidsWeeklySummary(
      surahsListened: surahs,
      adhkarSaid: adhkar,
      puzzlesCompleted: puzzles,
      quizRounds: quiz,
      storiesCompleted: stories,
      activeDays: activeDays,
    );
  }

  Map<String, dynamic> toJson() => entries.map(
        (childId, byDate) => MapEntry(
          childId,
          byDate.map((d, a) => MapEntry(d, a.toJson())),
        ),
      );

  factory KidsActivityLog.fromJson(Map<String, dynamic> json) {
    final map = <String, Map<String, KidsDailyActivity>>{};
    json.forEach((childId, rawDates) {
      if (rawDates is Map<String, dynamic>) {
        final inner = <String, KidsDailyActivity>{};
        rawDates.forEach((dateKey, rawAct) {
          if (rawAct is Map<String, dynamic>) {
            inner[dateKey] = KidsDailyActivity.fromJson(rawAct);
          }
        });
        if (inner.isNotEmpty) map[childId] = inner;
      }
    });
    return KidsActivityLog(entries: map);
  }

  static String _formatDate(DateTime d) {
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }
}

/// نتيجة استعادة نسخة احتياطية لعائلة «براعم السكينة».
class KidsBackupImportResult {
  final bool ok;
  final int profilesCount;
  final String? errorMessage;

  const KidsBackupImportResult({
    required this.ok,
    this.profilesCount = 0,
    this.errorMessage,
  });
}

/// مسألة رياضية بسيطة للتحقق من ولي الأمر (قفل الأهل).
class ParentalMathChallenge {
  final int a;
  final int b;

  const ParentalMathChallenge(this.a, this.b);

  int get answer => a * b;
  String get questionArabic => '$a × $b = ؟';

  bool verify(String rawInput) {
    final normalized = _normalizeArabicDigits(rawInput.trim());
    final parsed = int.tryParse(normalized);
    return parsed != null && parsed == answer;
  }

  static ParentalMathChallenge generate([math.Random? random]) {
    final r = random ?? math.Random();
    final a = 3 + r.nextInt(7); // 3..9
    final b = 3 + r.nextInt(7); // 3..9
    return ParentalMathChallenge(a, b);
  }

  static String _normalizeArabicDigits(String input) {
    const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
    final buf = StringBuffer();
    for (final ch in input.split('')) {
      final idx = arabicDigits.indexOf(ch);
      buf.write(idx >= 0 ? idx.toString() : ch);
    }
    return buf.toString();
  }
}
