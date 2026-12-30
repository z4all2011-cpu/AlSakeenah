import 'dart:async';
import 'dart:io';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../data/surahs_data.dart';
import '../models/reciter.dart';
import '../models/surah.dart';
import 'audio_repository.dart';

enum BulkDownloadStatus {
  idle,
  downloading,
  paused,
  completed,
  error,
}

class BulkDownloadState {
  final String reciterId;
  final BulkDownloadStatus status;
  final int completedCount;
  final int totalCount;
  final int? currentSurahNumber;
  final String? currentSurahName;
  final double currentSurahProgress;
  final String? errorMessage;

  const BulkDownloadState({
    required this.reciterId,
    this.status = BulkDownloadStatus.idle,
    this.completedCount = 0,
    this.totalCount = 114,
    this.currentSurahNumber,
    this.currentSurahName,
    this.currentSurahProgress = 0.0,
    this.errorMessage,
  });

  bool get isDownloading => status == BulkDownloadStatus.downloading;
  bool get isPaused => status == BulkDownloadStatus.paused;
  bool get isCompleted =>
      status == BulkDownloadStatus.completed || completedCount >= totalCount;
  bool get hasError => status == BulkDownloadStatus.error;

  double get overallProgress {
    if (totalCount <= 0) return 0.0;
    if (completedCount >= totalCount) return 1.0;
    final partial = isDownloading ? currentSurahProgress : 0.0;
    return ((completedCount + partial) / totalCount).clamp(0.0, 1.0);
  }

  int get overallPercent => (overallProgress * 100).round();

  BulkDownloadState copyWith({
    BulkDownloadStatus? status,
    int? completedCount,
    int? totalCount,
    int? currentSurahNumber,
    String? currentSurahName,
    double? currentSurahProgress,
    String? errorMessage,
    bool clearCurrentSurah = false,
    bool clearError = false,
  }) {
    return BulkDownloadState(
      reciterId: reciterId,
      status: status ?? this.status,
      completedCount: completedCount ?? this.completedCount,
      totalCount: totalCount ?? this.totalCount,
      currentSurahNumber: clearCurrentSurah
          ? null
          : (currentSurahNumber ?? this.currentSurahNumber),
      currentSurahName: clearCurrentSurah
          ? null
          : (currentSurahName ?? this.currentSurahName),
      currentSurahProgress: clearCurrentSurah
          ? 0.0
          : (currentSurahProgress ?? this.currentSurahProgress),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

typedef WakelockToggler = Future<void> Function(bool enable);

/// خدمة التحميل الذكي للمصحف كاملاً (Batch Download Manager):
/// - تحمّل السور الـ 114 بالتسلسل (سورة تلو الأخرى) لتجنب إبطاء الجهاز أو الشبكة.
/// - تتخطى السور المحمّلة مسبقاً تلقائياً.
/// - تدعم الإيقاف المؤقت (Pause) والاستئناف (Resume) والإلغاء (Cancel) دون فقدان أي سورة مكتملة.
/// - تفعّل Wakelock أثناء التحميل النشط وتوقفه تلقائياً عند الانتهاء أو الإيقاف.
class BulkDownloadService {
  final AudioRepository _repository;
  final WakelockToggler _toggleWakelock;

  final Map<String, BulkDownloadState> _states = {};
  final Set<String> _runningReciters = {};
  final Set<String> _pauseRequested = {};
  final Set<String> _cancelRequested = {};

  BulkDownloadService(
    this._repository, {
    WakelockToggler? toggleWakelock,
  }) : _toggleWakelock = toggleWakelock ?? _defaultToggleWakelock;

  static Future<void> _defaultToggleWakelock(bool enable) async {
    try {
      await WakelockPlus.toggle(enable: enable);
    } catch (_) {
      // Safely ignore in environments without wakelock support (e.g. unit tests)
    }
  }

  BulkDownloadState getState(String reciterId) =>
      _states[reciterId] ?? BulkDownloadState(reciterId: reciterId);

  bool get hasAnyRunning => _runningReciters.isNotEmpty;

  Future<void> _syncWakelock() async {
    await _toggleWakelock(_runningReciters.isNotEmpty);
  }

  /// Starts or resumes downloading all 114 Surahs for [reciter], skipping any already on disk.
  Future<void> startOrResume(
    Reciter reciter, {
    List<Surah>? surahsOverride,
    required void Function(BulkDownloadState state) onStateChanged,
    Future<void> Function(Surah surah)? onSurahCompleted,
  }) async {
    final id = reciter.id;
    if (_runningReciters.contains(id)) return;

    _pauseRequested.remove(id);
    _cancelRequested.remove(id);
    _runningReciters.add(id);
    await _syncWakelock();

    final targetSurahs = surahsOverride ?? SurahsData.allSurahs;
    final total = targetSurahs.length;

    try {
      final downloaded = await _repository.getDownloadedSurahNumbers(reciter);
      var completed = targetSurahs
          .where((s) => downloaded.contains(s.number))
          .length;

      if (completed >= total) {
        final done = BulkDownloadState(
          reciterId: id,
          status: BulkDownloadStatus.completed,
          completedCount: total,
          totalCount: total,
        );
        _states[id] = done;
        onStateChanged(done);
        return;
      }

      void emit(BulkDownloadState next) {
        _states[id] = next;
        onStateChanged(next);
      }

      emit(
        BulkDownloadState(
          reciterId: id,
          status: BulkDownloadStatus.downloading,
          completedCount: completed,
          totalCount: total,
        ),
      );

      for (final surah in targetSurahs) {
        if (_cancelRequested.contains(id)) {
          emit(
            BulkDownloadState(
              reciterId: id,
              status: BulkDownloadStatus.idle,
              completedCount: completed,
              totalCount: total,
            ),
          );
          return;
        }

        if (_pauseRequested.contains(id)) {
          emit(
            BulkDownloadState(
              reciterId: id,
              status: BulkDownloadStatus.paused,
              completedCount: completed,
              totalCount: total,
              currentSurahNumber: surah.number,
              currentSurahName: surah.fullName,
              currentSurahProgress: 0.0,
            ),
          );
          return;
        }

        // Skip Surahs already present locally
        if (downloaded.contains(surah.number)) {
          continue;
        }

        emit(
          BulkDownloadState(
            reciterId: id,
            status: BulkDownloadStatus.downloading,
            completedCount: completed,
            totalCount: total,
            currentSurahNumber: surah.number,
            currentSurahName: surah.fullName,
            currentSurahProgress: 0.0,
          ),
        );

        try {
          var lastReportedProgress = -1.0;
          await _repository.downloadSurah(
            reciter,
            surah,
            onProgress: (p) {
              if (_pauseRequested.contains(id) ||
                  _cancelRequested.contains(id)) {
                return;
              }
              // Throttle UI notifications smoothly (~2% increments or completion)
              if (p >= 1.0 || (p - lastReportedProgress).abs() >= 0.02) {
                lastReportedProgress = p;
                emit(
                  BulkDownloadState(
                    reciterId: id,
                    status: BulkDownloadStatus.downloading,
                    completedCount: completed,
                    totalCount: total,
                    currentSurahNumber: surah.number,
                    currentSurahName: surah.fullName,
                    currentSurahProgress: p,
                  ),
                );
              }
            },
          );

          downloaded.add(surah.number);
          completed++;
          emit(
            BulkDownloadState(
              reciterId: id,
              status: completed >= total
                  ? BulkDownloadStatus.completed
                  : BulkDownloadStatus.downloading,
              completedCount: completed,
              totalCount: total,
              currentSurahNumber: completed >= total ? null : surah.number,
              currentSurahName: completed >= total ? null : surah.fullName,
              currentSurahProgress: completed >= total ? 1.0 : 0.0,
            ),
          );
          if (onSurahCompleted != null) {
            await onSurahCompleted(surah);
          }
        } on DownloadCancelledException {
          if (_cancelRequested.contains(id)) {
            emit(
              BulkDownloadState(
                reciterId: id,
                status: BulkDownloadStatus.idle,
                completedCount: completed,
                totalCount: total,
              ),
            );
          } else {
            emit(
              BulkDownloadState(
                reciterId: id,
                status: BulkDownloadStatus.paused,
                completedCount: completed,
                totalCount: total,
                currentSurahNumber: surah.number,
                currentSurahName: surah.fullName,
                currentSurahProgress: 0.0,
              ),
            );
          }
          return;
        } catch (e) {
          final friendly = _friendlyNetworkError(e, surah);
          emit(
            BulkDownloadState(
              reciterId: id,
              status: BulkDownloadStatus.error,
              completedCount: completed,
              totalCount: total,
              currentSurahNumber: surah.number,
              currentSurahName: surah.fullName,
              currentSurahProgress: 0.0,
              errorMessage: friendly,
            ),
          );
          return;
        }
      }

      emit(
        BulkDownloadState(
          reciterId: id,
          status: BulkDownloadStatus.completed,
          completedCount: completed,
          totalCount: total,
        ),
      );
    } finally {
      _runningReciters.remove(id);
      _pauseRequested.remove(id);
      _cancelRequested.remove(id);
      await _syncWakelock();
    }
  }

  /// Pauses an active batch download without losing any completed Surahs.
  void pause(
    Reciter reciter, {
    required void Function(BulkDownloadState state) onStateChanged,
  }) {
    final id = reciter.id;
    if (!_runningReciters.contains(id)) return;
    _pauseRequested.add(id);
    _repository.cancelAllActiveForReciter(reciter);
    final current = getState(id).copyWith(
      status: BulkDownloadStatus.paused,
      clearError: true,
    );
    _states[id] = current;
    onStateChanged(current);
  }

  /// Cancels an active or paused batch download without deleting completed Surahs.
  void cancel(
    Reciter reciter, {
    required void Function(BulkDownloadState state) onStateChanged,
  }) {
    final id = reciter.id;
    _cancelRequested.add(id);
    _pauseRequested.remove(id);
    _repository.cancelAllActiveForReciter(reciter);
    final current = getState(id).copyWith(
      status: BulkDownloadStatus.idle,
      clearCurrentSurah: true,
      clearError: true,
    );
    _states[id] = current;
    onStateChanged(current);
  }

  void resetState(String reciterId) {
    _states[reciterId] = BulkDownloadState(reciterId: reciterId);
  }

  String _friendlyNetworkError(Object error, Surah surah) {
    if (error is SocketException || error is TimeoutException) {
      return 'انقطع الاتصال بالإنترنت أثناء تحميل ${surah.fullName}. تم حفظ السور المكتملة ويمكنك الاستكمال بلمسة واحدة.';
    }
    return 'تعذّر إكمال تحميل ${surah.fullName}. تحقق من الاتصال بالإنترنت ثم اضغط على استكمال التحميل.';
  }
}
