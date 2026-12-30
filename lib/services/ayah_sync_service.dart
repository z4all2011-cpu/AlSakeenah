import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../models/reciter.dart';
import '../models/surah_text.dart';

class AyahTiming {
  final int ayahNumber;
  final int startMs;
  final int endMs;

  const AyahTiming({
    required this.ayahNumber,
    required this.startMs,
    required this.endMs,
  });

  Map<String, dynamic> toJson() => {
        'a': ayahNumber,
        's': startMs,
        'e': endMs,
      };

  factory AyahTiming.fromJson(Map<String, dynamic> json) {
    return AyahTiming(
      ayahNumber: (json['a'] as num).toInt(),
      startMs: (json['s'] as num).toInt(),
      endMs: (json['e'] as num).toInt(),
    );
  }
}

class SurahTimingData {
  final List<AyahTiming> timings;
  final int totalDurationMs;
  final bool fromCache;

  const SurahTimingData({
    required this.timings,
    required this.totalDurationMs,
    this.fromCache = false,
  });

  Map<String, dynamic> toJson() => {
        'totalDurationMs': totalDurationMs,
        'timings': timings.map((t) => t.toJson()).toList(),
      };

  factory SurahTimingData.fromJson(
    Map<String, dynamic> json, {
    bool fromCache = false,
  }) {
    final list = (json['timings'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(AyahTiming.fromJson)
        .toList();
    return SurahTimingData(
      timings: list,
      totalDurationMs: (json['totalDurationMs'] as num?)?.toInt() ?? 0,
      fromCache: fromCache,
    );
  }
}

/// خدمة التتبع الصوتي للآيات (Audio-Text Sync):
/// 1. تجلب وتحفظ محلياً توقيتات الآيات الدقيقة من `api.quran.com` للقراء المدعومين
///    (والتي تتطابق ملفاتهم الصوتية على `download.quranicaudio.com` بالملي ثانية دون إزاحة).
/// 2. تتحقق من تطابق مدة الملف الصوتي مع مدة ملف التوقيت (`isExactDurationMatch`) قبل
///    اعتماد التوقيت المباشر؛ وإلا تستخدم التوزيع النسبي الموزون بعدد أحرف كل آية.
class AyahSyncService {
  static final Map<String, SurahTimingData> _memoryCache = {};

  Future<Directory> _getCacheDir() async {
    final baseDir = await getApplicationDocumentsDirectory();
    final dir = Directory(
      '${baseDir.path}${Platform.pathSeparator}quran_timing_cache',
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _getCacheFile(String reciterId, int surahNumber) async {
    final dir = await _getCacheDir();
    final padded = surahNumber.toString().padLeft(3, '0');
    return File(
      '${dir.path}${Platform.pathSeparator}${reciterId}_$padded.json',
    );
  }

  /// Fetches and caches exact ayah-level timestamps when [reciter] has a
  /// `quranComRecitationId`. Returns null cleanly when unavailable or offline.
  Future<SurahTimingData?> getPreciseTimings(
    Reciter reciter,
    int surahNumber,
  ) async {
    final recitationId = reciter.quranComRecitationId;
    if (recitationId == null) return null;

    final key = '${reciter.id}_$surahNumber';
    final mem = _memoryCache[key];
    if (mem != null) return mem;

    // 1. Check local disk cache
    try {
      final file = await _getCacheFile(reciter.id, surahNumber);
      if (await file.exists() && await file.length() > 0) {
        final raw = await file.readAsString();
        final parsed = SurahTimingData.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
          fromCache: true,
        );
        if (parsed.timings.isNotEmpty) {
          _memoryCache[key] = parsed;
          return parsed;
        }
      }
    } catch (_) {}

    // 2. Fetch from api.quran.com
    try {
      final uri = Uri.parse(
        'https://api.quran.com/api/v4/chapter_recitations/$recitationId/$surahNumber?segments=true',
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return null;

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final audioFile = decoded['audio_file'] as Map<String, dynamic>?;
      final rawTimestamps = audioFile?['timestamps'] as List<dynamic>?;
      if (rawTimestamps == null || rawTimestamps.isEmpty) return null;

      final timings = <AyahTiming>[];
      var maxEnd = 0;
      for (final item in rawTimestamps.whereType<Map<String, dynamic>>()) {
        final verseKey = item['verse_key'] as String? ?? '';
        final parts = verseKey.split(':');
        final ayahNum = parts.length == 2 ? int.tryParse(parts[1]) : null;
        final fromMs = (item['timestamp_from'] as num?)?.toInt();
        final toMs = (item['timestamp_to'] as num?)?.toInt();
        if (ayahNum != null && fromMs != null && toMs != null) {
          timings.add(
            AyahTiming(ayahNumber: ayahNum, startMs: fromMs, endMs: toMs),
          );
          if (toMs > maxEnd) maxEnd = toMs;
        }
      }

      if (timings.isEmpty) return null;
      final data = SurahTimingData(
        timings: timings,
        totalDurationMs: maxEnd,
        fromCache: false,
      );
      _memoryCache[key] = data;

      try {
        final file = await _getCacheFile(reciter.id, surahNumber);
        await file.writeAsString(jsonEncode(data.toJson()));
      } catch (_) {}

      return data;
    } catch (_) {
      return null;
    }
  }
}

/// محلل نقي لتحديد الآية النشطة حالياً والتحقق من تطابق التوقيت الدقيق.
class AyahSyncResolver {
  AyahSyncResolver._();

  /// Returns true when [preciseTimings] is loaded AND the playing audio file's
  /// duration matches the timestamp reference duration within 4% (confirming
  /// it is the exact synchronized recording with zero edition/Bismillah offset).
  static bool isExactDurationMatch({
    required Duration audioDuration,
    required SurahTimingData? preciseTimings,
  }) {
    if (preciseTimings == null || preciseTimings.timings.isEmpty) return false;
    final durMs = audioDuration.inMilliseconds;
    final refMs = preciseTimings.totalDurationMs;
    if (durMs <= 0 || refMs <= 0) return true;
    final diffRatio = (durMs - refMs).abs() / refMs;
    return diffRatio <= 0.04;
  }

  /// Computes which ayah number is currently being recited for [position] / [duration].
  /// Uses exact millisecond lookup when [preciseTimings] matches the audio recording,
  /// otherwise falls back gracefully to character-weighted progress sync.
  static int resolveActiveAyahNumber({
    required SurahText surahText,
    required Duration position,
    required Duration duration,
    SurahTimingData? preciseTimings,
  }) {
    if (surahText.ayahs.isEmpty) return 1;

    final posMs = position.inMilliseconds;
    final durMs = duration.inMilliseconds;

    // 1. Exact millisecond lookup (no artificial scaling when recordings match!)
    if (preciseTimings != null && preciseTimings.timings.isNotEmpty) {
      final exactMatch = isExactDurationMatch(
        audioDuration: duration,
        preciseTimings: preciseTimings,
      );
      final refTotal = preciseTimings.totalDurationMs;
      final lookupMs = exactMatch
          ? posMs
          : ((durMs > 0 && refTotal > 0)
              ? ((posMs / durMs) * refTotal).round()
              : posMs);

      for (final t in preciseTimings.timings) {
        if (lookupMs >= t.startMs && lookupMs < t.endMs) {
          return t.ayahNumber;
        }
      }
      if (lookupMs <= preciseTimings.timings.first.startMs) {
        return preciseTimings.timings.first.ayahNumber;
      }
      return preciseTimings.timings.last.ayahNumber;
    }

    // 2. Character-weighted proportional fallback for reciters without timestamps
    if (durMs <= 0) return surahText.ayahs.first.numberInSurah;

    final leadInMs = (surahText.showBismillahHeader && durMs > 12000) ? 3000 : 0;
    final effectiveDurMs = durMs - leadInMs;
    final effectivePosMs = (posMs - leadInMs).clamp(0, effectiveDurMs);
    final fraction = (effectivePosMs / effectiveDurMs).clamp(0.0, 1.0);

    final weights = _computeAyahWeights(surahText.ayahs);
    final totalWeight = weights.fold<double>(0.0, (a, b) => a + b);
    final targetWeight = fraction * totalWeight;

    var cumulative = 0.0;
    for (var i = 0; i < surahText.ayahs.length; i++) {
      cumulative += weights[i];
      if (targetWeight <= cumulative) {
        return surahText.ayahs[i].numberInSurah;
      }
    }
    return surahText.ayahs.last.numberInSurah;
  }

  /// Computes the exact seek [Duration] inside the full Surah audio ONLY when
  /// exact timestamps are available and match the playing audio.
  static Duration? resolveExactSeekPositionForAyah({
    required int ayahNumber,
    required Duration duration,
    required SurahTimingData? preciseTimings,
  }) {
    if (!isExactDurationMatch(
      audioDuration: duration,
      preciseTimings: preciseTimings,
    )) {
      return null;
    }
    final durMs = duration.inMilliseconds;
    if (durMs <= 0) return null;

    for (final t in preciseTimings!.timings) {
      if (t.ayahNumber == ayahNumber) {
        return Duration(milliseconds: t.startMs.clamp(0, durMs));
      }
    }
    return null;
  }

  static List<double> _computeAyahWeights(List<AyahText> ayahs) {
    final diacritics = RegExp(r'[\u064B-\u065F\u0670]');
    return ayahs.map((a) {
      final baseChars = a.text.replaceAll(diacritics, '').trim().length;
      return (baseChars + 14).toDouble();
    }).toList();
  }
}
