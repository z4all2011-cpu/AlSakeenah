import 'dart:async';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import '../data/kids_data.dart';

/// خدمة الصوت المعزولة تماماً لـ «المصحف المعلّم» في ركن الأطفال (`isKidsSession = true`):
/// - تستخدم مشغّلاً مستقلاً عن المشغّل الأساسي للكبار فلا تمس أبداً سجل «آخر استماع»
///   أو موضع التوقف أو القارئ الافتراضي للوالد.
/// - تدعم التحميل والتخزين المؤقت عند الطلب أو دفعة واحدة لجزء عمّ (37 سورة) للسفر أوفلاين،
///   والتكرار (1× / 3× / 5×)، مع تحويل تلقائي آمن إلى القارئ الاحتياطي عند تعذّر البث.
class KidsQuranAudioService {
  static const bool isKidsSession = true;
  static const int juzAmmaFirstSurah = 78;
  static const int juzAmmaLastSurah = 114;
  static const int juzAmmaCount = 37;

  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<PlayerState>? _stateSub;

  int _targetRepeatCount = 1;
  int _completedLoops = 0;
  int? _activeSurahNumber;
  void Function()? onPlaybackChanged;

  KidsQuranAudioService() {
    _stateSub = _player.playerStateStream.listen((state) async {
      if (state.processingState == ProcessingState.completed) {
        _completedLoops += 1;
        if (_completedLoops < _targetRepeatCount) {
          await _player.seek(Duration.zero);
          unawaited(_player.play());
        } else {
          await _player.pause();
          await _player.seek(Duration.zero);
          _completedLoops = 0;
        }
      }
      onPlaybackChanged?.call();
    });
  }

  bool get isPlaying => _player.playing;
  int? get activeSurahNumber => _activeSurahNumber;
  int get targetRepeatCount => _targetRepeatCount;
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;

  void setRepeatCount(int count) {
    _targetRepeatCount = count.clamp(1, 5);
    onPlaybackChanged?.call();
  }

  static Future<Directory> _dirForReciter(KidsTeacherReciter reciter) async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory(
      '${base.path}${Platform.pathSeparator}kids_teacher_audio${Platform.pathSeparator}${reciter.id}',
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static Future<File> cacheFileFor(
    KidsTeacherReciter reciter,
    int surahNumber,
  ) async {
    final dir = await _dirForReciter(reciter);
    final padded = surahNumber.toString().padLeft(3, '0');
    return File('${dir.path}${Platform.pathSeparator}$padded.mp3');
  }

  Future<bool> isCached(KidsTeacherReciter reciter, int surahNumber) async {
    try {
      final f = await cacheFileFor(reciter, surahNumber);
      return await f.exists() && await f.length() > 1024;
    } catch (_) {
      return false;
    }
  }

  /// إحصاءات كاش جزء عمّ لقارئ المصحف المعلّم (عدد السور المحفوظة + الحجم بالبايت).
  static Future<({int cachedCount, int totalBytes})> getCacheStats(
    KidsTeacherReciter reciter,
  ) async {
    try {
      final dir = await _dirForReciter(reciter);
      if (!await dir.exists()) return (cachedCount: 0, totalBytes: 0);
      var count = 0;
      var bytes = 0;
      for (var s = juzAmmaFirstSurah; s <= juzAmmaLastSurah; s++) {
        final padded = s.toString().padLeft(3, '0');
        final f = File('${dir.path}${Platform.pathSeparator}$padded.mp3');
        if (await f.exists()) {
          final len = await f.length();
          if (len > 1024) {
            count += 1;
            bytes += len;
          }
        }
      }
      return (cachedCount: count, totalBytes: bytes);
    } catch (_) {
      return (cachedCount: 0, totalBytes: 0);
    }
  }

  /// تنظيف كاش المصحف المعلّم لتفريغ المساحة.
  static Future<void> clearCacheForReciter(KidsTeacherReciter reciter) async {
    try {
      final dir = await _dirForReciter(reciter);
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {}
  }

  /// يحمّل السورة أوفلاين عند الطلب داخل مجلد الأطفال المعزول.
  static Future<File> downloadSurahStatic(
    KidsTeacherReciter reciter,
    int surahNumber,
  ) async {
    final outFile = await cacheFileFor(reciter, surahNumber);
    if (await outFile.exists() && await outFile.length() > 1024) {
      return outFile;
    }

    final uri = Uri.parse(reciter.urlForSurah(surahNumber));
    final res = await http.get(uri).timeout(const Duration(seconds: 35));
    if (res.statusCode != 200 || res.bodyBytes.length < 1024) {
      throw HttpException('تعذّر تحميل السورة (${res.statusCode})');
    }
    final tmp = File('${outFile.path}.part');
    await tmp.writeAsBytes(res.bodyBytes, flush: true);
    await tmp.rename(outFile.path);
    return outFile;
  }

  Future<File> downloadSurah(
    KidsTeacherReciter reciter,
    int surahNumber,
  ) =>
      downloadSurahStatic(reciter, surahNumber);

  /// يحمّل جميع سور جزء عمّ (78..114) بالتتابع مع دعم الإيقاف المؤقت وتخطّي المحمّل مسبقاً.
  static Future<int> downloadAllJuzAmma({
    required KidsTeacherReciter reciter,
    required bool Function() shouldContinue,
    required void Function(int completedCount, int totalCount, int currentSurah)
        onProgress,
  }) async {
    var done = 0;
    for (var s = juzAmmaFirstSurah; s <= juzAmmaLastSurah; s++) {
      if (!shouldContinue()) break;
      final existing = await cacheFileFor(reciter, s);
      if (await existing.exists() && await existing.length() > 1024) {
        done += 1;
        onProgress(done, juzAmmaCount, s);
        continue;
      }
      onProgress(done, juzAmmaCount, s);
      await downloadSurahStatic(reciter, s);
      done += 1;
      onProgress(done, juzAmmaCount, s);
    }
    return done;
  }

  /// يشغّل السورة من الكاش المحلي إن توفرت، أو عبر البث المباشر مع fallback تلقائي.
  Future<void> playSurah({
    required KidsTeacherReciter reciter,
    required int surahNumber,
    int repeatCount = 1,
  }) async {
    _targetRepeatCount = repeatCount.clamp(1, 5);
    _completedLoops = 0;
    _activeSurahNumber = surahNumber;

    await _player.stop();
    await _player.setVolume(1.0);

    final local = await cacheFileFor(reciter, surahNumber);
    if (await local.exists() && await local.length() > 1024) {
      await _player.setFilePath(local.path);
      unawaited(_player.play());
      onPlaybackChanged?.call();
      return;
    }

    try {
      await _player.setUrl(reciter.urlForSurah(surahNumber));
      unawaited(_player.play());
      onPlaybackChanged?.call();
    } catch (_) {
      final fallback = KidsData.teacherReciters.firstWhere(
        (r) => r.id != reciter.id,
        orElse: () => reciter,
      );
      await _player.setUrl(fallback.urlForSurah(surahNumber));
      unawaited(_player.play());
      onPlaybackChanged?.call();
    }
  }

  Future<void> togglePlayPause() async {
    if (_player.playing) {
      await _player.pause();
    } else {
      unawaited(_player.play());
    }
    onPlaybackChanged?.call();
  }

  Future<void> stop() async {
    await _player.stop();
    _completedLoops = 0;
    onPlaybackChanged?.call();
  }

  Future<void> dispose() async {
    await _stateSub?.cancel();
    await _player.dispose();
  }
}
