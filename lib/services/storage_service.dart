import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/reciters_config.dart';
import '../models/khatmah_plan.dart';
import '../models/prayer_settings.dart';
import '../models/reading_position.dart';
import '../models/recent_play.dart';
import '../models/reminder_settings.dart';
import 'tafsir_service.dart';

/// خدمة التخزين المحلي الدائم باستخدام SharedPreferences:
/// تحفظ الوضع اللوني، القارئ المختار، آخر سورة ودقيقة توقف، المفضلة،
/// سجل الاستماع الأخير، ومسارات المجلدات المحلية.
class StorageService {
  static const _kDarkMode = 'is_dark_mode';
  static const _kSelectedReciterId = 'selected_reciter_id';
  static const _kLastSurahNumber = 'last_surah_number';
  static const _kLastReciterId = 'last_reciter_id';
  static const _kLastPositionMs = 'last_position_ms';
  static const _kLastDurationMs = 'last_duration_ms';
  static const _kFavorites = 'favorite_surahs';
  static const _kRecentPlays = 'recent_plays_v1';
  static const _kLocalFolders = 'local_folders_v1';
  static const _kQuranFontSize = 'quran_font_size_v1';
  static const _kLastReadingPosition = 'last_reading_position_v1';
  static const _kPerSurahReadingPositions = 'per_surah_reading_positions_v1';
  static const _kAyahBookmarks = 'ayah_bookmarks_v1';
  static const _kDismissedUpdateVersion = 'dismissed_update_version';
  static const _kAdhkarProgressDate = 'adhkar_progress_date_v1';
  static const _kAdhkarProgressMap = 'adhkar_progress_map_v1';
  static const _kAdhkarFontSize = 'adhkar_font_size_v1';
  static const _kAdhkarShowDiacritics = 'adhkar_show_diacritics_v1';
  static const _kTasbihTotalCount = 'tasbih_total_count_v1';
  static const _kUseUthmanicFont = 'quran_use_uthmanic_font_v1';
  static const _kPreferredTafsirId = 'preferred_tafsir_id_v1';
  static const _kKhatmahPlan = 'khatmah_plan_v1';
  static const _kReminderSettings = 'reminder_settings_v1';
  static const _kPrayerSettings = 'prayer_settings_v1';

  final SharedPreferences _prefs;

  StorageService(this._prefs);

  static Future<StorageService> init() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  // --- Theme ---
  bool get isDarkMode => _prefs.getBool(_kDarkMode) ?? false;

  Future<void> setDarkMode(bool value) => _prefs.setBool(_kDarkMode, value);

  // --- Selected Reciter ---
  String get selectedReciterId =>
      _prefs.getString(_kSelectedReciterId) ?? RecitersConfig.defaultReciter.id;

  Future<void> setSelectedReciterId(String reciterId) =>
      _prefs.setString(_kSelectedReciterId, reciterId);

  // --- Last Playback Resume State ---
  int? get lastSurahNumber => _prefs.getInt(_kLastSurahNumber);

  String? get lastReciterId => _prefs.getString(_kLastReciterId);

  int get lastPositionMs => _prefs.getInt(_kLastPositionMs) ?? 0;

  int get lastDurationMs => _prefs.getInt(_kLastDurationMs) ?? 0;

  Future<void> saveLastPlayback({
    required int surahNumber,
    required String reciterId,
    required int positionMs,
    required int durationMs,
  }) async {
    await Future.wait([
      _prefs.setInt(_kLastSurahNumber, surahNumber),
      _prefs.setString(_kLastReciterId, reciterId),
      _prefs.setInt(_kLastPositionMs, positionMs),
      _prefs.setInt(_kLastDurationMs, durationMs),
    ]);
  }

  // --- Favorites ---
  Set<int> get favoriteSurahNumbers {
    final list = _prefs.getStringList(_kFavorites) ?? const [];
    return list.map(int.tryParse).whereType<int>().toSet();
  }

  Future<void> saveFavorites(Set<int> favorites) {
    final encoded = favorites.map((n) => n.toString()).toList()..sort();
    return _prefs.setStringList(_kFavorites, encoded);
  }

  // --- Recently Played History ---
  List<RecentPlay> get recentPlays {
    final raw = _prefs.getString(_kRecentPlays);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(RecentPlay.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<RecentPlay>> upsertRecentPlay(RecentPlay entry) async {
    final list = recentPlays;
    list.removeWhere(
      (item) =>
          item.surahNumber == entry.surahNumber &&
          item.reciterId == entry.reciterId,
    );
    list.insert(0, entry);
    if (list.length > 30) {
      list.removeRange(30, list.length);
    }
    await _prefs.setString(
      _kRecentPlays,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
    return list;
  }

  Future<void> clearRecentPlays() => _prefs.remove(_kRecentPlays);

  // --- Local Audio Folders (per reciterId or '__global__') ---
  static const globalFolderKey = '__global__';

  Map<String, String> get localFolders {
    final raw = _prefs.getString(_kLocalFolders);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return {};
    }
  }

  Future<void> setLocalFolder(String key, String? path) async {
    final folders = localFolders;
    if (path == null || path.trim().isEmpty) {
      folders.remove(key);
    } else {
      folders[key] = path.trim();
    }
    await _prefs.setString(_kLocalFolders, jsonEncode(folders));
  }

  // --- Quran Reading Font Size ---
  static const double defaultQuranFontSize = 24.0;
  static const double minQuranFontSize = 18.0;
  static const double maxQuranFontSize = 38.0;

  double get quranFontSize {
    final stored = _prefs.getDouble(_kQuranFontSize) ?? defaultQuranFontSize;
    return stored.clamp(minQuranFontSize, maxQuranFontSize);
  }

  Future<void> setQuranFontSize(double size) => _prefs.setDouble(
        _kQuranFontSize,
        size.clamp(minQuranFontSize, maxQuranFontSize),
      );

  // --- Auto-Saved Reading Position (Global + Per-Surah) ---
  ReadingPosition? get lastReadingPosition {
    final raw = _prefs.getString(_kLastReadingPosition);
    if (raw == null || raw.isEmpty) return null;
    try {
      return ReadingPosition.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Map<int, ReadingPosition> get perSurahReadingPositions {
    final raw = _prefs.getString(_kPerSurahReadingPositions);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final result = <int, ReadingPosition>{};
      for (final entry in decoded.entries) {
        final surahNum = int.tryParse(entry.key);
        if (surahNum != null && entry.value is Map<String, dynamic>) {
          result[surahNum] =
              ReadingPosition.fromJson(entry.value as Map<String, dynamic>);
        }
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  Future<void> saveReadingPosition(ReadingPosition position) async {
    final map = perSurahReadingPositions;
    map[position.surahNumber] = position;
    final encodedMap = map.map((k, v) => MapEntry(k.toString(), v.toJson()));
    await Future.wait([
      _prefs.setString(_kLastReadingPosition, jsonEncode(position.toJson())),
      _prefs.setString(_kPerSurahReadingPositions, jsonEncode(encodedMap)),
    ]);
  }

  // --- Manual Ayah Bookmarks ---
  List<AyahBookmark> get ayahBookmarks {
    final raw = _prefs.getString(_kAyahBookmarks);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(AyahBookmark.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveAyahBookmarks(List<AyahBookmark> bookmarks) {
    return _prefs.setString(
      _kAyahBookmarks,
      jsonEncode(bookmarks.map((b) => b.toJson()).toList()),
    );
  }

  // --- Dismissed Auto-Update Version ---
  String? get dismissedUpdateVersion =>
      _prefs.getString(_kDismissedUpdateVersion);

  Future<void> setDismissedUpdateVersion(String? version) async {
    final cleaned = version?.trim();
    if (cleaned == null || cleaned.isEmpty) {
      await _prefs.remove(_kDismissedUpdateVersion);
    } else {
      await _prefs.setString(_kDismissedUpdateVersion, cleaned);
    }
  }

  // --- Daily Adhkar Progress & Electronic Tasbih ---
  static const double defaultAdhkarFontSize = 22.0;
  static const double minAdhkarFontSize = 17.0;
  static const double maxAdhkarFontSize = 34.0;

  static String formatDateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Returns saved Adhkar tap counts for [now]'s calendar day (`YYYY-MM-DD`).
  /// Automatically returns an empty map when the stored date belongs to a previous day.
  Map<String, int> getAdhkarProgress({DateTime? now}) {
    final todayKey = formatDateKey(now ?? DateTime.now());
    final savedDate = _prefs.getString(_kAdhkarProgressDate);
    if (savedDate != todayKey) return {};

    final raw = _prefs.getString(_kAdhkarProgressMap);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final result = <String, int>{};
      for (final entry in decoded.entries) {
        final count = entry.value is int
            ? entry.value as int
            : int.tryParse(entry.value.toString());
        if (count != null && count > 0) {
          result[entry.key] = count;
        }
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  Future<void> saveAdhkarProgress(
    Map<String, int> progress, {
    DateTime? now,
  }) async {
    final todayKey = formatDateKey(now ?? DateTime.now());
    final cleaned = <String, int>{};
    progress.forEach((key, value) {
      if (value > 0) cleaned[key] = value;
    });
    await Future.wait([
      _prefs.setString(_kAdhkarProgressDate, todayKey),
      _prefs.setString(_kAdhkarProgressMap, jsonEncode(cleaned)),
    ]);
  }

  double get adhkarFontSize {
    final stored = _prefs.getDouble(_kAdhkarFontSize) ?? defaultAdhkarFontSize;
    return stored.clamp(minAdhkarFontSize, maxAdhkarFontSize);
  }

  Future<void> setAdhkarFontSize(double size) => _prefs.setDouble(
        _kAdhkarFontSize,
        size.clamp(minAdhkarFontSize, maxAdhkarFontSize),
      );

  bool get showAdhkarDiacritics =>
      _prefs.getBool(_kAdhkarShowDiacritics) ?? true;

  Future<void> setShowAdhkarDiacritics(bool value) =>
      _prefs.setBool(_kAdhkarShowDiacritics, value);

  int get tasbihTotalCount => _prefs.getInt(_kTasbihTotalCount) ?? 0;

  Future<void> setTasbihTotalCount(int count) =>
      _prefs.setInt(_kTasbihTotalCount, count < 0 ? 0 : count);

  // --- Mushaf Font Style (Regular Amiri vs Uthmanic HAFS) ---
  bool get useUthmanicFont => _prefs.getBool(_kUseUthmanicFont) ?? false;

  Future<void> setUseUthmanicFont(bool value) =>
      _prefs.setBool(_kUseUthmanicFont, value);

  // --- Preferred Tafsir Edition (muyassar / saadi) ---
  String get preferredTafsirId {
    final stored = _prefs.getString(_kPreferredTafsirId);
    return TafsirEdition.byId(stored ?? TafsirEdition.muyassarId).id;
  }

  Future<void> setPreferredTafsirId(String id) =>
      _prefs.setString(_kPreferredTafsirId, TafsirEdition.byId(id).id);

  // --- Daily Khatmah Tracker Plan ---
  KhatmahPlan? get khatmahPlan {
    final raw = _prefs.getString(_kKhatmahPlan);
    if (raw == null || raw.isEmpty) return null;
    try {
      return KhatmahPlan.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveKhatmahPlan(KhatmahPlan? plan) async {
    if (plan == null) {
      await _prefs.remove(_kKhatmahPlan);
    } else {
      await _prefs.setString(_kKhatmahPlan, jsonEncode(plan.toJson()));
    }
  }

  // --- Gentle Offline Reminders Settings ---
  ReminderSettings get reminderSettings {
    final raw = _prefs.getString(_kReminderSettings);
    if (raw == null || raw.isEmpty) return ReminderSettings.defaults();
    try {
      return ReminderSettings.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return ReminderSettings.defaults();
    }
  }

  Future<void> saveReminderSettings(ReminderSettings settings) =>
      _prefs.setString(_kReminderSettings, jsonEncode(settings.toJson()));

  // --- Offline Prayer Times & Adhan Settings ---
  PrayerSettings get prayerSettings {
    final raw = _prefs.getString(_kPrayerSettings);
    if (raw == null || raw.isEmpty) return PrayerSettings.defaults();
    try {
      return PrayerSettings.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return PrayerSettings.defaults();
    }
  }

  Future<void> savePrayerSettings(PrayerSettings settings) =>
      _prefs.setString(_kPrayerSettings, jsonEncode(settings.toJson()));
}
