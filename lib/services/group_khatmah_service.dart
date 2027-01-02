import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import '../config/khatmah_api_config.dart';
import '../models/group_khatmah.dart';

class GroupKhatmahException implements Exception {
  final String message;
  final int? statusCode;
  final bool isConflict;
  final String? currentHolder;

  const GroupKhatmahException(
    this.message, {
    this.statusCode,
    this.isConflict = false,
    this.currentHolder,
  });

  @override
  String toString() => message;
}

/// خدمة «الختمة الجماعية» بدون تسجيل دخول:
/// - تستخدم `http` الموجود مسبقاً في المشروع (بدون إضافة أي مكتبات خارجية).
/// - تحفظ `deviceToken` واسم المشارك وقائمة «ختماتي» وآخر نسخة مخبّأة أوفلاين في SharedPreferences.
/// - تدعم استخراج كود الدعوة تلقائياً من رسائل وروابط واتساب.
class GroupKhatmahService {
  static const _kDeviceToken = 'group_khatmah_device_token_v1';
  static const _kReaderName = 'group_khatmah_reader_name_v1';
  static const _kSavedList = 'group_khatmah_saved_list_v1';
  static const _kCachePrefix = 'group_khatmah_cache_v1_';

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;

  GroupKhatmahService({
    http.Client? client,
    String? baseUrl,
    this.timeout = const Duration(seconds: 15),
  })  : _client = client ?? http.Client(),
        baseUrl = (baseUrl ?? KhatmahApiConfig.baseUrl).replaceAll(
          RegExp(r'/+$'),
          '',
        );

  /// يستخرج كود ختمة صالح (6 أحرف/أرقام واضحة بدون 0/O/1/I) من رابط أو رسالة واتساب أو نص مباشر.
  /// عند [allowDirectLettersOnly] = false (مثل فحص الحافظة) يرفض الكلمات الإنجليزية العادية التي بلا أرقام.
  static String? extractKhatmahCode(
    String? rawInput, {
    bool allowDirectLettersOnly = false,
  }) {
    if (rawInput == null) return null;
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return null;

    // 1. Direct deep link or web invite URL: alsakeenah://khatmah/ABCDEF or /k/ABCDEF
    final urlMatch = RegExp(
      r'(?:alsakeenah://khatmah/|/k/|/api/khatmah/)([A-HJ-NP-Z2-9]{6})\b',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (urlMatch != null) {
      return urlMatch.group(1)!.toUpperCase();
    }

    // 2. Explicit Arabic/English label like "كود الدعوة: ABCDEF" or "الكود: ABCDEF"
    final labeledMatch = RegExp(
      r'(?:كود(?:\s+الدعوة|\s+الختمة)?|الكود|code)\s*[:：\-]?\s*([A-HJ-NP-Z2-9]{6})\b',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (labeledMatch != null) {
      return labeledMatch.group(1)!.toUpperCase();
    }

    // 3. Exact 6-character code entered directly by the user
    final direct = trimmed.toUpperCase().replaceAll(RegExp(r'\s+'), '');
    if (RegExp(r'^[A-HJ-NP-Z2-9]{6}$').hasMatch(direct)) {
      if (allowDirectLettersOnly ||
          (RegExp(r'[A-HJ-NP-Z]').hasMatch(direct) &&
              RegExp(r'[2-9]').hasMatch(direct))) {
        return direct;
      }
      return null;
    }

    // 4. Standalone uppercase 6-char token containing at least one digit & one letter
    for (final m in RegExp(r'\b([A-HJ-NP-Z2-9]{6})\b').allMatches(trimmed)) {
      final token = m.group(1)!;
      final hasLetter = RegExp(r'[A-HJ-NP-Z]').hasMatch(token);
      final hasDigit = RegExp(r'[2-9]').hasMatch(token);
      if (hasLetter && hasDigit) {
        return token;
      }
    }

    return null;
  }

  /// رسالة دعوة عربية منسّقة لمشاركتها عبر واتساب أو أي تطبيق آخر.
  static String buildWhatsAppInviteMessage(GroupKhatmah khatmah) {
    final buffer = StringBuffer()
      ..writeln('﴿ وَفِي ذَٰلِكَ فَلْيَتَنَافَسِ الْمُتَنَافِسُونَ ﴾')
      ..writeln()
      ..writeln('دعوة للمشاركة في ختمة قرآنية جماعية عبر تطبيق السكينة:')
      ..writeln('📖 *${khatmah.title}*');
    if (khatmah.dedication.trim().isNotEmpty) {
      buffer.writeln('🤍 ${khatmah.dedication.trim()}');
    }
    buffer
      ..writeln(
        '📊 الإنجاز حتى الآن: ${khatmah.completedCount} / ${khatmah.partsCount} ${khatmah.unitSingular} (${khatmah.progressPercent}%)',
      )
      ..writeln()
      ..writeln('🔑 كود الدعوة: ${khatmah.code}')
      ..writeln('🔗 رابط المشاركة والانضمام:')
      ..writeln(KhatmahApiConfig.inviteWebUrl(khatmah.code))
      ..writeln()
      ..writeln('تحميل تطبيق السكينة مجاناً بدون إعلانات:')
      ..write(AppConfig.latestReleaseWebUrl);
    return buffer.toString();
  }

  Future<String> getOrCreateDeviceToken() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_kDeviceToken);
    if (existing != null && existing.length >= 16) return existing;

    final rand = Random.secure();
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final token = List.generate(32, (_) => chars[rand.nextInt(chars.length)])
        .join();
    await prefs.setString(_kDeviceToken, token);
    return token;
  }

  Future<String> getSavedReaderName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kReaderName) ?? '';
  }

  Future<void> saveReaderName(String name) async {
    final cleaned = name.trim();
    if (cleaned.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kReaderName, cleaned);
  }

  Future<List<SavedGroupKhatmahEntry>> getSavedKhatmahs() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kSavedList);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      final entries = list
          .whereType<Map<String, dynamic>>()
          .map(SavedGroupKhatmahEntry.fromJson)
          .where((e) => e.code.length == 6)
          .toList()
        ..sort((a, b) => b.lastOpenedAt.compareTo(a.lastOpenedAt));
      return entries;
    } catch (_) {
      return [];
    }
  }

  Future<void> upsertSavedKhatmah(GroupKhatmah khatmah) async {
    final prefs = await SharedPreferences.getInstance();
    final current = await getSavedKhatmahs();
    current.removeWhere((e) => e.code == khatmah.code);
    current.insert(0, SavedGroupKhatmahEntry.fromKhatmah(khatmah));
    if (current.length > 30) {
      current.removeRange(30, current.length);
    }
    await Future.wait([
      prefs.setString(
        _kSavedList,
        jsonEncode(current.map((e) => e.toJson()).toList()),
      ),
      prefs.setString(
        '$_kCachePrefix${khatmah.code}',
        jsonEncode(khatmah.toJson()),
      ),
    ]);
  }

  Future<void> removeSavedKhatmah(String code) async {
    final normalized = code.trim().toUpperCase();
    final prefs = await SharedPreferences.getInstance();
    final current = await getSavedKhatmahs();
    current.removeWhere((e) => e.code == normalized);
    await Future.wait([
      prefs.setString(
        _kSavedList,
        jsonEncode(current.map((e) => e.toJson()).toList()),
      ),
      prefs.remove('$_kCachePrefix$normalized'),
    ]);
  }

  Future<GroupKhatmah?> getCachedKhatmah(String code) async {
    final normalized = code.trim().toUpperCase();
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_kCachePrefix$normalized');
    if (raw == null || raw.isEmpty) return null;
    try {
      return GroupKhatmah.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<GroupKhatmah> createKhatmah({
    required String title,
    String dedication = '',
    required int partsCount,
    required String creatorName,
    String? targetDate,
  }) async {
    final token = await getOrCreateDeviceToken();
    await saveReaderName(creatorName);

    final uri = Uri.parse('$baseUrl/api/khatmah');
    final body = jsonEncode({
      'title': title.trim(),
      'dedication': dedication.trim(),
      'partsCount': partsCount == 60 ? 60 : 30,
      'creatorName': creatorName.trim(),
      if (targetDate != null && targetDate.trim().isNotEmpty)
        'targetDate': targetDate.trim(),
    });

    final response = await _send(
      () => _client.post(
        uri,
        headers: _headers(token),
        body: body,
      ),
    );
    final khatmah = _parseKhatmahResponse(response);
    await upsertSavedKhatmah(khatmah);
    return khatmah;
  }

  Future<GroupKhatmah> fetchKhatmah(String code) async {
    final normalized = code.trim().toUpperCase();
    final token = await getOrCreateDeviceToken();
    final uri = Uri.parse('$baseUrl/api/khatmah/$normalized');

    final response = await _send(
      () => _client.get(uri, headers: _headers(token)),
    );
    final khatmah = _parseKhatmahResponse(response);
    await upsertSavedKhatmah(khatmah);
    return khatmah;
  }

  Future<GroupKhatmah> claimPart({
    required String code,
    required int partNumber,
    required String readerName,
  }) async {
    final normalized = code.trim().toUpperCase();
    final token = await getOrCreateDeviceToken();
    await saveReaderName(readerName);

    final uri =
        Uri.parse('$baseUrl/api/khatmah/$normalized/parts/$partNumber/claim');
    final response = await _send(
      () => _client.post(
        uri,
        headers: _headers(token),
        body: jsonEncode({'readerName': readerName.trim()}),
      ),
    );
    final khatmah = _parseKhatmahResponse(response);
    await upsertSavedKhatmah(khatmah);
    return khatmah;
  }

  Future<GroupKhatmah> completePart({
    required String code,
    required int partNumber,
  }) async {
    final normalized = code.trim().toUpperCase();
    final token = await getOrCreateDeviceToken();

    final uri = Uri.parse(
      '$baseUrl/api/khatmah/$normalized/parts/$partNumber/complete',
    );
    final response = await _send(
      () => _client.post(uri, headers: _headers(token)),
    );
    final khatmah = _parseKhatmahResponse(response);
    await upsertSavedKhatmah(khatmah);
    return khatmah;
  }

  Future<GroupKhatmah> releasePart({
    required String code,
    required int partNumber,
  }) async {
    final normalized = code.trim().toUpperCase();
    final token = await getOrCreateDeviceToken();

    final uri = Uri.parse(
      '$baseUrl/api/khatmah/$normalized/parts/$partNumber/release',
    );
    final response = await _send(
      () => _client.post(uri, headers: _headers(token)),
    );
    final khatmah = _parseKhatmahResponse(response);
    await upsertSavedKhatmah(khatmah);
    return khatmah;
  }

  Map<String, String> _headers(String token) => {
        'Content-Type': 'application/json; charset=utf-8',
        'X-Device-Token': token,
      };

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(timeout);
    } on GroupKhatmahException {
      rethrow;
    } catch (_) {
      throw const GroupKhatmahException(
        'تعذّر الاتصال بخادم الختمة الجماعية. تحقّق من الاتصال بالإنترنت وحاول مجدداً.',
      );
    }
  }

  GroupKhatmah _parseKhatmahResponse(http.Response response) {
    Map<String, dynamic> decoded = const {};
    try {
      final bodyText = utf8.decode(response.bodyBytes);
      final raw = jsonDecode(bodyText);
      if (raw is Map<String, dynamic>) decoded = raw;
    } catch (_) {}

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final rawKhatmah = decoded['khatmah'];
      if (rawKhatmah is Map<String, dynamic>) {
        return GroupKhatmah.fromJson(rawKhatmah);
      }
      throw const GroupKhatmahException('استجابة غير متوقعة من الخادم.');
    }

    final serverMessage = decoded['message'] as String?;
    if (response.statusCode == 409) {
      throw GroupKhatmahException(
        serverMessage ?? 'سبقك مشارك آخر إلى حجز هذا الجزء.',
        statusCode: 409,
        isConflict: true,
        currentHolder: decoded['currentHolder'] as String?,
      );
    }

    throw GroupKhatmahException(
      serverMessage ?? 'تعذّر إتمام الطلب (رمز ${response.statusCode}).',
      statusCode: response.statusCode,
    );
  }
}
