import 'package:flutter/widgets.dart';
import '../config/reciters_config.dart';
import '../models/reciter.dart';
import '../services/audio_repository.dart';
import '../services/bulk_download_service.dart';
import 'library_provider.dart';

class ReciterDownloadStats {
  final String reciterId;
  final Set<int> downloadedSurahs;
  final int totalBytes;

  const ReciterDownloadStats({
    required this.reciterId,
    this.downloadedSurahs = const {},
    this.totalBytes = 0,
  });

  int get downloadedCount => downloadedSurahs.length;
  bool get isComplete => downloadedCount >= 114;
  bool get isPartiallyDownloaded =>
      downloadedCount > 0 && downloadedCount < 114;
  double get fraction => (downloadedCount / 114.0).clamp(0.0, 1.0);
}

/// مزود إدارة التحميلات الكاملة (Offline Downloads Manager Provider):
/// يتابع إحصائيات كل قارئ (عدد السور المحمّلة والمساحة المستهلكة)،
/// ويدير عمليات تحميل المصحف كاملاً (بدء، إيقاف مؤقت، استئناف، إلغاء، حذف)،
/// ويزامن حالة السور الأوفلاين مع LibraryProvider تلقائياً.
class DownloadProvider extends ChangeNotifier {
  final AudioRepository _repository;
  final BulkDownloadService _bulkService;
  final LibraryProvider _library;

  final Map<String, ReciterDownloadStats> _statsByReciter = {};
  final Map<String, BulkDownloadState> _jobsByReciter = {};

  int? _availableDeviceBytes;
  bool _isRefreshing = false;

  DownloadProvider({
    required this._repository,
    required this._bulkService,
    required this._library,
  }) {
    // Defer filesystem scan of all 10 reciters until after the first UI frame renders
    WidgetsBinding.instance.addPostFrameCallback((_) {
      refreshAllStats();
    });
  }

  bool get isRefreshing => _isRefreshing;
  int? get availableDeviceBytes => _availableDeviceBytes;
  bool get hasAnyActiveDownload => _bulkService.hasAnyRunning;

  ReciterDownloadStats statsFor(String reciterId) =>
      _statsByReciter[reciterId] ?? ReciterDownloadStats(reciterId: reciterId);

  BulkDownloadState jobFor(String reciterId) {
    final stats = statsFor(reciterId);
    final job = _jobsByReciter[reciterId];
    if (job != null) {
      if (!job.isDownloading && !job.isPaused && !job.hasError) {
        return job.copyWith(
          completedCount: stats.downloadedCount,
          status: stats.isComplete
              ? BulkDownloadStatus.completed
              : BulkDownloadStatus.idle,
        );
      }
      return job;
    }
    return BulkDownloadState(
      reciterId: reciterId,
      completedCount: stats.downloadedCount,
      status: stats.isComplete
          ? BulkDownloadStatus.completed
          : BulkDownloadStatus.idle,
    );
  }

  bool isReciterComplete(String reciterId) => statsFor(reciterId).isComplete;

  Set<String> get completedReciterIds => _statsByReciter.entries
      .where((e) => e.value.isComplete)
      .map((e) => e.key)
      .toSet();

  int get totalDownloadedSurahsAcrossAll => _statsByReciter.values
      .fold<int>(0, (sum, s) => sum + s.downloadedCount);

  int get totalDownloadedBytesAcrossAll =>
      _statsByReciter.values.fold<int>(0, (sum, s) => sum + s.totalBytes);

  Future<void> refreshAllStats() async {
    _isRefreshing = true;
    notifyListeners();

    try {
      final freeBytes = await _repository.getAvailableDeviceStorageBytes();
      _availableDeviceBytes = freeBytes;

      await Future.wait(
        RecitersConfig.reciters.map(_refreshSingleReciterInternal),
      );
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }

  Future<void> refreshReciterStats(Reciter reciter) async {
    await _refreshSingleReciterInternal(reciter);
    _availableDeviceBytes = await _repository.getAvailableDeviceStorageBytes();
    notifyListeners();
  }

  Future<void> _refreshSingleReciterInternal(Reciter reciter) async {
    final surahs = await _repository.getDownloadedSurahNumbers(reciter);
    final bytes = await _repository.getDownloadedBytesForReciter(reciter);
    _statsByReciter[reciter.id] = ReciterDownloadStats(
      reciterId: reciter.id,
      downloadedSurahs: surahs,
      totalBytes: bytes,
    );
  }

  Future<void> startOrResumeFullDownload(Reciter reciter) async {
    await _bulkService.startOrResume(
      reciter,
      onStateChanged: (state) {
        _jobsByReciter[reciter.id] = state;
        notifyListeners();
      },
      onSurahCompleted: (_) async {
        await _refreshSingleReciterInternal(reciter);
        if (_library.selectedReciter.id == reciter.id) {
          await _library.refreshOfflineStatus();
        }
        notifyListeners();
      },
    );

    await refreshReciterStats(reciter);
    if (_library.selectedReciter.id == reciter.id) {
      await _library.refreshOfflineStatus();
    }
  }

  void pauseDownload(Reciter reciter) {
    _bulkService.pause(
      reciter,
      onStateChanged: (state) {
        _jobsByReciter[reciter.id] = state;
        notifyListeners();
      },
    );
  }

  void cancelDownload(Reciter reciter) {
    _bulkService.cancel(
      reciter,
      onStateChanged: (state) {
        _jobsByReciter[reciter.id] = state;
        notifyListeners();
      },
    );
  }

  Future<int> deleteAllForReciter(Reciter reciter) async {
    cancelDownload(reciter);
    final deleted = await _repository.deleteAllDownloadsForReciter(reciter);
    _bulkService.resetState(reciter.id);
    _jobsByReciter.remove(reciter.id);
    await refreshReciterStats(reciter);
    if (_library.selectedReciter.id == reciter.id) {
      await _library.refreshOfflineStatus();
    }
    return deleted;
  }
}
