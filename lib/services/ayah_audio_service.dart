import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import '../models/reciter.dart';

class AyahPlaybackState {
  final int? surahNumber;
  final int? ayahNumber;
  final String? voiceLabel;
  final bool isLoading;
  final bool isPlaying;
  final bool isLooping;
  final bool fromCache;
  final String? errorMessage;

  const AyahPlaybackState({
    this.surahNumber,
    this.ayahNumber,
    this.voiceLabel,
    this.isLoading = false,
    this.isPlaying = false,
    this.isLooping = false,
    this.fromCache = false,
    this.errorMessage,
  });

  bool get isActive =>
      surahNumber != null && ayahNumber != null && (isLoading || isPlaying);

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
    );
  }
}

/// مشغل الصوت المنفصل للآيات الفردية عبر `everyayah.com` بدقة 100%
/// مع تخزين مؤقت (Cache) محلي للآيات المشغّلة لتكرارها أو سماعها لاحقاً بسرعة فائقة.
class AyahAudioService {
  final AudioPlayer _player = AudioPlayer();
  final ValueNotifier<AyahPlaybackState> state =
      ValueNotifier(const AyahPlaybackState());

  StreamSubscription<PlayerState>? _stateSub;
  int _requestId = 0;

  AyahAudioService() {
    _stateSub = _player.playerStateStream.listen((ps) {
      final completed = ps.processingState == ProcessingState.completed;
      if (completed && !state.value.isLooping) {
        state.value = state.value.copyWith(
          isPlaying: false,
          isLoading: false,
        );
      } else {
        state.value = state.value.copyWith(
          isPlaying: ps.playing && !completed,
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

  /// Plays the exact isolated audio file for ([surahNumber], [ayahNumber]),
  /// caching it locally so replaying or learning a word works instantaneously.
  Future<void> playAyah({
    required Reciter reciter,
    required int surahNumber,
    required int ayahNumber,
  }) async {
    final reqId = ++_requestId;
    final folder = reciter.effectiveEveryAyahFolder;
    final voiceLabel = reciter.everyAyahVoiceLabel;
    final url = reciter.getEveryAyahUrl(surahNumber, ayahNumber);

    state.value = state.value.copyWith(
      surahNumber: surahNumber,
      ayahNumber: ayahNumber,
      voiceLabel: voiceLabel,
      isLoading: true,
      isPlaying: false,
      fromCache: false,
      clearError: true,
    );

    try {
      await _player.stop();
      if (reqId != _requestId) return;

      final cacheFile = await _getCacheFile(folder, surahNumber, ayahNumber);
      var fromCache = false;

      if (await cacheFile.exists() && await cacheFile.length() > 0) {
        fromCache = true;
      } else {
        final response = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 15));
        if (reqId != _requestId) return;
        if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
          throw HttpException(
            'تعذّر جلب صوت الآية (رمز الخطأ ${response.statusCode})',
          );
        }
        final tempFile = File('${cacheFile.path}.part');
        await tempFile.writeAsBytes(response.bodyBytes, flush: true);
        if (await cacheFile.exists()) await cacheFile.delete();
        await tempFile.rename(cacheFile.path);
      }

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

  Future<void> toggleLoop() async {
    final next = !state.value.isLooping;
    state.value = state.value.copyWith(isLooping: next);
    await _player.setLoopMode(next ? LoopMode.one : LoopMode.off);
  }

  Future<void> stop() async {
    _requestId++;
    await _player.stop();
    state.value = state.value.copyWith(
      isLoading: false,
      isPlaying: false,
      clearError: true,
    );
  }

  Future<void> dispose() async {
    await _stateSub?.cancel();
    await _player.dispose();
    state.dispose();
  }
}
