import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import '../config/app_config.dart';

class UpdateCancelledException implements Exception {
  const UpdateCancelledException();
  @override
  String toString() => 'تم إلغاء تحميل التحديث';
}

class UpdateIntegrityException implements Exception {
  final String message;
  const UpdateIntegrityException(this.message);
  @override
  String toString() => message;
}

class AppUpdateInfo {
  final String currentVersion;
  final String latestVersion;
  final String tagName;
  final String releaseNotes;
  final String apkDownloadUrl;
  final String apkFileName;
  final int apkSizeBytes;
  final String? expectedSha256;
  final DateTime? publishedAt;

  const AppUpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.tagName,
    required this.releaseNotes,
    required this.apkDownloadUrl,
    required this.apkFileName,
    required this.apkSizeBytes,
    this.expectedSha256,
    this.publishedAt,
  });

  bool get hasSha256Verification =>
      expectedSha256 != null && expectedSha256!.length == 64;
}

enum UpdateCheckStatus {
  upToDate,
  updateAvailable,
  noReleaseYet,
  networkError,
  error,
}

class UpdateCheckResult {
  final UpdateCheckStatus status;
  final String currentVersion;
  final String message;
  final AppUpdateInfo? updateInfo;

  const UpdateCheckResult({
    required this.status,
    required this.currentVersion,
    required this.message,
    this.updateInfo,
  });

  bool get hasUpdate =>
      status == UpdateCheckStatus.updateAvailable && updateInfo != null;
}

enum ApkInstallResult {
  launched,
  permissionRequired,
  failed,
}

/// خدمة التحقق من التحديثات والتحديث المباشر عبر GitHub Releases API
/// مع التحقق الأمني من بصمة SHA-256 قبل فتح مثبّت أندرويد الآمن عبر FileProvider.
class UpdateService {
  static const _installerChannel =
      MethodChannel('com.alsakeenah.al_sakeenah/installer');

  http.Client? _activeDownloadClient;
  bool _downloadCancelled = false;

  Future<String> getCurrentVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return info.version;
    } catch (_) {
      return '1.0.0';
    }
  }

  /// Compares two semantic version strings (e.g. "v1.2.0" vs "1.1.9").
  /// Returns true strictly if [latest] is newer than [current].
  static bool isNewerVersion(String latest, String current) {
    final l = _parseSemVer(latest);
    final c = _parseSemVer(current);

    final maxLen = l.numbers.length > c.numbers.length
        ? l.numbers.length
        : c.numbers.length;

    for (var i = 0; i < maxLen; i++) {
      final lv = i < l.numbers.length ? l.numbers[i] : 0;
      final cv = i < c.numbers.length ? c.numbers[i] : 0;
      if (lv != cv) return lv > cv;
    }

    // Same core numbers: stable release (no prerelease) is newer than prerelease
    if (l.preRelease == null && c.preRelease != null) return true;
    if (l.preRelease != null && c.preRelease == null) return false;
    if (l.preRelease != null && c.preRelease != null) {
      return l.preRelease!.compareTo(c.preRelease!) > 0;
    }
    return false;
  }

  /// Determines whether the automatic startup update dialog should appear.
  /// Returns true only when [latestVersion] is newer than [currentVersion]
  /// AND strictly newer than any previously [dismissedVersion] chosen by the user.
  static bool shouldShowAutoUpdatePrompt({
    required String latestVersion,
    required String currentVersion,
    String? dismissedVersion,
  }) {
    if (!isNewerVersion(latestVersion, currentVersion)) return false;
    final dismissed = dismissedVersion?.trim();
    if (dismissed == null || dismissed.isEmpty) return true;
    return isNewerVersion(latestVersion, dismissed);
  }

  static _ParsedVersion _parseSemVer(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('v') || cleaned.startsWith('V')) {
      cleaned = cleaned.substring(1);
    }
    // Strip build metadata (+12)
    final plusIdx = cleaned.indexOf('+');
    if (plusIdx >= 0) {
      cleaned = cleaned.substring(0, plusIdx);
    }
    String? preRelease;
    final dashIdx = cleaned.indexOf('-');
    if (dashIdx >= 0) {
      preRelease = cleaned.substring(dashIdx + 1).trim();
      cleaned = cleaned.substring(0, dashIdx);
    }
    final nums = cleaned
        .split('.')
        .map((part) => int.tryParse(part.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
    return _ParsedVersion(nums, preRelease);
  }

  /// Extracts a 64-character lowercase SHA-256 hex digest from a `SHA256SUMS.txt`
  /// file or GitHub release notes body, preferring a line matching [apkFileName].
  static String? parseSha256FromText(String text, {String? apkFileName}) {
    final lines = const LineSplitter().convert(text);
    final sumLineRegex = RegExp(r'^\s*([a-fA-F0-9]{64})\s+\*?(.+?)\s*$');
    final targetLower = apkFileName?.toLowerCase();

    String? firstValidSum;
    for (final line in lines) {
      final match = sumLineRegex.firstMatch(line);
      if (match != null) {
        final hash = match.group(1)!.toLowerCase();
        final fileToken = match.group(2)!.trim().toLowerCase();
        firstValidSum ??= hash;
        if (targetLower != null &&
            (fileToken == targetLower || fileToken.endsWith('/$targetLower'))) {
          return hash;
        }
      }
    }

    // Explicit labeled SHA-256 inside release notes (e.g. "SHA-256: <64-hex>")
    final labeledRegex = RegExp(
      r'sha[\-_ ]?256\s*[:=\-]?\s*`?([a-fA-F0-9]{64})`?',
      caseSensitive: false,
    );
    final labeledMatch = labeledRegex.firstMatch(text);
    if (labeledMatch != null) {
      return labeledMatch.group(1)!.toLowerCase();
    }

    if (firstValidSum != null) return firstValidSum;

    // Standalone 64-hex file (e.g. app-release.apk.sha256)
    final trimmed = text.trim();
    if (RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(trimmed)) {
      return trimmed.toLowerCase();
    }
    return null;
  }

  /// Computes the streaming SHA-256 hex digest of [file] with minimal memory usage.
  static Future<String> computeFileSha256(File file) async {
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString().toLowerCase();
  }

  /// Verifies that [file]'s SHA-256 matches [expectedHex] (case-insensitive).
  static Future<bool> verifyFileSha256(File file, String expectedHex) async {
    final actual = await computeFileSha256(file);
    return actual == expectedHex.trim().toLowerCase();
  }

  /// Queries GitHub Releases API (`releases/latest`) and compares with installed version.
  Future<UpdateCheckResult> checkForUpdate() async {
    final currentVersion = await getCurrentVersion();

    try {
      final response = await http.get(
        Uri.parse(AppConfig.latestReleaseApiUrl),
        headers: const {
          'Accept': 'application/vnd.github+json',
          'User-Agent': AppConfig.userAgent,
        },
      ).timeout(const Duration(seconds: 12));

      if (response.statusCode == 404) {
        return UpdateCheckResult(
          status: UpdateCheckStatus.noReleaseYet,
          currentVersion: currentVersion,
          message:
              'أنت تستخدم الإصدار الحالي ($currentVersion) — لم يتم نشر إصدارات أحدث على GitHub بعد.',
        );
      }

      if (response.statusCode == 403) {
        return UpdateCheckResult(
          status: UpdateCheckStatus.error,
          currentVersion: currentVersion,
          message: 'تم تجاوز حد الطلبات المؤقت لخادم GitHub. يرجى المحاولة بعد قليل.',
        );
      }

      if (response.statusCode != 200) {
        return UpdateCheckResult(
          status: UpdateCheckStatus.error,
          currentVersion: currentVersion,
          message:
              'تعذّر التحقق من التحديثات حالياً (رمز الاستجابة ${response.statusCode}).',
        );
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final tagName = (data['tag_name'] as String? ?? '').trim();
      if (tagName.isEmpty) {
        return UpdateCheckResult(
          status: UpdateCheckStatus.noReleaseYet,
          currentVersion: currentVersion,
          message: 'التطبيق محدّث إلى آخر إصدار ($currentVersion).',
        );
      }

      final normalizedLatest = tagName.startsWith('v') || tagName.startsWith('V')
          ? tagName.substring(1)
          : tagName;

      if (!isNewerVersion(tagName, currentVersion)) {
        return UpdateCheckResult(
          status: UpdateCheckStatus.upToDate,
          currentVersion: currentVersion,
          message: 'التطبيق محدّث إلى آخر إصدار ($currentVersion).',
        );
      }

      final assets = (data['assets'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();

      final apkAsset = _pickBestApkAsset(assets);
      if (apkAsset == null) {
        return UpdateCheckResult(
          status: UpdateCheckStatus.noReleaseYet,
          currentVersion: currentVersion,
          message:
              'تم العثور على إصدار ($tagName) لكن لم يُرفق ملف APK بعد.',
        );
      }

      final apkFileName = apkAsset['name'] as String? ?? 'app-release.apk';
      final apkUrl = apkAsset['browser_download_url'] as String? ?? '';
      final apkSize = (apkAsset['size'] as num?)?.toInt() ?? 0;
      final releaseNotes = (data['body'] as String? ?? '').trim();
      final publishedAt = DateTime.tryParse(
        data['published_at'] as String? ?? '',
      );

      // Look for SHA-256 in a checksum asset first, then in release notes
      String? expectedSha256;
      final shaAsset = _findChecksumAsset(assets, apkFileName);
      if (shaAsset != null) {
        final shaUrl = shaAsset['browser_download_url'] as String?;
        if (shaUrl != null && shaUrl.isNotEmpty) {
          try {
            final shaResp = await http.get(
              Uri.parse(shaUrl),
              headers: const {'User-Agent': AppConfig.userAgent},
            ).timeout(const Duration(seconds: 10));
            if (shaResp.statusCode == 200) {
              expectedSha256 = parseSha256FromText(
                shaResp.body,
                apkFileName: apkFileName,
              );
            }
          } catch (_) {}
        }
      }
      expectedSha256 ??= parseSha256FromText(
        releaseNotes,
        apkFileName: apkFileName,
      );

      return UpdateCheckResult(
        status: UpdateCheckStatus.updateAvailable,
        currentVersion: currentVersion,
        message: 'يتوفر إصدار جديد ($tagName)',
        updateInfo: AppUpdateInfo(
          currentVersion: currentVersion,
          latestVersion: normalizedLatest,
          tagName: tagName,
          releaseNotes: releaseNotes,
          apkDownloadUrl: apkUrl,
          apkFileName: apkFileName,
          apkSizeBytes: apkSize,
          expectedSha256: expectedSha256,
          publishedAt: publishedAt,
        ),
      );
    } on SocketException {
      return UpdateCheckResult(
        status: UpdateCheckStatus.networkError,
        currentVersion: currentVersion,
        message: 'تعذّر الاتصال بالإنترنت للتحقق من التحديثات.',
      );
    } on TimeoutException {
      return UpdateCheckResult(
        status: UpdateCheckStatus.networkError,
        currentVersion: currentVersion,
        message: 'انتهت مهلة الاتصال بخادم التحديثات. يرجى المحاولة لاحقاً.',
      );
    } catch (_) {
      return UpdateCheckResult(
        status: UpdateCheckStatus.error,
        currentVersion: currentVersion,
        message: 'حدث خطأ غير متوقع أثناء فحص التحديثات.',
      );
    }
  }

  Map<String, dynamic>? _pickBestApkAsset(List<Map<String, dynamic>> assets) {
    final apks = assets.where((a) {
      final name = (a['name'] as String? ?? '').toLowerCase();
      return name.endsWith('.apk');
    }).toList();
    if (apks.isEmpty) return null;
    if (apks.length == 1) return apks.first;

    // Prefer arm64 split APK, then universal/app-release, then first APK
    for (final a in apks) {
      final name = (a['name'] as String? ?? '').toLowerCase();
      if (name.contains(AppConfig.preferredAbiKeyword)) return a;
    }
    for (final a in apks) {
      final name = (a['name'] as String? ?? '').toLowerCase();
      if (name.contains('universal') || name == 'app-release.apk') return a;
    }
    return apks.first;
  }

  Map<String, dynamic>? _findChecksumAsset(
    List<Map<String, dynamic>> assets,
    String apkFileName,
  ) {
    final targetSha = '${apkFileName.toLowerCase()}.sha256';
    for (final a in assets) {
      final name = (a['name'] as String? ?? '').toLowerCase();
      if (name == targetSha) return a;
    }
    for (final a in assets) {
      final name = (a['name'] as String? ?? '').toLowerCase();
      if (name == 'sha256sums.txt' ||
          name == 'sha256.txt' ||
          name.endsWith('.sha256') ||
          name.contains('sha256')) {
        return a;
      }
    }
    return null;
  }

  /// Downloads the APK into `<cacheDir>/updates/` and verifies its SHA-256 digest
  /// (when provided in the release) before returning the verified file.
  Future<File> downloadAndVerifyUpdate(
    AppUpdateInfo info, {
    required void Function(int receivedBytes, int totalBytes) onProgress,
    void Function()? onVerifying,
  }) async {
    _downloadCancelled = false;
    final cacheDir = await getTemporaryDirectory();
    final updatesDir = Directory(
      '${cacheDir.path}${Platform.pathSeparator}updates',
    );
    if (!await updatesDir.exists()) {
      await updatesDir.create(recursive: true);
    }

    // Sanitize filename to prevent path traversal
    final safeName = info.apkFileName.replaceAll(RegExp(r'[^\w\.\-]'), '_');
    final finalFile = File('${updatesDir.path}${Platform.pathSeparator}$safeName');
    final tempFile = File('${finalFile.path}.part');

    final client = http.Client();
    _activeDownloadClient = client;
    IOSink? sink;

    try {
      final request = http.Request('GET', Uri.parse(info.apkDownloadUrl))
        ..headers['User-Agent'] = AppConfig.userAgent;

      final response = await client
          .send(request)
          .timeout(const Duration(seconds: 30));

      if (_downloadCancelled) throw const UpdateCancelledException();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'فشل تحميل التحديث (رمز الخطأ ${response.statusCode})',
        );
      }

      final totalBytes = response.contentLength ?? info.apkSizeBytes;
      var receivedBytes = 0;
      final fileSink = tempFile.openWrite();
      sink = fileSink;

      await for (final chunk in response.stream) {
        if (_downloadCancelled) {
          await fileSink.close();
          sink = null;
          if (await tempFile.exists()) await tempFile.delete();
          throw const UpdateCancelledException();
        }
        fileSink.add(chunk);
        receivedBytes += chunk.length;
        onProgress(receivedBytes, totalBytes);
      }

      await fileSink.flush();
      await fileSink.close();
      sink = null;

      if (_downloadCancelled) {
        if (await tempFile.exists()) await tempFile.delete();
        throw const UpdateCancelledException();
      }

      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      await tempFile.rename(finalFile.path);

      // Verify SHA-256 integrity before ever invoking Android's package installer
      if (info.hasSha256Verification) {
        onVerifying?.call();
        final isValid = await verifyFileSha256(finalFile, info.expectedSha256!);
        if (!isValid) {
          if (await finalFile.exists()) {
            await finalFile.delete();
          }
          throw const UpdateIntegrityException(
            'فشل التحقق الأمني من بصمة SHA-256 لملف التحديث. تم حذف الملف حفاظاً على أمان جهازك.',
          );
        }
      }

      return finalFile;
    } catch (e) {
      await sink?.close();
      if (await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
      if (_downloadCancelled && e is! UpdateCancelledException) {
        throw const UpdateCancelledException();
      }
      rethrow;
    } finally {
      _activeDownloadClient = null;
      client.close();
    }
  }

  void cancelDownload() {
    _downloadCancelled = true;
    _activeDownloadClient?.close();
  }

  /// Launches Android's secure FileProvider package installer for [apkFile].
  Future<ApkInstallResult> triggerAndroidInstall(File apkFile) async {
    if (!Platform.isAndroid) return ApkInstallResult.failed;
    try {
      final res = await _installerChannel.invokeMethod<String>(
        'installApk',
        {'path': apkFile.path},
      );
      if (res == 'launched') return ApkInstallResult.launched;
      if (res == 'permission_required') {
        return ApkInstallResult.permissionRequired;
      }
      return ApkInstallResult.failed;
    } catch (_) {
      return ApkInstallResult.failed;
    }
  }
}

class _ParsedVersion {
  final List<int> numbers;
  final String? preRelease;

  const _ParsedVersion(this.numbers, this.preRelease);
}
