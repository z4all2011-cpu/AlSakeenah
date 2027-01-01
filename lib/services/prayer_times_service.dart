import 'dart:math' as math;
import '../models/prayer_settings.dart';

/// مواقيت الصلوات ليوم واحد.
class DailyPrayerTimes {
  final DateTime date;
  final DateTime fajr;
  final DateTime sunrise;
  final DateTime dhuhr;
  final DateTime asr;
  final DateTime maghrib;
  final DateTime isha;

  const DailyPrayerTimes({
    required this.date,
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
  });

  DateTime timeFor(PrayerType type) {
    switch (type) {
      case PrayerType.fajr:
        return fajr;
      case PrayerType.sunrise:
        return sunrise;
      case PrayerType.dhuhr:
        return dhuhr;
      case PrayerType.asr:
        return asr;
      case PrayerType.maghrib:
        return maghrib;
      case PrayerType.isha:
        return isha;
    }
  }

  /// الصلوات الخمس المفروضة بالترتيب.
  List<(PrayerType, DateTime)> get obligatoryPrayers => [
        (PrayerType.fajr, fajr),
        (PrayerType.dhuhr, dhuhr),
        (PrayerType.asr, asr),
        (PrayerType.maghrib, maghrib),
        (PrayerType.isha, isha),
      ];

  /// جميع الأوقات بما فيها الشروق.
  List<(PrayerType, DateTime)> get allTimes => [
        (PrayerType.fajr, fajr),
        (PrayerType.sunrise, sunrise),
        (PrayerType.dhuhr, dhuhr),
        (PrayerType.asr, asr),
        (PrayerType.maghrib, maghrib),
        (PrayerType.isha, isha),
      ];
}

/// حالة الصلاة القادمة والحالية مع العد التنازلي.
class NextPrayerSnapshot {
  final PrayerType nextPrayer;
  final DateTime nextTime;
  final Duration remaining;
  final PrayerType currentPrayer;

  const NextPrayerSnapshot({
    required this.nextPrayer,
    required this.nextTime,
    required this.remaining,
    required this.currentPrayer,
  });

  String get formattedCountdown {
    final totalSec = remaining.inSeconds < 0 ? 0 : remaining.inSeconds;
    final h = (totalSec ~/ 3600).toString().padLeft(2, '0');
    final m = ((totalSec % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }
}

/// خدمة حساب مواقيت الصلاة واتجاه القبلة 100% أوفلاين باستخدام المعادلات الفلكية القياسية
/// (Jean Meeus / US Naval Observatory solar position equations).
class PrayerTimesService {
  PrayerTimesService._();

  static const double _kaabaLat = 21.422487;
  static const double _kaabaLng = 39.826206;

  static double _degToRad(double d) => d * math.pi / 180.0;
  static double _radToDeg(double r) => r * 180.0 / math.pi;
  static double _sinD(double d) => math.sin(_degToRad(d));
  static double _cosD(double d) => math.cos(_degToRad(d));
  static double _tanD(double d) => math.tan(_degToRad(d));
  static double _asinD(double x) => _radToDeg(math.asin(x.clamp(-1.0, 1.0)));
  static double _acosD(double x) => _radToDeg(math.acos(x.clamp(-1.0, 1.0)));
  static double _atan2D(double y, double x) => _radToDeg(math.atan2(y, x));
  static double _acotD(double x) => _radToDeg(math.atan(1.0 / x));

  static double _fixAngle(double a) {
    final r = a - 360.0 * (a / 360.0).floor();
    return r < 0 ? r + 360.0 : r;
  }

  static double _fixHour(double h) {
    final r = h - 24.0 * (h / 24.0).floor();
    return r < 0 ? r + 24.0 : r;
  }

  /// يحسب اليوم اليولياني عند منتصف الليل UTC.
  static double _julianDay(int year, int month, int day) {
    var y = year;
    var m = month;
    if (m <= 2) {
      y -= 1;
      m += 12;
    }
    final a = (y / 100.0).floor();
    final b = 2 - a + (a / 4.0).floor();
    return (365.25 * (y + 4716)).floor() +
        (30.6001 * (m + 1)).floor() +
        day +
        b -
        1524.5;
  }

  /// يعيد (ميل الشمس بالدرجات، معادلة الزمن بالساعات) لليوم اليولياني.
  static (double declination, double equationOfTime) _sunPosition(double jd) {
    final d = jd - 2451545.0;
    final g = _fixAngle(357.529 + 0.98560028 * d);
    final q = _fixAngle(280.459 + 0.98564736 * d);
    final l = _fixAngle(q + 1.915 * _sinD(g) + 0.020 * _sinD(2 * g));

    final e = 23.439 - 0.00000036 * d;
    final ra = _atan2D(_cosD(e) * _sinD(l), _cosD(l)) / 15.0;
    final decl = _asinD(_sinD(e) * _sinD(l));
    final eqt = q / 15.0 - _fixHour(ra);
    return (decl, eqt);
  }

  static double _midDay(double jd, double dayFraction) {
    final (_, eqt) = _sunPosition(jd + dayFraction);
    return _fixHour(12.0 - eqt);
  }

  static double _sunAngleTime(
    double jd,
    double lat,
    double angleDeg,
    double dayFraction, {
    required bool isMorning,
  }) {
    final (decl, _) = _sunPosition(jd + dayFraction);
    final noon = _midDay(jd, dayFraction);
    final numerator = -_sinD(angleDeg) - _sinD(decl) * _sinD(lat);
    final denominator = _cosD(decl) * _cosD(lat);
    final cosT = (numerator / denominator).clamp(-1.0, 1.0);
    final t = _acosD(cosT) / 15.0;
    return noon + (isMorning ? -t : t);
  }

  static double _asrTime(
    double jd,
    double lat,
    int shadowFactor,
    double dayFraction,
  ) {
    final (decl, _) = _sunPosition(jd + dayFraction);
    final angle = -_acotD(shadowFactor + _tanD((lat - decl).abs()));
    return _sunAngleTime(jd, lat, angle, dayFraction, isMorning: false);
  }

  /// يحسب مواقيت الصلاة الستة ليوم [date] وفقاً لـ [settings] أوفلاين بالكامل.
  static DailyPrayerTimes calculateForDate(
    DateTime date,
    PrayerSettings settings, {
    double? utcOffsetOverride,
  }) {
    final lat = settings.city.latitude;
    final lng = settings.city.longitude;
    final tz = utcOffsetOverride ?? settings.city.utcOffsetHours;
    final method = settings.method;
    final shadowFactor = settings.madhab.shadowFactor;

    final jdBase = _julianDay(date.year, date.month, date.day) - lng / (15.0 * 24.0);

    // Two iterations for astronomical sub-minute precision
    var fajr = 5.0 / 24.0;
    var sunrise = 6.0 / 24.0;
    var dhuhr = 12.0 / 24.0;
    var asr = 13.0 / 24.0;
    var maghrib = 18.0 / 24.0;
    var isha = 19.0 / 24.0;

    for (var pass = 0; pass < 2; pass++) {
      fajr = _sunAngleTime(
            jdBase,
            lat,
            method.fajrAngle,
            fajr,
            isMorning: true,
          ) /
          24.0;
      sunrise = _sunAngleTime(
            jdBase,
            lat,
            0.833,
            sunrise,
            isMorning: true,
          ) /
          24.0;
      dhuhr = _midDay(jdBase, dhuhr) / 24.0;
      asr = _asrTime(jdBase, lat, shadowFactor, asr) / 24.0;
      maghrib = _sunAngleTime(
            jdBase,
            lat,
            0.833,
            maghrib,
            isMorning: false,
          ) /
          24.0;
      if (method.ishaAngle != null) {
        isha = _sunAngleTime(
              jdBase,
              lat,
              method.ishaAngle!,
              isha,
              isMorning: false,
            ) /
            24.0;
      } else {
        isha = maghrib + (method.ishaIntervalMinutes / (24.0 * 60.0));
      }
    }

    final tzShift = tz - lng / 15.0;

    DateTime toLocalDateTime(double dayFrac) {
      var hours = dayFrac * 24.0 + tzShift;
      // Normalize hours into [0, 24)
      hours = _fixHour(hours);
      final totalMinutes = (hours * 60.0).round();
      final h = (totalMinutes ~/ 60) % 24;
      final m = totalMinutes % 60;
      return DateTime(date.year, date.month, date.day, h, m);
    }

    final fajrDt = toLocalDateTime(fajr);
    final sunriseDt = toLocalDateTime(sunrise);
    final dhuhrDt = toLocalDateTime(dhuhr);
    final asrDt = toLocalDateTime(asr);
    final maghribDt = toLocalDateTime(maghrib);
    final ishaDt = method.ishaAngle != null
        ? toLocalDateTime(isha)
        : maghribDt.add(Duration(minutes: method.ishaIntervalMinutes));

    return DailyPrayerTimes(
      date: DateTime(date.year, date.month, date.day),
      fajr: fajrDt,
      sunrise: sunriseDt,
      dhuhr: dhuhrDt,
      asr: asrDt,
      maghrib: maghribDt,
      isha: ishaDt,
    );
  }

  /// يحدد الصلاة القادمة والوقت المتبقي لها بدقة بالثانية والصلاة الحالية.
  static NextPrayerSnapshot resolveNextPrayer(
    PrayerSettings settings, {
    DateTime? now,
  }) {
    final ts = now ?? DateTime.now();
    final today = calculateForDate(ts, settings);
    final tomorrow = calculateForDate(ts.add(const Duration(days: 1)), settings);

    final obligatory = today.obligatoryPrayers;
    for (var i = 0; i < obligatory.length; i++) {
      final (type, time) = obligatory[i];
      if (time.isAfter(ts)) {
        final current =
            i == 0 ? PrayerType.isha : obligatory[i - 1].$1;
        return NextPrayerSnapshot(
          nextPrayer: type,
          nextTime: time,
          remaining: time.difference(ts),
          currentPrayer: current,
        );
      }
    }

    // After Isha -> next prayer is tomorrow's Fajr
    return NextPrayerSnapshot(
      nextPrayer: PrayerType.fajr,
      nextTime: tomorrow.fajr,
      remaining: tomorrow.fajr.difference(ts),
      currentPrayer: PrayerType.isha,
    );
  }

  /// يحسب زاوية اتجاه القبلة من الشمال الحقيقي (0°–360°) أوفلاين بالكامل.
  static double computeQiblaBearing(double latitude, double longitude) {
    final lat1 = _degToRad(latitude);
    final lat2 = _degToRad(_kaabaLat);
    final dLng = _degToRad(_kaabaLng - longitude);

    final y = math.sin(dLng);
    final x = math.cos(lat1) * math.tan(lat2) - math.sin(lat1) * math.cos(dLng);
    var bearing = _radToDeg(math.atan2(y, x));
    bearing = (bearing + 360.0) % 360.0;
    return bearing;
  }

  /// يحسب المسافة التقريبية بالكيلومترات إلى الكعبة المشرفة (Haversine).
  static double computeDistanceToKaabaKm(double latitude, double longitude) {
    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(_kaabaLat - latitude);
    final dLng = _degToRad(_kaabaLng - longitude);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(latitude)) *
            math.cos(_degToRad(_kaabaLat)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  /// وصف الاتجاه الجغرافي العربي (مثل: جنوب شرق).
  static String cardinalDirectionArabic(double degrees) {
    final d = (degrees % 360 + 360) % 360;
    if (d >= 337.5 || d < 22.5) return 'الشمال';
    if (d < 67.5) return 'الشمال الشرقي';
    if (d < 112.5) return 'الشرق';
    if (d < 157.5) return 'الجنوب الشرقي';
    if (d < 202.5) return 'الجنوب';
    if (d < 247.5) return 'الجنوب الغربي';
    if (d < 292.5) return 'الغرب';
    return 'الشمال الغربي';
  }

  static String formatTimeArabic(DateTime time) {
    final isPm = time.hour >= 12;
    final h12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final mm = time.minute.toString().padLeft(2, '0');
    return '$h12:$mm ${isPm ? 'م' : 'ص'}';
  }
}
