import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/reciters_config.dart';
import '../models/reading_position.dart';
import '../models/recent_play.dart';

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
}
