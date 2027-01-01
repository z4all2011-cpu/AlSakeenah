import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import '../config/reciters_config.dart';
import '../data/surahs_data.dart';
import '../models/reciter.dart';
import '../models/sleep_timer_mode.dart';
import '../models/surah.dart';
import '../services/audio_repository.dart';
import '../services/media_artwork_service.dart';
import '../services/quran_audio_handler.dart';
import '../services/storage_service.dart';
import 'library_provider.dart';

/// مزود المشغل الصوتي:
/// يربط واجهة التطبيق مع QuranAudioHandler و AudioRepository و SharedPreferences،
/// ويدير مؤقت النوم (بما في ذلك حل التعارض مع التكرار عند اختيار "نهاية السورة")،
/// والتنقل بين السور مع حماية من تضارب النقرات السريعة، وحفظ/استعادة موضع التوقف الأخير.
class AudioProvider extends ChangeNotifier {
  final QuranAudioHandler _handler;
  final AudioRepository _repository;
  final StorageService _storage;
  final LibraryProvider _library;

  Surah? _currentSurah;
  Reciter? _currentReciter;
  AudioSourceOrigin? _currentSourceOrigin;

  Duration _position = Duration.zero;
  Duration _bufferedPosition = Duration.zero;
  Duration _duration = Duration.zero;

  bool _isPlaying = false;
  bool _isLoading = false;
  bool _isRepeatOne = false;
  bool _isSessionLoadedInPlayer = false;
  String? _errorMessage;

  // Monotonic request token preventing rapid-tap race conditions in playSurah
  int _playRequestId = 0;

  // Sleep timer state
  SleepTimerMode _sleepTimerMode = SleepTimerMode.off;
  Duration? _sleepTimeRemaining;
  Timer? _sleepTimer;

  // Periodic persistence state
  DateTime _lastPersistedAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _isHandlingCompletion = false;

  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _bufSub;
  StreamSubscription<Duration?>? _durSub;
  StreamSubscription<PlayerState>? _stateSub;

  AudioProvider({
    required this._handler,
    required this._repository,
    required this._storage,
    required this._library,
  }) {
    _bindHandler();
    _restoreLastSession();
  }

  /// Pure helper resolving whether the underlying audio engine should loop:
  /// when SleepTimer is set to [SleepTimerMode.endOfSurah], looping MUST be
  /// disabled so [ProcessingState.completed] fires and pauses playback!
  static bool computeEffectiveLoopOne({
    required bool isRepeatOne,
    required SleepTimerMode sleepTimerMode,
  }) {
    return isRepeatOne && sleepTimerMode != SleepTimerMode.endOfSurah;
  }

  bool get _effectiveLoopOne => computeEffectiveLoopOne(
        isRepeatOne: _isRepeatOne,
        sleepTimerMode: _sleepTimerMode,
      );

  // --- Public Getters ---
  Surah? get currentSurah => _currentSurah;
  Reciter? get currentReciter => _currentReciter;
  AudioSourceOrigin? get currentSourceOrigin => _currentSourceOrigin;
  bool get hasActiveSurah => _currentSurah != null && _currentReciter != null;

  Duration get position => _position;
  Duration get bufferedPosition => _bufferedPosition;
  Duration get duration => _duration;
  Duration get remainingTime {
    final rem = _duration - _position;
    return rem.isNegative ? Duration.zero : rem;
  }

  bool get isPlaying => _isPlaying;
  bool get isLoading => _isLoading;
  bool get isRepeatOne => _isRepeatOne;
  String? get errorMessage => _errorMessage;

  SleepTimerMode get sleepTimerMode => _sleepTimerMode;
  Duration? get sleepTimeRemaining => _sleepTimeRemaining;
  bool get hasSleepTimer => _sleepTimerMode != SleepTimerMode.off;

  bool get canPlayPrevious =>
      _currentSurah != null && _currentSurah!.number > 1;
  bool get canPlayNext =>
      _currentSurah != null &&
      _currentSurah!.number < SurahsData.allSurahs.length;

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  void _bindHandler() {
    _handler.onSkipNextCallback = playNext;
    _handler.onSkipPreviousCallback = playPrevious;
    _handler.onTrackCompletedCallback = _handleTrackCompleted;
    _handler.onStopCallback = _handleStoppedFromNotification;

    _posSub = _handler.positionStream.listen((pos) {
      if (!_isSessionLoadedInPlayer) return;
      _position = pos;
      notifyListeners();

      // Lightweight periodic position save every 5 seconds without rebuilding HomeScreen
      if (_isPlaying &&
          DateTime.now().difference(_lastPersistedAt).inSeconds >= 5) {
        _persistPositionOnly();
      }
    });

    _bufSub = _handler.bufferedPositionStream.listen((buf) {
      if (!_isSessionLoadedInPlayer) return;
      _bufferedPosition = buf;
      notifyListeners();
    });

    _durSub = _handler.durationStream.listen((dur) {
      if (!_isSessionLoadedInPlayer || dur == null) return;
      _duration = dur;
      notifyListeners();
    });

    _stateSub = _handler.playerStateStream.listen((state) {
      if (!_isSessionLoadedInPlayer) return;
      final wasPlaying = _isPlaying;
      _isPlaying = state.playing;
      _isLoading = state.processingState == ProcessingState.loading ||
          state.processingState == ProcessingState.buffering;

      if (wasPlaying && !_isPlaying) {
        _persistWithHistory();
      }
      notifyListeners();
    });
  }

  /// Restores last played Surah, Reciter, and exact position from SharedPreferences
  /// without starting playback automatically until the user taps Play.
  void _restoreLastSession() {
    final lastSurahNum = _storage.lastSurahNumber;
    if (lastSurahNum == null || lastSurahNum < 1 || lastSurahNum > 114) {
      return;
    }
    _currentSurah = SurahsData.findByNumber(lastSurahNum);
    _currentReciter = RecitersConfig.findById(_storage.lastReciterId);
    _position = Duration(milliseconds: _storage.lastPositionMs);
    _duration = Duration(milliseconds: _storage.lastDurationMs);
    _isSessionLoadedInPlayer = false;
    notifyListeners();
  }

  /// Plays [surah] with [reciter] (defaults to currently selected reciter),
  /// protected by a monotonic request token against rapid-tap races.
  Future<void> playSurah(
    Surah surah, {
    Reciter? reciter,
    Duration? startPosition,
    bool autoPlay = true,
  }) async {
    final requestId = ++_playRequestId;
    final activeReciter = reciter ?? _library.selectedReciter;

    _errorMessage = null;
    _isLoading = true;
    _currentSurah = surah;
    _currentReciter = activeReciter;
    _position = startPosition ?? Duration.zero;
    _bufferedPosition = Duration.zero;
    if (startPosition == null) {
      _duration = Duration.zero;
    }
    notifyListeners();

    try {
      final resolved = await _repository.resolveAudioSource(
        activeReciter,
        surah,
      );
      if (requestId != _playRequestId) return;

      _currentSourceOrigin = resolved.origin;

      final artworkUri = await MediaArtworkService.ensureArtworkFileUri();
      if (requestId != _playRequestId) return;

      final mediaItem = MediaItem(
        id: '${activeReciter.id}_${surah.paddedNumber}',
        title: surah.fullName,
        artist: activeReciter.displayName,
        album: 'السكينة - تلاوات قرآنية',
        artUri: artworkUri,
        extras: {
          'surahNumber': surah.number,
          'reciterId': activeReciter.id,
        },
      );

      _isSessionLoadedInPlayer = true;
      await _handler.setLoopOne(_effectiveLoopOne);
      if (requestId != _playRequestId) return;

      final loadedDuration = await _handler.loadAndPlay(
        uri: resolved.uri,
        isLocalFile: resolved.isLocalFile,
        item: mediaItem,
        initialPosition: startPosition,
        autoPlay: autoPlay,
      );
      if (requestId != _playRequestId) return;

      if (loadedDuration != null) {
        _duration = loadedDuration;
      }

      _isLoading = false;
      notifyListeners();

      await _persistWithHistory();
    } catch (_) {
      if (requestId != _playRequestId) return;
      _isLoading = false;
      _isPlaying = false;
      _isSessionLoadedInPlayer = false;
      _errorMessage =
          'تعذّر تشغيل ${surah.fullName}. يرجى التحقق من الاتصال بالإنترنت أو توفر الملف محلياً.';
      notifyListeners();
    }
  }

  /// Toggles play/pause, seamlessly resuming a restored saved session if needed.
  Future<void> togglePlayPause() async {
    if (!hasActiveSurah) return;

    if (!_isSessionLoadedInPlayer) {
      await playSurah(
        _currentSurah!,
        reciter: _currentReciter,
        startPosition: _position > Duration.zero ? _position : null,
        autoPlay: true,
      );
      return;
    }

    if (_isPlaying) {
      await _handler.pause();
      await _persistWithHistory();
    } else {
      if (_handler.processingState == ProcessingState.completed) {
        await _handler.seek(Duration.zero);
      }
      await _handler.play();
    }
  }

  Future<void> seek(Duration target) async {
    final clamped = Duration(
      milliseconds: target.inMilliseconds.clamp(
        0,
        _duration.inMilliseconds > 0 ? _duration.inMilliseconds : 0,
      ),
    );
    _position = clamped;
    notifyListeners();

    if (_isSessionLoadedInPlayer) {
      await _handler.seek(clamped);
    }
    await _persistWithHistory();
  }

  Future<void> seekForward15() =>
      seek(_position + const Duration(seconds: 15));

  Future<void> seekBackward15() =>
      seek(_position - const Duration(seconds: 15));

  Future<void> playNext() async {
    if (!canPlayNext) return;
    final nextSurah = SurahsData.findByNumber(_currentSurah!.number + 1);
    await playSurah(nextSurah, reciter: _currentReciter);
  }

  Future<void> playPrevious() async {
    if (_currentSurah == null) return;
    if (_position.inSeconds > 5 && _isSessionLoadedInPlayer) {
      await seek(Duration.zero);
      return;
    }
    if (!canPlayPrevious) return;
    final prevSurah = SurahsData.findByNumber(_currentSurah!.number - 1);
    await playSurah(prevSurah, reciter: _currentReciter);
  }

  /// Switches reciter while listening to the current Surah.
  Future<void> switchReciterForCurrentSurah(Reciter newReciter) async {
    await _library.selectReciter(newReciter);
    if (_currentSurah != null && _currentReciter?.id != newReciter.id) {
      await playSurah(_currentSurah!, reciter: newReciter);
    }
  }

  Future<void> toggleRepeatOne() async {
    _isRepeatOne = !_isRepeatOne;
    await _handler.setLoopOne(_effectiveLoopOne);
    notifyListeners();
  }

  /// Configures the Sleep Timer (15 / 30 / 60 min, end of Surah, or off).
  /// Automatically suspends LoopMode.one when [SleepTimerMode.endOfSurah] is active
  /// so playback is guaranteed to stop when the current Surah finishes.
  Future<void> setSleepTimer(SleepTimerMode mode) async {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepTimerMode = mode;

    await _handler.setLoopOne(_effectiveLoopOne);

    final dur = mode.duration;
    if (dur != null) {
      _sleepTimeRemaining = dur;
      _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (_sleepTimeRemaining == null) {
          timer.cancel();
          return;
        }
        final next = _sleepTimeRemaining! - const Duration(seconds: 1);
        if (next <= Duration.zero) {
          timer.cancel();
          _sleepTimer = null;
          _sleepTimerMode = SleepTimerMode.off;
          _sleepTimeRemaining = null;
          _handler.setLoopOne(_effectiveLoopOne);
          _handler.pause();
          _persistWithHistory();
          notifyListeners();
        } else {
          _sleepTimeRemaining = next;
          notifyListeners();
        }
      });
    } else {
      _sleepTimeRemaining = null;
    }
    notifyListeners();
  }

  Future<void> _handleTrackCompleted() async {
    if (_isHandlingCompletion) return;
    _isHandlingCompletion = true;
    try {
      if (_sleepTimerMode == SleepTimerMode.endOfSurah) {
        _sleepTimerMode = SleepTimerMode.off;
        _sleepTimeRemaining = null;
        await _handler.pause();
        await _handler.setLoopOne(_effectiveLoopOne);
        await _persistWithHistory();
        notifyListeners();
        return;
      }

      if (_isRepeatOne) {
        return;
      }

      if (canPlayNext) {
        await playNext();
      } else {
        await _handler.pause();
        await _persistWithHistory();
      }
    } finally {
      _isHandlingCompletion = false;
    }
  }

  Future<void> _handleStoppedFromNotification() async {
    _isPlaying = false;
    _isLoading = false;
    _isSessionLoadedInPlayer = false;
    await _persistWithHistory();
    notifyListeners();
  }

  /// Fast disk-only position save during active playback (does NOT rebuild HomeScreen).
  Future<void> _persistPositionOnly() async {
    if (_currentSurah == null || _currentReciter == null) return;
    _lastPersistedAt = DateTime.now();

    await _storage.saveLastPlayback(
      surahNumber: _currentSurah!.number,
      reciterId: _currentReciter!.id,
      positionMs: _position.inMilliseconds,
      durationMs: _duration.inMilliseconds,
    );
  }

  /// Saves both last playback position and updates the recently played history list.
  Future<void> _persistWithHistory() async {
    if (_currentSurah == null || _currentReciter == null) return;
    _lastPersistedAt = DateTime.now();

    final posMs = _position.inMilliseconds;
    final durMs = _duration.inMilliseconds;

    await _storage.saveLastPlayback(
      surahNumber: _currentSurah!.number,
      reciterId: _currentReciter!.id,
      positionMs: posMs,
      durationMs: durMs,
    );

    await _library.recordRecentPlay(
      surahNumber: _currentSurah!.number,
      reciterId: _currentReciter!.id,
      positionMs: posMs,
      durationMs: durMs,
    );
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    _posSub?.cancel();
    _bufSub?.cancel();
    _durSub?.cancel();
    _stateSub?.cancel();
    super.dispose();
  }
}
