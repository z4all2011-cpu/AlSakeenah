import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import '../models/reciter.dart';

/// إعدادات تكرار مقطع آيات لوضع الحفظ والمراجعة (Hifz Range Repeat).
class HifzRangeConfig {
  final int startAyah;
  final int endAyah;

  /// عدد مرات تكرار المقطع كاملاً (`0` يعني تكرار مستمر ∞).
  final int rangeRepeatCount;

  /// عدد مرات تكرار كل آية منفردة قبل الانتقال للآية التالية (1..10).
  final int perAyahRepeatCount;

  const HifzRangeConfig({
    required this.startAyah,
    required this.endAyah,
    this.rangeRepeatCount = 3,
    this.perAyahRepeatCount = 1,
  }) : assert(startAyah >= 1 && endAyah >= startAyah);

  bool get isInfinite => rangeRepeatCount <= 0;

  String get repeatLabel => isInfinite ? '∞' : '$rangeRepeatCount';
}

/// حالة التقدّم الحالية داخل نطاق الحفظ (نموذج نقي قابل للاختبار).
class HifzRangeProgress {
  final int currentAyah;
  final int currentAyahPass;
  final int currentRangePass;
  final bool isFinished;

  const HifzRangeProgress({
    required this.currentAyah,
    this.currentAyahPass = 1,
    this.currentRangePass = 1,
    this.isFinished = false,
  });

  factory HifzRangeProgress.initial(HifzRangeConfig config) {
    return HifzRangeProgress(
      currentAyah: config.startAyah,
      currentAyahPass: 1,
      currentRangePass: 1,
      isFinished: false,
    );
  }

  /// يحسب الخطوة التالية بدقة بعد انتهاء تلاوة الآية الحالية.
  HifzRangeProgress advance(HifzRangeConfig config) {
    if (isFinished) return this;

    if (currentAyahPass < config.perAyahRepeatCount) {
      return HifzRangeProgress(
        currentAyah: currentAyah,
        currentAyahPass: currentAyahPass + 1,
        currentRangePass: currentRangePass,
      );
    }

    if (currentAyah < config.endAyah) {
      return HifzRangeProgress(
        currentAyah: currentAyah + 1,
        currentAyahPass: 1,
        currentRangePass: currentRangePass,
      );
    }

    // Reached end of the configured range
    if (config.isInfinite || currentRangePass < config.rangeRepeatCount) {
      return HifzRangeProgress(
        currentAyah: config.startAyah,
        currentAyahPass: 1,
        currentRangePass: currentRangePass + 1,
      );
    }

    return HifzRangeProgress(
      currentAyah: currentAyah,
      currentAyahPass: currentAyahPass,
      currentRangePass: currentRangePass,
      isFinished: true,
    );
  }

  /// يعيد رقم الآية التالية المتوقعة لتحميلها مسبقاً (Prefetch) لضمان انتقال سلس بدون تقطع.
  int? peekNextAyah(HifzRangeConfig config) {
    final next = advance(config);
    if (next.isFinished) return null;
    return next.currentAyah;
  }
}

class AyahPlaybackState {
  final int? surahNumber;
  final int? ayahNumber;
  final String? voiceLabel;
  final bool isLoading;
  final bool isPlaying;
  final bool isLooping;
  final bool fromCache;
  final String? errorMessage;
  final HifzRangeConfig? rangeConfig;
  final HifzRangeProgress? rangeProgress;

  const AyahPlaybackState({
    this.surahNumber,
    this.ayahNumber,
    this.voiceLabel,
    this.isLoading = false,
    this.isPlaying = false,
    this.isLooping = false,
    this.fromCache = false,
    this.errorMessage,
    this.rangeConfig,
    this.rangeProgress,
  });

  bool get isActive =>
      surahNumber != null && ayahNumber != null && (isLoading || isPlaying);

  bool get isRangeActive =>
      rangeConfig != null &&
      rangeProgress != null &&
      !rangeProgress!.isFinished;

  AyahPlaybackState copyWith({
    int? surahNumber,
    int? ayahNumber,
    String? voiceLabel,
    bool? isLoading,
    bool? isPlaying,
    bool? isLooping,
    bool? fromCache,
    String? errorMessage,
    bool clearError = false,
    HifzRangeConfig? rangeConfig,
    HifzRangeProgress? rangeProgress,
    bool clearRange = false,
  }) {
    return AyahPlaybackState(
      surahNumber: surahNumber ?? this.surahNumber,
      ayahNumber: ayahNumber ?? this.ayahNumber,
      voiceLabel: voiceLabel ?? this.voiceLabel,
      isLoading: isLoading ?? this.isLoading,
      isPlaying: isPlaying ?? this.isPlaying,
      isLooping: isLooping ?? this.isLooping,
      fromCache: fromCache ?? this.fromCache,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      rangeConfig: clearRange ? null : (rangeConfig ?? this.rangeConfig),
      rangeProgress: clearRange ? null : (rangeProgress ?? this.rangeProgress),
    );
  }
}

/// مشغل الصوت المنفصل للآيات الفردية ونطاقات الحفظ عبر `everyayah.com` بدقة 100%
/// مع تخزين مؤقت (Cache) وتحميل مسبق (Prefetch) للآية التالية لضمان سلاسة الحفظ.
class AyahAudioService {
  final AudioPlayer _player = AudioPlayer();
  final ValueNotifier<AyahPlaybackState> state =
      ValueNotifier(const AyahPlaybackState());

  StreamSubscription<PlayerState>? _stateSub;
  int _requestId = 0;

  Reciter? _activeRangeReciter;
  int? _activeRangeSurah;
  bool _isAdvancingRange = false;

  AyahAudioService() {
    _stateSub = _player.playerStateStream.listen((ps) {
      final completed = ps.processingState == ProcessingState.completed;
      if (completed) {
        final cur = state.value;
        if (cur.isRangeActive && !_isAdvancingRange) {
          _handleRangeAyahCompleted();
          return;
        }
        if (!cur.isLooping) {
          state.value = cur.copyWith(
            isPlaying: false,
            isLoading: false,
          );
        }
      } else {
        state.value = state.value.copyWith(
          isPlaying: ps.playing,
          isLoading: ps.processingState == ProcessingState.loading ||
              ps.processingState == ProcessingState.buffering,
        );
      }
    });
  }

  Future<File> _getCacheFile(
    String folder,
    int surahNumber,
    int ayahNumber,
  ) async {
    final cacheDir = await getTemporaryDirectory();
    final safeFolder = folder.replaceAll(RegExp(r'[^\w\-]'), '_');
    final dir = Directory(
      '${cacheDir.path}${Platform.pathSeparator}ayah_audio_cache${Platform.pathSeparator}$safeFolder',
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final sss = surahNumber.toString().padLeft(3, '0');
    final aaa = ayahNumber.toString().padLeft(3, '0');
    return File('${dir.path}${Platform.pathSeparator}$sss$aaa.mp3');
  }

  Future<(File, bool)> _ensureCachedAyahFile(
    Reciter reciter,
    int surahNumber,
    int ayahNumber,
  ) async {
    final folder = reciter.effectiveEveryAyahFolder;
    final url = reciter.getEveryAyahUrl(surahNumber, ayahNumber);
    final cacheFile = await _getCacheFile(folder, surahNumber, ayahNumber);

    if (await cacheFile.exists() && await cacheFile.length() > 0) {
      return (cacheFile, true);
    }

    final response =
        await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
      throw HttpException(
        'تعذّر جلب صوت الآية (رمز الخطأ ${response.statusCode})',
      );
    }
    final tempFile = File('${cacheFile.path}.part');
    await tempFile.writeAsBytes(response.bodyBytes, flush: true);
    if (await cacheFile.exists()) await cacheFile.delete();
    await tempFile.rename(cacheFile.path);
    return (cacheFile, false);
  }

  void _prefetchAyah(Reciter reciter, int surahNumber, int ayahNumber) {
    unawaited(
      _ensureCachedAyahFile(reciter, surahNumber, ayahNumber).catchError(
        (_) => (File(''), false),
      ),
    );
  }

  /// Plays a single isolated ayah (cancelling any active Hifz range session).
  Future<void> playAyah({
    required Reciter reciter,
    required int surahNumber,
    required int ayahNumber,
  }) async {
    final reqId = ++_requestId;
    _activeRangeReciter = null;
    _activeRangeSurah = null;

    state.value = state.value.copyWith(
      surahNumber: surahNumber,
      ayahNumber: ayahNumber,
      voiceLabel: reciter.everyAyahVoiceLabel,
      isLoading: true,
      isPlaying: false,
      fromCache: false,
      clearError: true,
      clearRange: true,
    );

    try {
      await _player.stop();
      if (reqId != _requestId) return;

      final (cacheFile, fromCache) =
          await _ensureCachedAyahFile(reciter, surahNumber, ayahNumber);
      if (reqId != _requestId) return;

      await _player.setLoopMode(
        state.value.isLooping ? LoopMode.one : LoopMode.off,
      );
      await _player.setFilePath(cacheFile.path);
      if (reqId != _requestId) return;

      state.value = state.value.copyWith(
        fromCache: fromCache,
        isLoading: false,
      );
      await _player.play();
    } catch (_) {
      if (reqId != _requestId) return;
      state.value = state.value.copyWith(
        isLoading: false,
        isPlaying: false,
        errorMessage: 'تعذّر تشغيل صوت الآية. تحقق من اتصالك بالإنترنت.',
      );
    }
  }

  /// يبدأ وضع تكرار مقطع آيات للحفظ مع تحميل مسبق (Prefetch) للآية التالية.
  Future<void> playRange({
    required Reciter reciter,
    required int surahNumber,
    required HifzRangeConfig config,
  }) async {
    _activeRangeReciter = reciter;
    _activeRangeSurah = surahNumber;
    final initial = HifzRangeProgress.initial(config);

    await _playRangeStep(
      reciter: reciter,
      surahNumber: surahNumber,
      config: config,
      progress: initial,
    );
  }

  Future<void> _playRangeStep({
    required Reciter reciter,
    required int surahNumber,
    required HifzRangeConfig config,
    required HifzRangeProgress progress,
  }) async {
    final reqId = ++_requestId;

    state.value = state.value.copyWith(
      surahNumber: surahNumber,
      ayahNumber: progress.currentAyah,
      voiceLabel: reciter.everyAyahVoiceLabel,
      isLoading: true,
      isPlaying: false,
      isLooping: false,
      fromCache: false,
      clearError: true,
      rangeConfig: config,
      rangeProgress: progress,
    );

    try {
      await _player.stop();
      if (reqId != _requestId) return;

      final (cacheFile, fromCache) = await _ensureCachedAyahFile(
        reciter,
        surahNumber,
        progress.currentAyah,
      );
      if (reqId != _requestId) return;

      // Prefetch next ayah in the background for gapless Hifz repetition
      final nextAyah = progress.peekNextAyah(config);
      if (nextAyah != null && nextAyah != progress.currentAyah) {
        _prefetchAyah(reciter, surahNumber, nextAyah);
      }

      await _player.setLoopMode(LoopMode.off);
      await _player.setFilePath(cacheFile.path);
      if (reqId != _requestId) return;

      state.value = state.value.copyWith(
        fromCache: fromCache,
        isLoading: false,
      );
      await _player.play();
    } catch (_) {
      if (reqId != _requestId) return;
      state.value = state.value.copyWith(
        isLoading: false,
        isPlaying: false,
        clearRange: true,
        errorMessage: 'تعذّر متابعة تكرار الحفظ. تحقق من اتصالك بالإنترنت.',
      );
    }
  }

  Future<void> _handleRangeAyahCompleted() async {
    final cur = state.value;
    final config = cur.rangeConfig;
    final progress = cur.rangeProgress;
    final reciter = _activeRangeReciter;
    final surahNum = _activeRangeSurah;

    if (config == null ||
        progress == null ||
        reciter == null ||
        surahNum == null) {
      return;
    }

    _isAdvancingRange = true;
    try {
      final next = progress.advance(config);
      if (next.isFinished) {
        _activeRangeReciter = null;
        _activeRangeSurah = null;
        state.value = cur.copyWith(
          isPlaying: false,
          isLoading: false,
          clearRange: true,
        );
        return;
      }

      await _playRangeStep(
        reciter: reciter,
        surahNumber: surahNum,
        config: config,
        progress: next,
      );
    } finally {
      _isAdvancingRange = false;
    }
  }

  Future<void> toggleLoop() async {
    final next = !state.value.isLooping;
    state.value = state.value.copyWith(isLooping: next);
    if (!state.value.isRangeActive) {
      await _player.setLoopMode(next ? LoopMode.one : LoopMode.off);
    }
  }

  Future<void> stop() async {
    _requestId++;
    _activeRangeReciter = null;
    _activeRangeSurah = null;
    await _player.stop();
    state.value = state.value.copyWith(
      isLoading: false,
      isPlaying: false,
      clearError: true,
      clearRange: true,
    );
  }

  Future<void> dispose() async {
    await _stateSub?.cancel();
    await _player.dispose();
    state.dispose();
  }
}
