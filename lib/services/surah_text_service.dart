import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../models/surah_text.dart';

/// خدمة جلب نص السور بالرسم العثماني من AlQuran Cloud API
/// مع تخزين مؤقت (Caching) محلي على الجهاز لتعمل السورة لاحقاً بدون إنترنت.
class SurahTextService {
  static const String _apiBase = 'https://api.alquran.cloud/v1/surah';
  static final Map<int, SurahText> _memoryCache = {};

  Future<Directory> _getCacheDir() async {
    final baseDir = await getApplicationDocumentsDirectory();
    final dir = Directory(
      '${baseDir.path}${Platform.pathSeparator}quran_text_cache',
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _getCacheFile(int surahNumber) async {
    final dir = await _getCacheDir();
    final padded = surahNumber.toString().padLeft(3, '0');
    return File('${dir.path}${Platform.pathSeparator}surah_v2_$padded.json');
  }

  /// Returns true if the Surah text is already cached locally on disk.
  Future<bool> isCached(int surahNumber) async {
    if (_memoryCache.containsKey(surahNumber)) return true;
    try {
      final file = await _getCacheFile(surahNumber);
      return await file.exists() && await file.length() > 0;
    } catch (_) {
      return false;
    }
  }

  /// Fetches Surah text from memory cache, then local disk cache, then API.
  Future<SurahText> getSurahText(int surahNumber) async {
    // 1. Fast in-memory cache
    final mem = _memoryCache[surahNumber];
    if (mem != null) {
      return mem.copyWith(fromCache: true);
    }

    // 2. Persistent local disk cache (offline support)
    try {
      final cacheFile = await _getCacheFile(surahNumber);
      if (await cacheFile.exists() && await cacheFile.length() > 0) {
        final raw = await cacheFile.readAsString();
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final cached = SurahText.fromJson(decoded, fromCache: true);
        if (cached.ayahs.isNotEmpty) {
          _memoryCache[surahNumber] = cached;
          return cached;
        }
      }
    } catch (_) {
      // Corrupt cache entry — fall through to re-fetch from API
    }

    // 3. Fetch from AlQuran Cloud API (quran-uthmani)
    final uri = Uri.parse('$_apiBase/$surahNumber/quran-uthmani');
    final response = await http.get(uri).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw HttpException(
        'تعذّر تحميل نص السورة (رمز الاستجابة ${response.statusCode})',
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final data = decoded['data'] as Map<String, dynamic>?;
    if (data == null) {
      throw const FormatException('صيغة بيانات نص السورة غير صالحة');
    }

    final surahText = SurahText.fromAlQuranApi(data);
    _memoryCache[surahNumber] = surahText;

    // Persist to disk cache for future offline reading
    try {
      final cacheFile = await _getCacheFile(surahNumber);
      await cacheFile.writeAsString(jsonEncode(surahText.toJson()));
    } catch (_) {
      // Non-fatal: reading still succeeds even if cache write fails
    }

    return surahText;
  }
}
