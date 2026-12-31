import '../services/storage_service.dart';

/// نموذج خطة الختمة اليومية (مبني على 604 صفحات للمصحف الشريف).
class KhatmahPlan {
  static const int totalMushafPages = 604;

  /// رقم أول صفحة في مصحف المدينة (604 صفحة) لكل سورة من 1 إلى 114.
  static const List<int> surahStartPages = [
    1, 2, 50, 77, 106, 128, 151, 177, 187, 208,
    221, 235, 249, 255, 262, 267, 282, 293, 305, 312,
    322, 332, 342, 350, 359, 367, 377, 385, 396, 404,
    411, 415, 418, 428, 434, 440, 446, 453, 458, 467,
    477, 483, 489, 496, 499, 502, 507, 511, 515, 518,
    520, 523, 526, 528, 531, 534, 537, 542, 545, 549,
    551, 553, 554, 556, 558, 560, 562, 564, 566, 568,
    570, 572, 574, 575, 577, 578, 580, 582, 583, 585,
    586, 587, 587, 589, 590, 591, 591, 592, 593, 594,
    595, 595, 596, 596, 597, 597, 598, 598, 599, 599,
    600, 600, 601, 601, 601, 602, 602, 602, 603, 603,
    603, 604, 604, 604,
  ];

  final int targetDays;
  final DateTime startedAt;
  final int currentPage;
  final String lastReadDateKey;
  final int pagesReadOnLastDate;

  const KhatmahPlan({
    required this.targetDays,
    required this.startedAt,
    this.currentPage = 0,
    required this.lastReadDateKey,
    this.pagesReadOnLastDate = 0,
  });

  factory KhatmahPlan.create({
    required int targetDays,
    int initialPage = 0,
    DateTime? now,
  }) {
    final ts = now ?? DateTime.now();
    return KhatmahPlan(
      targetDays: targetDays.clamp(1, 365),
      startedAt: ts,
      currentPage: initialPage.clamp(0, totalMushafPages),
      lastReadDateKey: StorageService.formatDateKey(ts),
      pagesReadOnLastDate: 0,
    );
  }

  /// عدد الصفحات اليومي المطلوب (مثال: 30 يوماً = 20 صفحة، 60 يوماً = 10 صفحات، 15 يوماً = 40 صفحة).
  int get dailyTargetPages =>
      (totalMushafPages / targetDays).round().clamp(1, totalMushafPages);

  bool get isCompleted => currentPage >= totalMushafPages;

  int get remainingTotalPages =>
      (totalMushafPages - currentPage).clamp(0, totalMushafPages);

  double get overallProgress =>
      (currentPage / totalMushafPages).clamp(0.0, 1.0);

  int get overallPercent => (overallProgress * 100).round();

  int pagesReadToday({DateTime? now}) {
    final todayKey = StorageService.formatDateKey(now ?? DateTime.now());
    return lastReadDateKey == todayKey ? pagesReadOnLastDate : 0;
  }

  int remainingPagesToday({DateTime? now}) {
    if (isCompleted) return 0;
    final read = pagesReadToday(now: now);
    final rem = (dailyTargetPages - read).clamp(0, dailyTargetPages);
    return rem > remainingTotalPages ? remainingTotalPages : rem;
  }

  double todayProgress({DateTime? now}) {
    if (isCompleted) return 1.0;
    final target = dailyTargetPages;
    if (target <= 0) return 1.0;
    return (pagesReadToday(now: now) / target).clamp(0.0, 1.0);
  }

  int get nextPageToRead =>
      (currentPage + 1).clamp(1, totalMushafPages);

  /// يحدّث تقدّم الختمة تلقائياً عند قراءة/الوصول إلى صفحة جديدة في المصحف.
  KhatmahPlan recordPageReached(int pageNumber, {DateTime? now}) {
    final clampedPage = pageNumber.clamp(1, totalMushafPages);
    final todayKey = StorageService.formatDateKey(now ?? DateTime.now());
    final existingToday =
        lastReadDateKey == todayKey ? pagesReadOnLastDate : 0;

    if (clampedPage <= currentPage) {
      return KhatmahPlan(
        targetDays: targetDays,
        startedAt: startedAt,
        currentPage: currentPage,
        lastReadDateKey: todayKey,
        pagesReadOnLastDate: existingToday,
      );
    }

    final newlyRead = clampedPage - currentPage;
    return KhatmahPlan(
      targetDays: targetDays,
      startedAt: startedAt,
      currentPage: clampedPage,
      lastReadDateKey: todayKey,
      pagesReadOnLastDate: existingToday + newlyRead,
    );
  }

  KhatmahPlan copyWith({
    int? targetDays,
    DateTime? startedAt,
    int? currentPage,
    String? lastReadDateKey,
    int? pagesReadOnLastDate,
  }) {
    return KhatmahPlan(
      targetDays: (targetDays ?? this.targetDays).clamp(1, 365),
      startedAt: startedAt ?? this.startedAt,
      currentPage: (currentPage ?? this.currentPage).clamp(0, totalMushafPages),
      lastReadDateKey: lastReadDateKey ?? this.lastReadDateKey,
      pagesReadOnLastDate: pagesReadOnLastDate ?? this.pagesReadOnLastDate,
    );
  }

  Map<String, dynamic> toJson() => {
        'targetDays': targetDays,
        'startedAt': startedAt.toIso8601String(),
        'currentPage': currentPage,
        'lastReadDateKey': lastReadDateKey,
        'pagesReadOnLastDate': pagesReadOnLastDate,
      };

  factory KhatmahPlan.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return KhatmahPlan(
      targetDays: (json['targetDays'] as int? ?? 30).clamp(1, 365),
      startedAt:
          DateTime.tryParse(json['startedAt'] as String? ?? '') ?? now,
      currentPage:
          (json['currentPage'] as int? ?? 0).clamp(0, totalMushafPages),
      lastReadDateKey: json['lastReadDateKey'] as String? ??
          StorageService.formatDateKey(now),
      pagesReadOnLastDate: (json['pagesReadOnLastDate'] as int? ?? 0)
          .clamp(0, totalMushafPages),
    );
  }

  /// يعيد رقم السورة التي تحتوي الصفحة المطلوبة في مصحف المدينة (1..604).
  static int surahNumberForPage(int pageNumber) {
    final page = pageNumber.clamp(1, totalMushafPages);
    var matchedSurah = 1;
    for (var i = 0; i < surahStartPages.length; i++) {
      if (surahStartPages[i] <= page) {
        matchedSurah = i + 1;
      } else {
        break;
      }
    }
    return matchedSurah;
  }
}
