import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// مصادر التفسير المدعومة في تطبيق السكينة (مع كاش محلي مستقل لكل تفسير).
class TafsirEdition {
  final String id;
  final String name;
  final String shortLabel;

  const TafsirEdition({
    required this.id,
    required this.name,
    required this.shortLabel,
  });

  static const String muyassarId = 'muyassar';
  static const String saadiId = 'saadi';

  static const TafsirEdition muyassar = TafsirEdition(
    id: muyassarId,
    name: 'التفسير الميسّر',
    shortLabel: 'الميسّر',
  );

  static const TafsirEdition saadi = TafsirEdition(
    id: saadiId,
    name: 'تفسير السعدي',
    shortLabel: 'السعدي',
  );

  static const List<TafsirEdition> all = [muyassar, saadi];

  static TafsirEdition byId(String id) {
    return id == saadiId ? saadi : muyassar;
  }
}

/// استثناء مخصص لحالات عدم توفر الإنترنت أو تعذّر جلب التفسير لغير السور المحفوظة.
class TafsirFetchException implements Exception {
  final String message;
  const TafsirFetchException(this.message);

  @override
  String toString() => message;
}

/// نموذج تفسير سورة كاملة مفهرساً حسب رقم الآية داخل السورة ونوع التفسير.
class SurahTafsir {
  final int surahNumber;
  final String tafsirId;
  final String sourceName;
  final Map<int, String> ayahs;
  final bool fromCache;

  const SurahTafsir({
    required this.surahNumber,
    this.tafsirId = TafsirEdition.muyassarId,
    this.sourceName = 'التفسير الميسّر',
    required this.ayahs,
    this.fromCache = false,
  });

  String? textForAyah(int ayahNumber) => ayahs[ayahNumber];

  SurahTafsir copyWith({bool? fromCache}) {
    return SurahTafsir(
      surahNumber: surahNumber,
      tafsirId: tafsirId,
      sourceName: sourceName,
      ayahs: ayahs,
      fromCache: fromCache ?? this.fromCache,
    );
  }

  Map<String, dynamic> toJson() => {
        'surahNumber': surahNumber,
        'tafsirId': tafsirId,
        'sourceName': sourceName,
        'ayahs': ayahs.map((k, v) => MapEntry(k.toString(), v)),
      };

  factory SurahTafsir.fromCacheJson(
    Map<String, dynamic> json, {
    String? fallbackTafsirId,
    bool fromCache = true,
  }) {
    final rawAyahs = json['ayahs'] as Map<String, dynamic>? ?? const {};
    final parsed = <int, String>{};
    for (final entry in rawAyahs.entries) {
      final num = int.tryParse(entry.key);
      final text = entry.value?.toString().trim() ?? '';
      if (num != null && num > 0 && text.isNotEmpty) {
        parsed[num] = text;
      }
    }
    final resolvedId =
        json['tafsirId'] as String? ?? fallbackTafsirId ?? TafsirEdition.muyassarId;
    final edition = TafsirEdition.byId(resolvedId);
    return SurahTafsir(
      surahNumber: json['surahNumber'] as int? ?? 1,
      tafsirId: edition.id,
      sourceName: json['sourceName'] as String? ?? edition.name,
      ayahs: parsed,
      fromCache: fromCache,
    );
  }

  /// يحلل استجابة `https://api.alquran.cloud/v1/surah/{n}/ar.muyassar`.
  factory SurahTafsir.fromAlQuranCloudJson(
    Map<String, dynamic> decoded, {
    int? fallbackSurahNumber,
    String tafsirId = TafsirEdition.muyassarId,
  }) {
    final data = decoded['data'] as Map<String, dynamic>?;
    if (data == null) {
      throw const FormatException('بيانات التفسير غير صالحة');
    }
    final surahNum = data['number'] as int? ?? fallbackSurahNumber ?? 1;
    final rawList = data['ayahs'] as List<dynamic>? ?? const [];
    final map = <int, String>{};
    for (final item in rawList) {
      if (item is Map<String, dynamic>) {
        final numInSurah = item['numberInSurah'] as int?;
        final text = (item['text'] as String? ?? '').trim();
        if (numInSurah != null && numInSurah > 0 && text.isNotEmpty) {
          map[numInSurah] = text;
        }
      }
    }
    if (map.isEmpty) {
      throw const FormatException('لم يُعثر على نصوص تفسير لهذه السورة');
    }
    final edition = TafsirEdition.byId(tafsirId);
    return SurahTafsir(
      surahNumber: surahNum,
      tafsirId: edition.id,
      sourceName: edition.name,
      ayahs: map,
      fromCache: false,
    );
  }

  /// يحلل استجابة `spa5k/tafsir_api` (تفسير السعدي والميسّر الاحتياطي).
  factory SurahTafsir.fromJsDelivrJson(
    dynamic decoded, {
    required int surahNumber,
    String tafsirId = TafsirEdition.muyassarId,
  }) {
    final List<dynamic> list;
    if (decoded is List<dynamic>) {
      list = decoded;
    } else if (decoded is Map<String, dynamic> && decoded['ayahs'] is List) {
      list = decoded['ayahs'] as List<dynamic>;
    } else {
      throw const FormatException('صيغة ملف التفسير غير صالحة');
    }

    final map = <int, String>{};
    for (final item in list) {
      if (item is Map<String, dynamic>) {
        final num = item['ayah'] as int? ?? item['numberInSurah'] as int?;
        final text = (item['text'] as String? ?? '').trim();
        if (num != null && num > 0 && text.isNotEmpty) {
          map[num] = text;
        }
      }
    }
    if (map.isEmpty) {
      throw const FormatException('لم يُعثر على نصوص تفسير لهذه السورة');
    }
    final edition = TafsirEdition.byId(tafsirId);
    return SurahTafsir(
      surahNumber: surahNumber,
      tafsirId: edition.id,
      sourceName: edition.name,
      ayahs: map,
      fromCache: false,
    );
  }
}

/// خدمة جلب التفسير المتعدد (التفسير الميسّر وتفسير السعدي) على مستوى السورة كاملة
/// مع كاش محلي مستقل لكل تفسير: `tafsir_cache/{tafsirId}/{surahNumber}.json`.
class TafsirService {
  static const String _alQuranApiBase = 'https://api.alquran.cloud/v1/surah';
  static const String _jsDelivrMuyassarBase =
      'https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@main/tafsir/ar-tafsir-muyassar';
  static const String _jsDelivrSaadiBase =
      'https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@main/tafsir/ar-tafseer-al-saddi';
  static const String _githubRawSaadiBase =
      'https://raw.githubusercontent.com/spa5k/tafsir_api/main/tafsir/ar-tafseer-al-saddi';

  static final Map<String, SurahTafsir> _memoryCache = {};

  final http.Client? _injectedClient;
  final Future<Directory> Function()? _cacheDirProvider;

  TafsirService({
    http.Client? client,
    this._cacheDirProvider,
  }) : _injectedClient = client;

  bool get _usesDefaultStorage => _cacheDirProvider == null;

  String _memKey(String tafsirId, int surahNumber) => '${tafsirId}_$surahNumber';

  Future<Directory> _getBaseCacheDir() async {
    if (_cacheDirProvider != null) {
      final dir = await _cacheDirProvider();
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    }
    final baseDir = await getApplicationDocumentsDirectory();
    final dir = Directory(
      '${baseDir.path}${Platform.pathSeparator}tafsir_cache',
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// المسار المنفصل لكل تفسير: `tafsir_cache/{tafsirId}/{SSS}.json`.
  Future<File> _getCacheFile(String tafsirId, int surahNumber) async {
    final base = await _getBaseCacheDir();
    final editionDir = Directory(
      '${base.path}${Platform.pathSeparator}$tafsirId',
    );
    if (!await editionDir.exists()) {
      await editionDir.create(recursive: true);
    }
    final padded = surahNumber.toString().padLeft(3, '0');
    return File('${editionDir.path}${Platform.pathSeparator}$padded.json');
  }

  /// مسار v1.3 القديم للتوافق العكسي مع التفسير الميسّر المحفوظ مسبقاً.
  Future<File> _getLegacyMuyassarCacheFile(int surahNumber) async {
    final base = await _getBaseCacheDir();
    final padded = surahNumber.toString().padLeft(3, '0');
    return File('${base.path}${Platform.pathSeparator}muyassar_$padded.json');
  }

  Future<bool> isCached(
    int surahNumber, {
    String tafsirId = TafsirEdition.muyassarId,
  }) async {
    final edition = TafsirEdition.byId(tafsirId);
    if (_usesDefaultStorage &&
        _memoryCache.containsKey(_memKey(edition.id, surahNumber))) {
      return true;
    }
    try {
      final file = await _getCacheFile(edition.id, surahNumber);
      if (await file.exists() && await file.length() > 0) return true;
      if (edition.id == TafsirEdition.muyassarId) {
        final legacy = await _getLegacyMuyassarCacheFile(surahNumber);
        return await legacy.exists() && await legacy.length() > 0;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// يجلب تفسير السورة من الذاكرة، ثم من الكاش المحلي المستقل، ثم من الإنترنت مع الحفظ التلقائي.
  Future<SurahTafsir> getSurahTafsir(
    int surahNumber, {
    String tafsirId = TafsirEdition.muyassarId,
  }) async {
    final edition = TafsirEdition.byId(tafsirId);
    final memKey = _memKey(edition.id, surahNumber);

    // 1. Fast in-memory cache
    if (_usesDefaultStorage) {
      final mem = _memoryCache[memKey];
      if (mem != null) return mem.copyWith(fromCache: true);
    }

    // 2. Persistent disk cache (`tafsir_cache/{tafsirId}/{SSS}.json`)
    try {
      File cacheFile = await _getCacheFile(edition.id, surahNumber);
      if ((!await cacheFile.exists() || await cacheFile.length() == 0) &&
          edition.id == TafsirEdition.muyassarId) {
        final legacy = await _getLegacyMuyassarCacheFile(surahNumber);
        if (await legacy.exists() && await legacy.length() > 0) {
          cacheFile = legacy;
        }
      }

      if (await cacheFile.exists() && await cacheFile.length() > 0) {
        final raw = await cacheFile.readAsString(encoding: utf8);
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final cached = SurahTafsir.fromCacheJson(
          decoded,
          fallbackTafsirId: edition.id,
          fromCache: true,
        );
        if (cached.ayahs.isNotEmpty) {
          if (_usesDefaultStorage) _memoryCache[memKey] = cached;
          return cached;
        }
      }
    } catch (_) {
      // Corrupted cache entry — fall through to network fetch
    }

    // 3. Network fetch based on selected edition
    final client = _injectedClient ?? http.Client();
    final shouldCloseClient = _injectedClient == null;
    try {
      SurahTafsir? fetched;

      if (edition.id == TafsirEdition.saadiId) {
        fetched = await _fetchSaadiFromNetwork(client, surahNumber);
      } else {
        fetched = await _fetchMuyassarFromNetwork(client, surahNumber);
      }

      if (fetched == null) {
        throw TafsirFetchException(
          'تعذّر تحميل ${edition.name}. تأكد من اتصالك بالإنترنت لأول مرة؛ وبعدها سيُحفظ تفسير السورة تلقائياً للعمل بدون إنترنت.',
        );
      }

      if (_usesDefaultStorage) {
        _memoryCache[memKey] = fetched;
      }

      // Persist to dedicated per-edition disk cache
      try {
        final cacheFile = await _getCacheFile(edition.id, surahNumber);
        await cacheFile.writeAsString(
          jsonEncode(fetched.toJson()),
          encoding: utf8,
        );
      } catch (_) {
        // Non-fatal
      }

      return fetched;
    } finally {
      if (shouldCloseClient) {
        client.close();
      }
    }
  }

  Future<SurahTafsir?> _fetchMuyassarFromNetwork(
    http.Client client,
    int surahNumber,
  ) async {
    try {
      final primaryUri = Uri.parse('$_alQuranApiBase/$surahNumber/ar.muyassar');
      final resp =
          await client.get(primaryUri).timeout(const Duration(seconds: 12));
      if (resp.statusCode == 200) {
        final decoded =
            jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
        return SurahTafsir.fromAlQuranCloudJson(
          decoded,
          fallbackSurahNumber: surahNumber,
          tafsirId: TafsirEdition.muyassarId,
        );
      }
    } catch (_) {}

    try {
      final fallbackUri = Uri.parse('$_jsDelivrMuyassarBase/$surahNumber.json');
      final resp =
          await client.get(fallbackUri).timeout(const Duration(seconds: 12));
      if (resp.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
        return SurahTafsir.fromJsDelivrJson(
          decoded,
          surahNumber: surahNumber,
          tafsirId: TafsirEdition.muyassarId,
        );
      }
    } catch (_) {}

    return null;
  }

  Future<SurahTafsir?> _fetchSaadiFromNetwork(
    http.Client client,
    int surahNumber,
  ) async {
    for (final base in const [_jsDelivrSaadiBase, _githubRawSaadiBase]) {
      try {
        final uri = Uri.parse('$base/$surahNumber.json');
        final resp =
            await client.get(uri).timeout(const Duration(seconds: 12));
        if (resp.statusCode == 200) {
          final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
          return SurahTafsir.fromJsDelivrJson(
            decoded,
            surahNumber: surahNumber,
            tafsirId: TafsirEdition.saadiId,
          );
        }
      } catch (_) {}
    }
    return null;
  }
}
