/// الصلوات الخمس + الشروق.
enum PrayerType {
  fajr,
  sunrise,
  dhuhr,
  asr,
  maghrib,
  isha,
}

extension PrayerTypeX on PrayerType {
  String get id {
    switch (this) {
      case PrayerType.fajr:
        return 'fajr';
      case PrayerType.sunrise:
        return 'sunrise';
      case PrayerType.dhuhr:
        return 'dhuhr';
      case PrayerType.asr:
        return 'asr';
      case PrayerType.maghrib:
        return 'maghrib';
      case PrayerType.isha:
        return 'isha';
    }
  }

  String get arabicName {
    switch (this) {
      case PrayerType.fajr:
        return 'الفجر';
      case PrayerType.sunrise:
        return 'الشروق';
      case PrayerType.dhuhr:
        return 'الظهر';
      case PrayerType.asr:
        return 'العصر';
      case PrayerType.maghrib:
        return 'المغرب';
      case PrayerType.isha:
        return 'العشاء';
    }
  }

  String get fullArabicTitle {
    switch (this) {
      case PrayerType.fajr:
        return 'صلاة الفجر';
      case PrayerType.sunrise:
        return 'شروق الشمس';
      case PrayerType.dhuhr:
        return 'صلاة الظهر';
      case PrayerType.asr:
        return 'صلاة العصر';
      case PrayerType.maghrib:
        return 'صلاة المغرب';
      case PrayerType.isha:
        return 'صلاة العشاء';
    }
  }

  bool get isObligatory => this != PrayerType.sunrise;
}

/// طرق حساب مواقيت الصلاة المعتمدة فلكياً.
enum PrayerCalculationMethod {
  egyptian,
  ummAlQura,
  mwl,
  karachi,
  isna,
}

extension PrayerCalculationMethodX on PrayerCalculationMethod {
  String get arabicName {
    switch (this) {
      case PrayerCalculationMethod.egyptian:
        return 'الهيئة المصرية العامة للمساحة';
      case PrayerCalculationMethod.ummAlQura:
        return 'أم القرى (مكة المكرمة)';
      case PrayerCalculationMethod.mwl:
        return 'رابطة العالم الإسلامي';
      case PrayerCalculationMethod.karachi:
        return 'جامعة العلوم الإسلامية بكراتشي';
      case PrayerCalculationMethod.isna:
        return 'الجمعية الإسلامية لأمريكا الشمالية';
    }
  }

  double get fajrAngle {
    switch (this) {
      case PrayerCalculationMethod.egyptian:
        return 19.5;
      case PrayerCalculationMethod.ummAlQura:
        return 18.5;
      case PrayerCalculationMethod.mwl:
        return 18.0;
      case PrayerCalculationMethod.karachi:
        return 18.0;
      case PrayerCalculationMethod.isna:
        return 15.0;
    }
  }

  /// زاوية العشاء (أو null عند استخدام دقائق ثابتة بعد المغرب مثل أم القرى).
  double? get ishaAngle {
    switch (this) {
      case PrayerCalculationMethod.egyptian:
        return 17.5;
      case PrayerCalculationMethod.ummAlQura:
        return null;
      case PrayerCalculationMethod.mwl:
        return 17.0;
      case PrayerCalculationMethod.karachi:
        return 18.0;
      case PrayerCalculationMethod.isna:
        return 15.0;
    }
  }

  /// دقائق ثابتة بعد المغرب للعشاء (أم القرى = 90 دقيقة).
  int get ishaIntervalMinutes =>
      this == PrayerCalculationMethod.ummAlQura ? 90 : 0;
}

/// مذهب حساب وقت صلاة العصر.
enum AsrMadhab {
  shafii, // الجمهور (مثل الظل)
  hanafi, // الحنفي (مثلا الظل)
}

extension AsrMadhabX on AsrMadhab {
  String get arabicName => this == AsrMadhab.hanafi
      ? 'المذهب الحنفي (مثلا الظل)'
      : 'الجمهور — الشافعي والمالكي والحنبلي';

  int get shadowFactor => this == AsrMadhab.hanafi ? 2 : 1;
}

/// مدينة مدمجة أوفلاين بإحداثياتها الفلكية الدقيقة وفرق التوقيت القياسي.
class PrayerCity {
  final String id;
  final String arabicName;
  final String countryArabic;
  final double latitude;
  final double longitude;
  final double utcOffsetHours;
  final PrayerCalculationMethod recommendedMethod;

  const PrayerCity({
    required this.id,
    required this.arabicName,
    required this.countryArabic,
    required this.latitude,
    required this.longitude,
    required this.utcOffsetHours,
    required this.recommendedMethod,
  });

  String get displayLabel => '$arabicName، $countryArabic';

  Map<String, dynamic> toJson() => {
        'id': id,
        'arabicName': arabicName,
        'countryArabic': countryArabic,
        'latitude': latitude,
        'longitude': longitude,
        'utcOffsetHours': utcOffsetHours,
        'recommendedMethod': recommendedMethod.name,
      };

  factory PrayerCity.fromJson(Map<String, dynamic> json) {
    final methodName = json['recommendedMethod'] as String? ?? 'egyptian';
    final method = PrayerCalculationMethod.values.firstWhere(
      (m) => m.name == methodName,
      orElse: () => PrayerCalculationMethod.egyptian,
    );
    return PrayerCity(
      id: json['id'] as String? ?? 'cairo',
      arabicName: json['arabicName'] as String? ?? 'القاهرة',
      countryArabic: json['countryArabic'] as String? ?? 'مصر',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 30.0444,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 31.2357,
      utcOffsetHours: (json['utcOffsetHours'] as num?)?.toDouble() ?? 2.0,
      recommendedMethod: method,
    );
  }
}

/// قاعدة بيانات مدن مدمجة 100% أوفلاين لتشغيل المواقيت والقبلة بدون إنترنت أو GPS.
class PrayerCitiesData {
  PrayerCitiesData._();

  static const PrayerCity defaultCity = PrayerCity(
    id: 'cairo',
    arabicName: 'القاهرة',
    countryArabic: 'مصر',
    latitude: 30.0444,
    longitude: 31.2357,
    utcOffsetHours: 2.0,
    recommendedMethod: PrayerCalculationMethod.egyptian,
  );

  static const List<PrayerCity> cities = [
    defaultCity,
    PrayerCity(
      id: 'alexandria',
      arabicName: 'الإسكندرية',
      countryArabic: 'مصر',
      latitude: 31.2001,
      longitude: 29.9187,
      utcOffsetHours: 2.0,
      recommendedMethod: PrayerCalculationMethod.egyptian,
    ),
    PrayerCity(
      id: 'giza',
      arabicName: 'الجيزة',
      countryArabic: 'مصر',
      latitude: 30.0131,
      longitude: 31.2089,
      utcOffsetHours: 2.0,
      recommendedMethod: PrayerCalculationMethod.egyptian,
    ),
    PrayerCity(
      id: 'mansoura',
      arabicName: 'المنصورة',
      countryArabic: 'مصر',
      latitude: 31.0409,
      longitude: 31.3785,
      utcOffsetHours: 2.0,
      recommendedMethod: PrayerCalculationMethod.egyptian,
    ),
    PrayerCity(
      id: 'aswan',
      arabicName: 'أسوان',
      countryArabic: 'مصر',
      latitude: 24.0889,
      longitude: 32.8998,
      utcOffsetHours: 2.0,
      recommendedMethod: PrayerCalculationMethod.egyptian,
    ),
    PrayerCity(
      id: 'makkah',
      arabicName: 'مكة المكرمة',
      countryArabic: 'السعودية',
      latitude: 21.4225,
      longitude: 39.8262,
      utcOffsetHours: 3.0,
      recommendedMethod: PrayerCalculationMethod.ummAlQura,
    ),
    PrayerCity(
      id: 'madinah',
      arabicName: 'المدينة المنورة',
      countryArabic: 'السعودية',
      latitude: 24.4672,
      longitude: 39.6111,
      utcOffsetHours: 3.0,
      recommendedMethod: PrayerCalculationMethod.ummAlQura,
    ),
    PrayerCity(
      id: 'riyadh',
      arabicName: 'الرياض',
      countryArabic: 'السعودية',
      latitude: 24.7136,
      longitude: 46.6753,
      utcOffsetHours: 3.0,
      recommendedMethod: PrayerCalculationMethod.ummAlQura,
    ),
    PrayerCity(
      id: 'jeddah',
      arabicName: 'جدة',
      countryArabic: 'السعودية',
      latitude: 21.5433,
      longitude: 39.1728,
      utcOffsetHours: 3.0,
      recommendedMethod: PrayerCalculationMethod.ummAlQura,
    ),
    PrayerCity(
      id: 'dammam',
      arabicName: 'الدمام',
      countryArabic: 'السعودية',
      latitude: 26.4207,
      longitude: 50.0888,
      utcOffsetHours: 3.0,
      recommendedMethod: PrayerCalculationMethod.ummAlQura,
    ),
    PrayerCity(
      id: 'gaza',
      arabicName: 'غزة',
      countryArabic: 'فلسطين',
      latitude: 31.5017,
      longitude: 34.4668,
      utcOffsetHours: 2.0,
      recommendedMethod: PrayerCalculationMethod.egyptian,
    ),
    PrayerCity(
      id: 'jerusalem',
      arabicName: 'القدس',
      countryArabic: 'فلسطين',
      latitude: 31.7683,
      longitude: 35.2137,
      utcOffsetHours: 2.0,
      recommendedMethod: PrayerCalculationMethod.egyptian,
    ),
    PrayerCity(
      id: 'amman',
      arabicName: 'عمّان',
      countryArabic: 'الأردن',
      latitude: 31.9539,
      longitude: 35.9106,
      utcOffsetHours: 3.0,
      recommendedMethod: PrayerCalculationMethod.egyptian,
    ),
    PrayerCity(
      id: 'dubai',
      arabicName: 'دبي',
      countryArabic: 'الإمارات',
      latitude: 25.2048,
      longitude: 55.2708,
      utcOffsetHours: 4.0,
      recommendedMethod: PrayerCalculationMethod.ummAlQura,
    ),
    PrayerCity(
      id: 'abudhabi',
      arabicName: 'أبوظبي',
      countryArabic: 'الإمارات',
      latitude: 24.4539,
      longitude: 54.3773,
      utcOffsetHours: 4.0,
      recommendedMethod: PrayerCalculationMethod.ummAlQura,
    ),
    PrayerCity(
      id: 'kuwait',
      arabicName: 'مدينة الكويت',
      countryArabic: 'الكويت',
      latitude: 29.3759,
      longitude: 47.9774,
      utcOffsetHours: 3.0,
      recommendedMethod: PrayerCalculationMethod.ummAlQura,
    ),
    PrayerCity(
      id: 'doha',
      arabicName: 'الدوحة',
      countryArabic: 'قطر',
      latitude: 25.2854,
      longitude: 51.5310,
      utcOffsetHours: 3.0,
      recommendedMethod: PrayerCalculationMethod.ummAlQura,
    ),
    PrayerCity(
      id: 'manama',
      arabicName: 'المنامة',
      countryArabic: 'البحرين',
      latitude: 26.2285,
      longitude: 50.5860,
      utcOffsetHours: 3.0,
      recommendedMethod: PrayerCalculationMethod.ummAlQura,
    ),
    PrayerCity(
      id: 'muscat',
      arabicName: 'مسقط',
      countryArabic: 'عُمان',
      latitude: 23.5880,
      longitude: 58.3829,
      utcOffsetHours: 4.0,
      recommendedMethod: PrayerCalculationMethod.ummAlQura,
    ),
    PrayerCity(
      id: 'khartoum',
      arabicName: 'الخرطوم',
      countryArabic: 'السودان',
      latitude: 15.5007,
      longitude: 32.5599,
      utcOffsetHours: 2.0,
      recommendedMethod: PrayerCalculationMethod.egyptian,
    ),
    PrayerCity(
      id: 'baghdad',
      arabicName: 'بغداد',
      countryArabic: 'العراق',
      latitude: 33.3152,
      longitude: 44.3661,
      utcOffsetHours: 3.0,
      recommendedMethod: PrayerCalculationMethod.egyptian,
    ),
    PrayerCity(
      id: 'damascus',
      arabicName: 'دمشق',
      countryArabic: 'سوريا',
      latitude: 33.5138,
      longitude: 36.2765,
      utcOffsetHours: 3.0,
      recommendedMethod: PrayerCalculationMethod.egyptian,
    ),
    PrayerCity(
      id: 'beirut',
      arabicName: 'بيروت',
      countryArabic: 'لبنان',
      latitude: 33.8938,
      longitude: 35.5018,
      utcOffsetHours: 2.0,
      recommendedMethod: PrayerCalculationMethod.egyptian,
    ),
    PrayerCity(
      id: 'sanaa',
      arabicName: 'صنعاء',
      countryArabic: 'اليمن',
      latitude: 15.3694,
      longitude: 44.1910,
      utcOffsetHours: 3.0,
      recommendedMethod: PrayerCalculationMethod.ummAlQura,
    ),
    PrayerCity(
      id: 'tripoli',
      arabicName: 'طرابلس',
      countryArabic: 'ليبيا',
      latitude: 32.8872,
      longitude: 13.1913,
      utcOffsetHours: 2.0,
      recommendedMethod: PrayerCalculationMethod.egyptian,
    ),
    PrayerCity(
      id: 'tunis',
      arabicName: 'تونس',
      countryArabic: 'تونس',
      latitude: 36.8065,
      longitude: 10.1815,
      utcOffsetHours: 1.0,
      recommendedMethod: PrayerCalculationMethod.mwl,
    ),
    PrayerCity(
      id: 'algiers',
      arabicName: 'الجزائر',
      countryArabic: 'الجزائر',
      latitude: 36.7538,
      longitude: 3.0588,
      utcOffsetHours: 1.0,
      recommendedMethod: PrayerCalculationMethod.mwl,
    ),
    PrayerCity(
      id: 'rabat',
      arabicName: 'الرباط',
      countryArabic: 'المغرب',
      latitude: 34.0209,
      longitude: -6.8416,
      utcOffsetHours: 1.0,
      recommendedMethod: PrayerCalculationMethod.mwl,
    ),
    PrayerCity(
      id: 'casablanca',
      arabicName: 'الدار البيضاء',
      countryArabic: 'المغرب',
      latitude: 33.5731,
      longitude: -7.5898,
      utcOffsetHours: 1.0,
      recommendedMethod: PrayerCalculationMethod.mwl,
    ),
    PrayerCity(
      id: 'istanbul',
      arabicName: 'إسطنبول',
      countryArabic: 'تركيا',
      latitude: 41.0082,
      longitude: 28.9784,
      utcOffsetHours: 3.0,
      recommendedMethod: PrayerCalculationMethod.mwl,
    ),
    PrayerCity(
      id: 'kuala_lumpur',
      arabicName: 'كوالالمبور',
      countryArabic: 'ماليزيا',
      latitude: 3.1390,
      longitude: 101.6869,
      utcOffsetHours: 8.0,
      recommendedMethod: PrayerCalculationMethod.mwl,
    ),
    PrayerCity(
      id: 'jakarta',
      arabicName: 'جاكرتا',
      countryArabic: 'إندونيسيا',
      latitude: -6.2088,
      longitude: 106.8456,
      utcOffsetHours: 7.0,
      recommendedMethod: PrayerCalculationMethod.mwl,
    ),
    PrayerCity(
      id: 'london',
      arabicName: 'لندن',
      countryArabic: 'بريطانيا',
      latitude: 51.5072,
      longitude: -0.1276,
      utcOffsetHours: 0.0,
      recommendedMethod: PrayerCalculationMethod.mwl,
    ),
    PrayerCity(
      id: 'paris',
      arabicName: 'باريس',
      countryArabic: 'فرنسا',
      latitude: 48.8566,
      longitude: 2.3522,
      utcOffsetHours: 1.0,
      recommendedMethod: PrayerCalculationMethod.mwl,
    ),
    PrayerCity(
      id: 'berlin',
      arabicName: 'برلين',
      countryArabic: 'ألمانيا',
      latitude: 52.5200,
      longitude: 13.4050,
      utcOffsetHours: 1.0,
      recommendedMethod: PrayerCalculationMethod.mwl,
    ),
    PrayerCity(
      id: 'new_york',
      arabicName: 'نيويورك',
      countryArabic: 'أمريكا',
      latitude: 40.7128,
      longitude: -74.0060,
      utcOffsetHours: -5.0,
      recommendedMethod: PrayerCalculationMethod.isna,
    ),
  ];

  static PrayerCity findById(String? id) {
    if (id == null) return defaultCity;
    for (final c in cities) {
      if (c.id == id) return c;
    }
    return defaultCity;
  }

  static List<PrayerCity> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return cities;
    return cities
        .where(
          (c) =>
              c.arabicName.contains(q) ||
              c.countryArabic.contains(q) ||
              c.id.contains(q),
        )
        .toList();
  }
}

/// إعدادات مواقيت الصلاة والأذان المحفوظة محلياً.
class PrayerSettings {
  final PrayerCity city;
  final PrayerCalculationMethod method;
  final AsrMadhab madhab;

  /// تفعيل/إيقاف التنبيه لكل صلاة من الصلوات الخمس.
  final Map<String, bool> prayerAlertsEnabled;

  /// true = تنبيه بصوت هادئ/أذان، false = إشعار صامت.
  final bool useSound;

  /// تعديل التاريخ الهجري لمطابقة رؤية الهلال (`-2` إلى `+2` يوم).
  final int hijriDayOffset;

  /// إظهار شريط إشعار ثابت صامت بالعدّ التنازلي للصلاة القادمة والتاريخ الهجري.
  final bool ongoingPrayerNotificationEnabled;

  const PrayerSettings({
    required this.city,
    required this.method,
    this.madhab = AsrMadhab.shafii,
    required this.prayerAlertsEnabled,
    this.useSound = true,
    this.hijriDayOffset = 0,
    this.ongoingPrayerNotificationEnabled = false,
  });

  factory PrayerSettings.defaults() {
    return const PrayerSettings(
      city: PrayerCitiesData.defaultCity,
      method: PrayerCalculationMethod.egyptian,
      madhab: AsrMadhab.shafii,
      prayerAlertsEnabled: {
        'fajr': false,
        'dhuhr': false,
        'asr': false,
        'maghrib': false,
        'isha': false,
      },
      useSound: true,
      hijriDayOffset: 0,
      ongoingPrayerNotificationEnabled: false,
    );
  }

  bool isAlertEnabled(PrayerType type) =>
      prayerAlertsEnabled[type.id] ?? false;

  int get enabledAlertsCount =>
      prayerAlertsEnabled.values.where((v) => v).length;

  PrayerSettings copyWith({
    PrayerCity? city,
    PrayerCalculationMethod? method,
    AsrMadhab? madhab,
    Map<String, bool>? prayerAlertsEnabled,
    bool? useSound,
    int? hijriDayOffset,
    bool? ongoingPrayerNotificationEnabled,
  }) {
    return PrayerSettings(
      city: city ?? this.city,
      method: method ?? this.method,
      madhab: madhab ?? this.madhab,
      prayerAlertsEnabled: prayerAlertsEnabled ?? this.prayerAlertsEnabled,
      useSound: useSound ?? this.useSound,
      hijriDayOffset: (hijriDayOffset ?? this.hijriDayOffset).clamp(-2, 2),
      ongoingPrayerNotificationEnabled: ongoingPrayerNotificationEnabled ??
          this.ongoingPrayerNotificationEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'city': city.toJson(),
        'method': method.name,
        'madhab': madhab.name,
        'prayerAlertsEnabled': prayerAlertsEnabled,
        'useSound': useSound,
        'hijriDayOffset': hijriDayOffset,
        'ongoingPrayerNotificationEnabled': ongoingPrayerNotificationEnabled,
      };

  factory PrayerSettings.fromJson(Map<String, dynamic> json) {
    final defaults = PrayerSettings.defaults();
    final cityMap = json['city'] as Map<String, dynamic>?;
    final city = cityMap != null ? PrayerCity.fromJson(cityMap) : defaults.city;

    final methodName = json['method'] as String? ?? city.recommendedMethod.name;
    final method = PrayerCalculationMethod.values.firstWhere(
      (m) => m.name == methodName,
      orElse: () => city.recommendedMethod,
    );

    final madhabName = json['madhab'] as String? ?? 'shafii';
    final madhab = AsrMadhab.values.firstWhere(
      (m) => m.name == madhabName,
      orElse: () => AsrMadhab.shafii,
    );

    final alerts = Map<String, bool>.from(defaults.prayerAlertsEnabled);
    final rawAlerts = json['prayerAlertsEnabled'] as Map<String, dynamic>?;
    if (rawAlerts != null) {
      for (final entry in rawAlerts.entries) {
        if (alerts.containsKey(entry.key) && entry.value is bool) {
          alerts[entry.key] = entry.value as bool;
        }
      }
    }

    final rawOffset = (json['hijriDayOffset'] as num?)?.toInt() ?? 0;

    return PrayerSettings(
      city: city,
      method: method,
      madhab: madhab,
      prayerAlertsEnabled: alerts,
      useSound: json['useSound'] as bool? ?? true,
      hijriDayOffset: rawOffset.clamp(-2, 2),
      ongoingPrayerNotificationEnabled:
          json['ongoingPrayerNotificationEnabled'] as bool? ?? false,
    );
  }
}
