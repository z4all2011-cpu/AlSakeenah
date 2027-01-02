import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';

class QuietUpdateNotice {
  final String currentVersion;
  final String latestTag;
  final String releaseUrl;

  const QuietUpdateNotice({
    required this.currentVersion,
    required this.latestTag,
    required this.releaseUrl,
  });
}

/// فاحص التحديثات الهادئ للتطبيق الأساسي:
/// - يفحص أحدث إصدار على GitHub بمهلة قصيرة (6 ثوانٍ) ومرة واحدة كل 7 أيام كحد أقصى عبر SharedPreferences.
/// - صامت تماماً عند انقطاع الإنترنت أو أي خطأ ولا يظهر أبداً داخل ركن الأطفال.
class AppUpdateService {
  static const String kLastCheckMs = 'app_quiet_update_last_check_ms_v1';
  static const String kCachedLatestTag = 'app_quiet_update_latest_tag_v1';
  static const Duration checkInterval = Duration(days: 7);

  final http.Client _client;
  final Duration timeout;

  AppUpdateService({
    http.Client? client,
    this.timeout = const Duration(seconds: 6),
  }) : _client = client ?? http.Client();

  /// يقارن رقمَي إصدار دلاليَين (مثلاً `v2.4.0` مقابل `2.3.0`).
  /// يُعيد true فقط إذا كان [latest] أحدث فعلياً من [current].
  static bool isNewerVersion(String latest, String current) {
    final l = _parseParts(latest);
    final c = _parseParts(current);
    final len = l.length > c.length ? l.length : c.length;
    for (var i = 0; i < len; i++) {
      final lv = i < l.length ? l[i] : 0;
      final cv = i < c.length ? c[i] : 0;
      if (lv != cv) return lv > cv;
    }
    return false;
  }

  static List<int> _parseParts(String raw) {
    var s = raw.trim().toLowerCase();
    if (s.startsWith('v')) s = s.substring(1);
    final core = s.split('+').first.split('-').first;
    return core.split('.').map((p) => int.tryParse(p) ?? 0).toList();
  }

  Future<String> _resolveCurrentVersion(String? override) async {
    if (override != null && override.trim().isNotEmpty) return override.trim();
    try {
      final info = await PackageInfo.fromPlatform();
      return info.version;
    } catch (_) {
      return '2.3.0';
    }
  }

  /// يفحص بهدوء إن توفر إصدار أحدث، محترماً فاصل 7 أيام ومُخفياً أي أخطاء شبكة.
  Future<QuietUpdateNotice?> checkQuietly({
    DateTime? now,
    String? currentVersionOverride,
  }) async {
    try {
      final ts = now ?? DateTime.now();
      final prefs = await SharedPreferences.getInstance();
      final current = await _resolveCurrentVersion(currentVersionOverride);

      final lastCheckMs = prefs.getInt(kLastCheckMs) ?? 0;
      final cachedTag = prefs.getString(kCachedLatestTag);

      final elapsed = ts.millisecondsSinceEpoch - lastCheckMs;
      if (lastCheckMs > 0 && elapsed >= 0 && elapsed < checkInterval.inMilliseconds) {
        if (cachedTag != null && isNewerVersion(cachedTag, current)) {
          return QuietUpdateNotice(
            currentVersion: current,
            latestTag: cachedTag,
            releaseUrl: AppConfig.latestReleaseWebUrl,
          );
        }
        return null;
      }

      final response = await _client
          .get(
            Uri.parse(AppConfig.latestReleaseApiUrl),
            headers: const {
              'Accept': 'application/vnd.github+json',
              'User-Agent': AppConfig.userAgent,
            },
          )
          .timeout(timeout);

      await prefs.setInt(kLastCheckMs, ts.millisecondsSinceEpoch);

      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) return null;
      final tagName = (decoded['tag_name'] as String?)?.trim();
      if (tagName == null || tagName.isEmpty) return null;

      await prefs.setString(kCachedLatestTag, tagName);

      if (isNewerVersion(tagName, current)) {
        final htmlUrl =
            (decoded['html_url'] as String?)?.trim() ?? AppConfig.latestReleaseWebUrl;
        return QuietUpdateNotice(
          currentVersion: current,
          latestTag: tagName,
          releaseUrl: htmlUrl,
        );
      }
      return null;
    } catch (_) {
      // Completely silent on offline / timeout / parse error
      return null;
    }
  }
}
