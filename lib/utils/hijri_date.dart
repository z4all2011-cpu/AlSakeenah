/// حساب التاريخ الهجري العربي 100% أوفلاين (خوارزمية التقويم الإسلامي القياسية / الكويتية)
/// متطابقة حرفياً مع النسخة الأصلية في Kotlin (`HijriCalendarHelper.kt`) مع دعم تعديل ±2 يوم.
class HijriDate {
  final int year;
  final int month; // 1..12
  final int day; // 1..30

  const HijriDate({
    required this.year,
    required this.month,
    required this.day,
  });

  static const List<String> arabicMonths = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  String get monthNameArabic {
    final idx = (month - 1).clamp(0, arabicMonths.length - 1);
    return arabicMonths[idx];
  }

  /// مثال: `23 رجب 1448 هـ`
  String get formattedArabic => '$day $monthNameArabic $year هـ';

  /// مثال: `23 رجب`
  String get shortArabic => '$day $monthNameArabic';

  /// يحوّل التاريخ الميلادي إلى رقم اليوم اليولياني (JDN).
  static int gregorianToJdn(int year, int month, int day) {
    final a = (14 - month) ~/ 12;
    final y = year + 4800 - a;
    final m = month + 12 * a - 3;
    return day +
        ((153 * m + 2) ~/ 5) +
        365 * y +
        (y ~/ 4) -
        (y ~/ 100) +
        (y ~/ 400) -
        32045;
  }

  /// يحوّل التاريخ الميلادي [date] إلى التاريخ الهجري مع إزاحة اختيارية من `-2` إلى `+2` يوم.
  static HijriDate fromGregorian(DateTime date, {int dayOffset = 0}) {
    final clampedOffset = dayOffset.clamp(-2, 2);
    final jdn = gregorianToJdn(date.year, date.month, date.day) + clampedOffset;

    var l = jdn - 1948440 + 10632;
    final n = (l - 1) ~/ 10631;
    l = l - 10631 * n + 354;
    final j = ((10985 - l) ~/ 5316) * ((50 * l) ~/ 17719) +
        (l ~/ 5670) * ((43 * l) ~/ 15238);
    l = l -
        ((30 - j) ~/ 15) * ((17719 * j) ~/ 50) -
        (j ~/ 16) * ((15238 * j) ~/ 43) +
        29;
    final month = (24 * l) ~/ 709;
    final day = l - (709 * month) ~/ 24;
    final year = 30 * n + j - 30;

    return HijriDate(year: year, month: month, day: day);
  }

  @override
  bool operator ==(Object other) =>
      other is HijriDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => formattedArabic;
}
