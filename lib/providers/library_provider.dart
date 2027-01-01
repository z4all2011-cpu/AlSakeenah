import 'package:flutter/foundation.dart';
import '../config/reciters_config.dart';
import '../data/surahs_data.dart';
import '../models/khatmah_plan.dart';
import '../models/prayer_settings.dart';
import '../models/reading_position.dart';
import '../models/recent_play.dart';
import '../models/reciter.dart';
import '../models/reminder_settings.dart';
import '../models/surah.dart';
import '../services/audio_repository.dart';
import '../services/prayer_times_service.dart';
import '../services/reminder_service.dart';
import '../services/storage_service.dart';
import '../services/tafsir_service.dart';

/// مزود حالة المكتبة: القارئ المختار، البحث، المفضلة، سجل الاستماع،
/// التحميل الأوفلاين، وإدارة المجلدات المحلية.
class LibraryProvider extends ChangeNotifier {
  final StorageService _storage;
  final AudioRepository _repository;

  Reciter _selectedReciter;
  String _searchQuery = '';
  Set<int> _favorites;
  List<RecentPlay> _recentPlays;
  Map<String, String> _localFolders;
  Set<int> _offlineAvailableSurahs = {};
  final Map<String, double> _downloadProgress = {};
  double _quranFontSize;
  ReadingPosition? _lastReadingPosition;
  Map<int, ReadingPosition> _perSurahReadingPositions;
  List<AyahBookmark> _ayahBookmarks;
  bool _useUthmanicFont;
  String _preferredTafsirId;
  KhatmahPlan? _khatmahPlan;
  ReminderSettings _reminderSettings;
  PrayerSettings _prayerSettings;

  LibraryProvider(this._storage, this._repository)
      : _selectedReciter = RecitersConfig.findById(_storage.selectedReciterId),
        _favorites = _storage.favoriteSurahNumbers,
        _recentPlays = _storage.recentPlays,
        _localFolders = _storage.localFolders,
        _quranFontSize = _storage.quranFontSize,
        _lastReadingPosition = _storage.lastReadingPosition,
        _perSurahReadingPositions = _storage.perSurahReadingPositions,
        _ayahBookmarks = _storage.ayahBookmarks,
        _useUthmanicFont = _storage.useUthmanicFont,
        _preferredTafsirId = _storage.preferredTafsirId,
        _khatmahPlan = _storage.khatmahPlan,
        _reminderSettings = _storage.reminderSettings,
        _prayerSettings = _storage.prayerSettings {
    refreshOfflineStatus();
  }

  Reciter get selectedReciter => _selectedReciter;
  String get searchQuery => _searchQuery;
  Set<int> get favoriteSurahNumbers => Set.unmodifiable(_favorites);
  List<RecentPlay> get recentPlays => List.unmodifiable(_recentPlays);
  Map<String, String> get localFolders => Map.unmodifiable(_localFolders);
  Set<int> get offlineAvailableSurahs =>
      Set.unmodifiable(_offlineAvailableSurahs);

  List<Surah> get filteredSurahs => SurahsData.search(_searchQuery);

  List<Surah> get favoriteSurahs {
    final matching = filteredSurahs;
    return matching.where((s) => _favorites.contains(s.number)).toList();
  }

  List<RecentPlay> get filteredRecentPlays {
    if (_searchQuery.trim().isEmpty) return _recentPlays;
    final matchedNumbers = filteredSurahs.map((s) => s.number).toSet();
    return _recentPlays
        .where((item) => matchedNumbers.contains(item.surahNumber))
        .toList();
  }

  bool isFavorite(int surahNumber) => _favorites.contains(surahNumber);

  bool isOfflineAvailable(int surahNumber) =>
      _offlineAvailableSurahs.contains(surahNumber);

  String _dlKey(String reciterId, int surahNumber) =>
      '${reciterId}_$surahNumber';

  double? getDownloadProgress(int surahNumber, {Reciter? reciter}) {
    final r = reciter ?? _selectedReciter;
    return _downloadProgress[_dlKey(r.id, surahNumber)];
  }

  bool isDownloading(int surahNumber, {Reciter? reciter}) =>
      getDownloadProgress(surahNumber, reciter: reciter) != null;

  Future<void> selectReciter(Reciter reciter) async {
    if (_selectedReciter.id == reciter.id) return;
    _selectedReciter = reciter;
    notifyListeners();
    await _storage.setSelectedReciterId(reciter.id);
    await refreshOfflineStatus();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  Future<void> toggleFavorite(int surahNumber) async {
    final updated = Set<int>.from(_favorites);
    if (updated.contains(surahNumber)) {
      updated.remove(surahNumber);
    } else {
      updated.add(surahNumber);
    }
    _favorites = updated;
    notifyListeners();
    await _storage.saveFavorites(_favorites);
  }

  Future<void> recordRecentPlay({
    required int surahNumber,
    required String reciterId,
    required int positionMs,
    required int durationMs,
  }) async {
    final entry = RecentPlay(
      surahNumber: surahNumber,
      reciterId: reciterId,
      positionMs: positionMs,
      durationMs: durationMs,
      playedAt: DateTime.now(),
    );
    _recentPlays = await _storage.upsertRecentPlay(entry);
    notifyListeners();
  }

  Future<void> clearRecentPlays() async {
    _recentPlays = [];
    notifyListeners();
    await _storage.clearRecentPlays();
  }

  Future<void> refreshOfflineStatus() async {
    final available = await _repository.getOfflineAvailableSurahs(
      _selectedReciter,
      SurahsData.allSurahs,
    );
    _offlineAvailableSurahs = available;
    notifyListeners();
  }

  Future<void> setLocalFolder(String key, String? path) async {
    await _storage.setLocalFolder(key, path);
    _localFolders = _storage.localFolders;
    notifyListeners();
    await refreshOfflineStatus();
  }

  Future<String?> downloadSurah(Surah surah, {Reciter? reciter}) async {
    final targetReciter = reciter ?? _selectedReciter;
    final key = _dlKey(targetReciter.id, surah.number);
    if (_downloadProgress.containsKey(key)) return null;

    _downloadProgress[key] = 0.0;
    notifyListeners();

    try {
      await _repository.downloadSurah(
        targetReciter,
        surah,
        onProgress: (progress) {
          _downloadProgress[key] = progress;
          notifyListeners();
        },
      );
      _downloadProgress.remove(key);
      await refreshOfflineStatus();
      return null;
    } catch (e) {
      _downloadProgress.remove(key);
      notifyListeners();
      return e.toString().replaceFirst('Exception: ', '');
    }
  }

  void cancelDownload(Surah surah, {Reciter? reciter}) {
    final targetReciter = reciter ?? _selectedReciter;
    _repository.cancelDownload(targetReciter, surah);
    _downloadProgress.remove(_dlKey(targetReciter.id, surah.number));
    notifyListeners();
  }

  Future<bool> deleteDownload(Surah surah, {Reciter? reciter}) async {
    final targetReciter = reciter ?? _selectedReciter;
    final deleted = await _repository.deleteDownloadedSurah(
      targetReciter,
      surah,
    );
    await refreshOfflineStatus();
    return deleted;
  }

  Future<int> getDownloadedBytes(Reciter reciter) =>
      _repository.getDownloadedBytesForReciter(reciter);

  // --- Quran Reader Font Size (persisted in SharedPreferences) ---
  double get quranFontSize => _quranFontSize;
  bool get canIncreaseFontSize =>
      _quranFontSize < StorageService.maxQuranFontSize;
  bool get canDecreaseFontSize =>
      _quranFontSize > StorageService.minQuranFontSize;

  Future<void> increaseQuranFontSize() async {
    final next = (_quranFontSize + 2.0).clamp(
      StorageService.minQuranFontSize,
      StorageService.maxQuranFontSize,
    );
    if (next == _quranFontSize) return;
    _quranFontSize = next;
    notifyListeners();
    await _storage.setQuranFontSize(_quranFontSize);
  }

  Future<void> decreaseQuranFontSize() async {
    final next = (_quranFontSize - 2.0).clamp(
      StorageService.minQuranFontSize,
      StorageService.maxQuranFontSize,
    );
    if (next == _quranFontSize) return;
    _quranFontSize = next;
    notifyListeners();
    await _storage.setQuranFontSize(_quranFontSize);
  }

  // --- Auto-Saved Reading Position & Manual Ayah Bookmarks ---
  ReadingPosition? get lastReadingPosition => _lastReadingPosition;

  ReadingPosition? getSavedPositionForSurah(int surahNumber) =>
      _perSurahReadingPositions[surahNumber];

  Future<void> saveReadingPosition(ReadingPosition position) async {
    final prev = _lastReadingPosition;
    final unchanged = prev != null &&
        prev.surahNumber == position.surahNumber &&
        prev.pageNumber == position.pageNumber &&
        prev.pageIndex == position.pageIndex &&
        prev.ayahNumber == position.ayahNumber;

    final activeKhatmah = _khatmahPlan;
    final khatmahNeedsUpdate =
        activeKhatmah != null && position.pageNumber > activeKhatmah.currentPage;

    if (unchanged && !khatmahNeedsUpdate) return;

    _lastReadingPosition = position;
    _perSurahReadingPositions = {
      ..._perSurahReadingPositions,
      position.surahNumber: position,
    };

    if (activeKhatmah != null) {
      _khatmahPlan = activeKhatmah.recordPageReached(position.pageNumber);
    }

    notifyListeners();
    await _storage.saveReadingPosition(position);
    if (_khatmahPlan != null) {
      await _storage.saveKhatmahPlan(_khatmahPlan);
    }
  }

  List<AyahBookmark> get ayahBookmarks => List.unmodifiable(_ayahBookmarks);

  bool isAyahBookmarked(int surahNumber, int ayahNumber) => _ayahBookmarks.any(
        (b) => b.surahNumber == surahNumber && b.ayahNumber == ayahNumber,
      );

  Set<int> bookmarkedAyahsInSurah(int surahNumber) => _ayahBookmarks
      .where((b) => b.surahNumber == surahNumber)
      .map((b) => b.ayahNumber)
      .toSet();

  /// Toggles a manual bookmark on ([surahNumber], [ayahNumber]).
  /// Returns true if added, false if removed.
  Future<bool> toggleAyahBookmark({
    required int surahNumber,
    required int pageNumber,
    required int ayahNumber,
    String excerpt = '',
  }) async {
    final updated = List<AyahBookmark>.from(_ayahBookmarks);
    final existingIdx = updated.indexWhere(
      (b) => b.surahNumber == surahNumber && b.ayahNumber == ayahNumber,
    );

    final bool added;
    if (existingIdx >= 0) {
      updated.removeAt(existingIdx);
      added = false;
    } else {
      final cleanExcerpt = excerpt.trim().length > 64
          ? '${excerpt.trim().substring(0, 64)}...'
          : excerpt.trim();
      updated.insert(
        0,
        AyahBookmark(
          surahNumber: surahNumber,
          pageNumber: pageNumber,
          ayahNumber: ayahNumber,
          excerpt: cleanExcerpt,
          createdAt: DateTime.now(),
        ),
      );
      added = true;
    }

    _ayahBookmarks = updated;
    notifyListeners();
    await _storage.saveAyahBookmarks(_ayahBookmarks);
    return added;
  }

  Future<void> removeAyahBookmark(int surahNumber, int ayahNumber) async {
    final updated = List<AyahBookmark>.from(_ayahBookmarks)
      ..removeWhere(
        (b) => b.surahNumber == surahNumber && b.ayahNumber == ayahNumber,
      );
    _ayahBookmarks = updated;
    notifyListeners();
    await _storage.saveAyahBookmarks(_ayahBookmarks);
  }

  // --- Dismissed Auto-Update Version ---
  String? get dismissedUpdateVersion => _storage.dismissedUpdateVersion;

  Future<void> dismissUpdateVersion(String? version) =>
      _storage.setDismissedUpdateVersion(version);

  // --- Daily Adhkar Progress & Electronic Tasbih ---
  Map<String, int> getAdhkarProgressToday({DateTime? now}) =>
      _storage.getAdhkarProgress(now: now);

  Future<void> saveAdhkarProgressToday(
    Map<String, int> progress, {
    DateTime? now,
  }) async {
    await _storage.saveAdhkarProgress(progress, now: now);
    notifyListeners();
  }

  double get adhkarFontSize => _storage.adhkarFontSize;
  bool get canIncreaseAdhkarFontSize =>
      adhkarFontSize < StorageService.maxAdhkarFontSize;
  bool get canDecreaseAdhkarFontSize =>
      adhkarFontSize > StorageService.minAdhkarFontSize;

  Future<void> setAdhkarFontSize(double size) async {
    await _storage.setAdhkarFontSize(size);
    notifyListeners();
  }

  bool get showAdhkarDiacritics => _storage.showAdhkarDiacritics;

  Future<void> setShowAdhkarDiacritics(bool value) async {
    await _storage.setShowAdhkarDiacritics(value);
    notifyListeners();
  }

  Future<void> toggleAdhkarDiacritics() =>
      setShowAdhkarDiacritics(!showAdhkarDiacritics);

  int get tasbihTotalCount => _storage.tasbihTotalCount;

  Future<void> setTasbihTotalCount(int count) async {
    await _storage.setTasbihTotalCount(count);
    notifyListeners();
  }

  // --- Mushaf Font Style (Regular Amiri vs Uthmanic HAFS) ---
  bool get useUthmanicFont => _useUthmanicFont;

  Future<void> setUseUthmanicFont(bool value) async {
    if (_useUthmanicFont == value) return;
    _useUthmanicFont = value;
    notifyListeners();
    await _storage.setUseUthmanicFont(value);
  }

  Future<void> toggleUthmanicFont() => setUseUthmanicFont(!_useUthmanicFont);

  // --- Preferred Tafsir Edition (muyassar / saadi) ---
  String get preferredTafsirId => _preferredTafsirId;

  Future<void> setPreferredTafsirId(String id) async {
    final normalized = TafsirEdition.byId(id).id;
    if (_preferredTafsirId == normalized) return;
    _preferredTafsirId = normalized;
    notifyListeners();
    await _storage.setPreferredTafsirId(normalized);
  }

  // --- Daily Khatmah Tracker ---
  KhatmahPlan? get khatmahPlan => _khatmahPlan;

  Future<void> startOrUpdateKhatmah({
    required int targetDays,
    int? initialPage,
    DateTime? now,
  }) async {
    final startPage = initialPage ??
        _khatmahPlan?.currentPage ??
        _lastReadingPosition?.pageNumber ??
        0;
    final existing = _khatmahPlan;
    if (existing != null && initialPage == null) {
      _khatmahPlan = existing.copyWith(targetDays: targetDays);
    } else {
      _khatmahPlan = KhatmahPlan.create(
        targetDays: targetDays,
        initialPage: startPage,
        now: now,
      );
    }
    notifyListeners();
    await _storage.saveKhatmahPlan(_khatmahPlan);
  }

  Future<void> setKhatmahCurrentPage(int page, {DateTime? now}) async {
    final plan = _khatmahPlan;
    if (plan == null) return;
    final clamped = page.clamp(0, KhatmahPlan.totalMushafPages);
    if (clamped > plan.currentPage) {
      _khatmahPlan = plan.recordPageReached(clamped, now: now);
    } else {
      _khatmahPlan = plan.copyWith(currentPage: clamped);
    }
    notifyListeners();
    await _storage.saveKhatmahPlan(_khatmahPlan);
  }

  Future<void> clearKhatmah() async {
    _khatmahPlan = null;
    notifyListeners();
    await _storage.saveKhatmahPlan(null);
  }

  // --- Gentle Offline Reminders ---
  ReminderSettings get reminderSettings => _reminderSettings;

  Future<void> setReminderSoundMode(bool useSound) async {
    if (_reminderSettings.useSound == useSound) return;
    _reminderSettings = _reminderSettings.copyWithSound(useSound);
    notifyListeners();
    await _storage.saveReminderSettings(_reminderSettings);
    await ReminderService.setSoundMode(useSound);
  }

  Future<void> updateReminderItem(ReminderItemConfig updated) async {
    _reminderSettings = _reminderSettings.copyWithItem(updated);
    notifyListeners();
    await _storage.saveReminderSettings(_reminderSettings);
    await ReminderService.setSoundMode(_reminderSettings.useSound);
    await ReminderService.scheduleReminder(updated);
  }

  // --- Offline Prayer Times & Adhan Settings ---
  PrayerSettings get prayerSettings => _prayerSettings;

  Future<void> updatePrayerSettings(PrayerSettings updated) async {
    _prayerSettings = updated;
    notifyListeners();
    await _storage.savePrayerSettings(_prayerSettings);
    await syncNativePrayerAlarms();
  }

  Future<void> syncNativePrayerAlarms() async {
    final now = DateTime.now();
    final today = PrayerTimesService.calculateForDate(now, _prayerSettings);
    final tomorrow = PrayerTimesService.calculateForDate(
      now.add(const Duration(days: 1)),
      _prayerSettings,
    );

    for (final (type, todayTime) in today.obligatoryPrayers) {
      final enabled = _prayerSettings.isAlertEnabled(type);
      final targetTime =
          todayTime.isAfter(now) ? todayTime : tomorrow.timeFor(type);
      await ReminderService.schedulePrayerAlarm(
        prayerId: type.id,
        enabled: enabled,
        hour: targetTime.hour,
        minute: targetTime.minute,
        useSound: _prayerSettings.useSound,
      );
    }

    await ReminderService.syncOngoingPrayerNotification(_prayerSettings);
  }
}
