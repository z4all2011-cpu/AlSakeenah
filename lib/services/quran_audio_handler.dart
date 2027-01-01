import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

/// معالج الصوت في الخلفية عبر audio_service و just_audio:
/// يوفر التحكم الكامل من شريط الإشعارات وشاشة القفل (Samsung One UI وأندرويد 8–15)
/// وأزرار السماعات، مع إدارة تلقائية لتركيز الصوت (Audio Focus) عند المكالمات أو فصل السماعة.
class QuranAudioHandler extends BaseAudioHandler with SeekHandler {
  final AudioPlayer _player = AudioPlayer();

  Future<void> Function()? onSkipNextCallback;
  Future<void> Function()? onSkipPreviousCallback;
  Future<void> Function()? onTrackCompletedCallback;
  Future<void> Function()? onStopCallback;

  StreamSubscription<PlaybackEvent>? _eventSub;
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<void>? _noisySub;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;

  bool _wasPlayingBeforeInterruption = false;

  /// الإجراءات الأساسية المدعومة دائماً في MediaSession (ضرورية لأندرويد 11–15 و One UI).
  static const Set<MediaAction> supportedSystemActions = {
    MediaAction.seek,
    MediaAction.seekForward,
    MediaAction.seekBackward,
    MediaAction.play,
    MediaAction.pause,
    MediaAction.playPause,
    MediaAction.skipToNext,
    MediaAction.skipToPrevious,
    MediaAction.stop,
  };

  /// مؤشرات الأزرار الثلاثة في العرض المضغوط: السابق، تشغيل/إيقاف، التالي.
  static const List<int> compactActionIndices = [0, 1, 2];

  QuranAudioHandler() {
    _init();
  }

  /// دالة نقية لبناء [PlaybackState] كامل وصحيح بحيث لا تفرغ أزرار التحكم أبداً.
  static PlaybackState buildPlaybackState({
    required PlaybackState previous,
    required bool playing,
    required ProcessingState processingState,
    required Duration position,
    required Duration bufferedPosition,
    required double speed,
    bool forceNonIdleWhenActive = false,
  }) {
    var mappedState = mapProcessingState(processingState);
    if (forceNonIdleWhenActive && mappedState == AudioProcessingState.idle) {
      mappedState =
          playing ? AudioProcessingState.ready : AudioProcessingState.loading;
    }

    return previous.copyWith(
      controls: [
        MediaControl.skipToPrevious,
        playing ? MediaControl.pause : MediaControl.play,
        MediaControl.skipToNext,
        MediaControl.stop,
      ],
      systemActions: supportedSystemActions,
      androidCompactActionIndices: compactActionIndices,
      processingState: mappedState,
      playing: playing,
      updatePosition: position,
      bufferedPosition: bufferedPosition,
      speed: speed,
    );
  }

  static AudioProcessingState mapProcessingState(ProcessingState state) {
    switch (state) {
      case ProcessingState.idle:
        return AudioProcessingState.idle;
      case ProcessingState.loading:
        return AudioProcessingState.loading;
      case ProcessingState.buffering:
        return AudioProcessingState.buffering;
      case ProcessingState.ready:
        return AudioProcessingState.ready;
      case ProcessingState.completed:
        return AudioProcessingState.completed;
    }
  }

  Future<void> _init() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    _noisySub = session.becomingNoisyEventStream.listen((_) {
      pause();
    });

    _interruptionSub = session.interruptionEventStream.listen((event) {
      if (event.begin) {
        switch (event.type) {
          case AudioInterruptionType.duck:
            _player.setVolume(0.35);
            break;
          case AudioInterruptionType.pause:
          case AudioInterruptionType.unknown:
            _wasPlayingBeforeInterruption = _player.playing;
            if (_wasPlayingBeforeInterruption) {
              pause();
            }
            break;
        }
      } else {
        switch (event.type) {
          case AudioInterruptionType.duck:
            _player.setVolume(1.0);
            break;
          case AudioInterruptionType.pause:
            if (_wasPlayingBeforeInterruption) {
              play();
            }
            _wasPlayingBeforeInterruption = false;
            break;
          case AudioInterruptionType.unknown:
            _wasPlayingBeforeInterruption = false;
            break;
        }
      }
    });

    _eventSub = _player.playbackEventStream.listen((_) => _broadcastState());

    _playingSub = _player.playingStream.listen((_) => _broadcastState());

    _playerStateSub = _player.playerStateStream.listen((state) {
      _broadcastState();
      if (state.processingState == ProcessingState.completed) {
        onTrackCompletedCallback?.call();
      }
    });

    _durationSub = _player.durationStream.listen((duration) {
      final current = mediaItem.value;
      if (current != null && duration != null && current.duration != duration) {
        mediaItem.add(current.copyWith(duration: duration));
      }
    });
  }

  // Expose fine-grained streams for UI responsiveness
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration> get bufferedPositionStream => _player.bufferedPositionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  Stream<bool> get playingStream => _player.playingStream;

  Duration get position => _player.position;
  Duration get duration => _player.duration ?? Duration.zero;
  bool get isPlaying => _player.playing;
  ProcessingState get processingState => _player.processingState;

  /// Loads an audio URI (local file or remote stream) and optionally starts playback.
  Future<Duration?> loadAndPlay({
    required Uri uri,
    required bool isLocalFile,
    required MediaItem item,
    Duration? initialPosition,
    bool autoPlay = true,
  }) async {
    mediaItem.add(item);
    _broadcastState(
      processingOverride: ProcessingState.loading,
      playingOverride: autoPlay,
      positionOverride: initialPosition ?? Duration.zero,
    );

    final source = isLocalFile
        ? AudioSource.file(uri.toFilePath(), tag: item)
        : AudioSource.uri(uri, tag: item);

    final loadedDuration = await _player.setAudioSource(
      source,
      initialPosition: initialPosition,
    );

    if (loadedDuration != null) {
      mediaItem.add(item.copyWith(duration: loadedDuration));
    }

    if (autoPlay) {
      final session = await AudioSession.instance;
      if (await session.setActive(true)) {
        await _player.play();
      }
    }

    _broadcastState(forceNonIdleWhenActive: true);
    return loadedDuration;
  }

  Future<void> setLoopOne(bool enabled) async {
    await _player.setLoopMode(enabled ? LoopMode.one : LoopMode.off);
  }

  @override
  Future<void> play() async {
    final session = await AudioSession.instance;
    if (await session.setActive(true)) {
      await _player.play();
    }
    _broadcastState(forceNonIdleWhenActive: true);
  }

  @override
  Future<void> pause() async {
    await _player.pause();
    _broadcastState(forceNonIdleWhenActive: mediaItem.value != null);
  }

  @override
  Future<void> seek(Duration position) async {
    await _player.seek(position);
    _broadcastState(
      positionOverride: position,
      forceNonIdleWhenActive: mediaItem.value != null,
    );
  }

  @override
  Future<void> stop() async {
    await _player.stop();
    await onStopCallback?.call();
    _broadcastState(
      playingOverride: false,
      processingOverride: ProcessingState.idle,
    );
    await super.stop();
  }

  @override
  Future<void> skipToNext() async {
    _broadcastState(forceNonIdleWhenActive: true);
    await onSkipNextCallback?.call();
  }

  @override
  Future<void> skipToPrevious() async {
    _broadcastState(forceNonIdleWhenActive: true);
    await onSkipPreviousCallback?.call();
  }

  void _broadcastState({
    bool? playingOverride,
    ProcessingState? processingOverride,
    Duration? positionOverride,
    bool forceNonIdleWhenActive = false,
  }) {
    final playing = playingOverride ?? _player.playing;
    final procState = processingOverride ?? _player.processingState;
    playbackState.add(
      buildPlaybackState(
        previous: playbackState.value,
        playing: playing,
        processingState: procState,
        position: positionOverride ?? _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        forceNonIdleWhenActive:
            forceNonIdleWhenActive || (playing && mediaItem.value != null),
      ),
    );
  }

  Future<void> dispose() async {
    await _eventSub?.cancel();
    await _playerStateSub?.cancel();
    await _playingSub?.cancel();
    await _durationSub?.cancel();
    await _noisySub?.cancel();
    await _interruptionSub?.cancel();
    await _player.dispose();
  }
}
