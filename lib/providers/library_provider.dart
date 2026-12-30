import 'package:flutter/foundation.dart';
import '../config/reciters_config.dart';
import '../data/surahs_data.dart';
import '../models/recent_play.dart';
import '../models/reciter.dart';
import '../models/surah.dart';
import '../services/audio_repository.dart';
import '../services/storage_service.dart';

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

  LibraryProvider(this._storage, this._repository)
      : _selectedReciter = RecitersConfig.findById(_storage.selectedReciterId),
        _favorites = _storage.favoriteSurahNumbers,
        _recentPlays = _storage.recentPlays,
        _localFolders = _storage.localFolders,
        _quranFontSize = _storage.quranFontSize {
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
}
