/// إعداد تذكير واحد من التذكيرات اللطيفة (أوفلاين).
class ReminderItemConfig {
  final String id;
  final String title;
  final String subtitle;
  final String target;
  final int hour;
  final int minute;
  final bool enabled;
  final bool isFridayOnly;

  const ReminderItemConfig({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.target,
    required this.hour,
    required this.minute,
    this.enabled = false,
    this.isFridayOnly = false,
  });

  ReminderItemConfig copyWith({
    int? hour,
    int? minute,
    bool? enabled,
  }) {
    return ReminderItemConfig(
      id: id,
      title: title,
      subtitle: subtitle,
      target: target,
      hour: (hour ?? this.hour).clamp(0, 23),
      minute: (minute ?? this.minute).clamp(0, 59),
      enabled: enabled ?? this.enabled,
      isFridayOnly: isFridayOnly,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'hour': hour,
        'minute': minute,
        'enabled': enabled,
      };

  String get formattedTimeArabic => formatTimeArabic(hour, minute);

  static String formatTimeArabic(int hour, int minute) {
    final isPm = hour >= 12;
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    final mm = minute.toString().padLeft(2, '0');
    return '$h12:$mm ${isPm ? 'م' : 'ص'}';
  }
}

/// إعدادات جميع التذكيرات اللطيفة ونمط الصوت (صوت هادئ / صامت).
class ReminderSettings {
  static const String idMorningAdhkar = 'morning_adhkar';
  static const String idEveningAdhkar = 'evening_adhkar';
  static const String idSurahKahf = 'surah_kahf';
  static const String idKhatmahWird = 'khatmah_wird';
  static const String idSalawatDhikr = 'salawat_dhikr';

  static const List<String> orderedIds = [
    idMorningAdhkar,
    idEveningAdhkar,
    idSurahKahf,
    idKhatmahWird,
    idSalawatDhikr,
  ];

  final bool useSound;
  final Map<String, ReminderItemConfig> items;

  const ReminderSettings({
    this.useSound = true,
    required this.items,
  });

  factory ReminderSettings.defaults() {
    return const ReminderSettings(
      useSound: true,
      items: {
        idMorningAdhkar: ReminderItemConfig(
          id: idMorningAdhkar,
          title: 'أذكار الصباح',
          subtitle: 'يومياً • بداية يومك بطمأنينة وذكر',
          target: 'adhkar_morning',
          hour: 7,
          minute: 0,
          enabled: false,
        ),
        idEveningAdhkar: ReminderItemConfig(
          id: idEveningAdhkar,
          title: 'أذكار المساء',
          subtitle: 'يومياً • تحصين المساء بالذكر والسكينة',
          target: 'adhkar_evening',
          hour: 17,
          minute: 0,
          enabled: false,
        ),
        idSurahKahf: ReminderItemConfig(
          id: idSurahKahf,
          title: 'سورة الكهف',
          subtitle: 'كل يوم جمعة • نورٌ ما بين الجمعتين',
          target: 'surah_kahf',
          hour: 10,
          minute: 0,
          enabled: false,
          isFridayOnly: true,
        ),
        idKhatmahWird: ReminderItemConfig(
          id: idKhatmahWird,
          title: 'ورد الختمة اليومي',
          subtitle: 'يومياً • تذكير هادئ بإتمام وردك من المصحف',
          target: 'khatmah',
          hour: 21,
          minute: 0,
          enabled: false,
        ),
        idSalawatDhikr: ReminderItemConfig(
          id: idSalawatDhikr,
          title: 'ذكر لطيف • الصلاة على النبي ﷺ',
          subtitle: 'يومياً • معطّل افتراضياً حتى تفعّله بنفسك',
          target: 'adhkar_tasbih',
          hour: 14,
          minute: 0,
          enabled: false,
        ),
      },
    );
  }

  List<ReminderItemConfig> get orderedItems =>
      orderedIds.map((id) => items[id]!).toList();

  int get enabledCount => items.values.where((i) => i.enabled).length;

  ReminderItemConfig itemById(String id) =>
      items[id] ?? ReminderSettings.defaults().items[id]!;

  ReminderSettings copyWithSound(bool value) =>
      ReminderSettings(useSound: value, items: items);

  ReminderSettings copyWithItem(ReminderItemConfig updated) {
    final next = Map<String, ReminderItemConfig>.from(items);
    next[updated.id] = updated;
    return ReminderSettings(useSound: useSound, items: next);
  }

  Map<String, dynamic> toJson() => {
        'useSound': useSound,
        'items': items.map((k, v) => MapEntry(k, v.toJson())),
      };

  factory ReminderSettings.fromJson(Map<String, dynamic> json) {
    final base = ReminderSettings.defaults();
    final merged = Map<String, ReminderItemConfig>.from(base.items);
    final rawItems = json['items'] as Map<String, dynamic>?;
    if (rawItems != null) {
      for (final entry in rawItems.entries) {
        final existing = merged[entry.key];
        if (existing != null && entry.value is Map<String, dynamic>) {
          final m = entry.value as Map<String, dynamic>;
          merged[entry.key] = existing.copyWith(
            hour: m['hour'] as int?,
            minute: m['minute'] as int?,
            enabled: m['enabled'] as bool?,
          );
        }
      }
    }
    return ReminderSettings(
      useSound: json['useSound'] as bool? ?? true,
      items: merged,
    );
  }

  /// يحسب بدقة الموعد القادم لتفعيل التذكير (يومياً أو كل يوم جمعة لسورة الكهف).
  static DateTime computeNextTriggerTime(
    ReminderItemConfig item, {
    required DateTime now,
  }) {
    var candidate = DateTime(
      now.year,
      now.month,
      now.day,
      item.hour.clamp(0, 23),
      item.minute.clamp(0, 59),
    );

    if (item.isFridayOnly) {
      var daysUntilFriday = (DateTime.friday - now.weekday + 7) % 7;
      candidate = candidate.add(Duration(days: daysUntilFriday));
      if (!candidate.isAfter(now)) {
        candidate = candidate.add(const Duration(days: 7));
      }
      return candidate;
    }

    if (!candidate.isAfter(now)) {
      candidate = candidate.add(const Duration(days: 1));
    }
    return candidate;
  }
}
