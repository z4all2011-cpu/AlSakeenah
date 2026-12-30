import 'dart:io';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../models/reciter.dart';
import '../models/surah.dart';
import 'storage_service.dart';

/// استثناء مخصص للتمييز بين إيقاف/إلغاء المستخدم للتحميل وبين أعطال الشبكة.
class DownloadCancelledException implements Exception {
  final String message;
  const DownloadCancelledException([this.message = 'تم إيقاف التحميل']);

  @override
  String toString() => message;
}

enum AudioSourceOrigin {
  localFolder,
  downloaded,
  onlineStream;

  String get arabicLabel {
    switch (this) {
      case AudioSourceOrigin.localFolder:
        return 'ملف محلي';
      case AudioSourceOrigin.downloaded:
        return 'محمّلة أوفلاين';
      case AudioSourceOrigin.onlineStream:
        return 'بث مباشر';
    }
  }

  bool get isOffline => this != AudioSourceOrigin.onlineStream;
}

class ResolvedAudioSource {
  final Uri uri;
  final AudioSourceOrigin origin;

  const ResolvedAudioSource({
    required this.uri,
    required this.origin,
  });

  bool get isLocalFile => origin.isOffline;
}

/// طبقة خدمات الصوت (Audio Repository):
/// تدعم التشغيل الأونلاين عبر روابط MP3 المباشرة،
/// والتشغيل الأوفلاين التلقائي من السور المحمّلة داخل التطبيق في:
/// `reciters/{reciter_id}/001.mp3` (مع التوافق مع المجلد السابق)،
/// أو من مجلد محلي يختاره المستخدم من ذاكرة الهاتف
/// بالتسمية القياسية مثل "001 - سورة الفاتحة.mp3".
class AudioRepository {
  static const _storageChannel =
      MethodChannel('com.alsakeenah.al_sakeenah/storage');

  final StorageService _storage;
  final Map<String, bool> _cancelledDownloads = {};
  final Map<String, http.Client> _activeClients = {};

  AudioRepository(this._storage);

  String _downloadKey(String reciterId, int surahNumber) =>
      '${reciterId}_$surahNumber';

  /// Canonical per-reciter directory: `<appDocs>/reciters/{reciter_id}/`.
  Future<Directory> _getReciterDir(
    String reciterId, {
    bool createIfMissing = true,
  }) async {
    final baseDir = await getApplicationDocumentsDirectory();
    final dir = Directory(
      '${baseDir.path}${Platform.pathSeparator}reciters${Platform.pathSeparator}$reciterId',
    );
    if (createIfMissing && !await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Legacy download directory kept for seamless backward compatibility.
  Future<Directory> _getLegacyReciterDir(String reciterId) async {
    final baseDir = await getApplicationDocumentsDirectory();
    return Directory(
      '${baseDir.path}${Platform.pathSeparator}quran_audio${Platform.pathSeparator}$reciterId',
    );
  }

  /// Resolves the best available audio source for [reciter] and [surah]:
  /// 1. User-selected local folder (per-reciter, then global)
  /// 2. App-downloaded offline MP3 file (`reciters/{reciter_id}/001.mp3`)
  /// 3. Direct online streaming URL from RecitersConfig
  Future<ResolvedAudioSource> resolveAudioSource(
    Reciter reciter,
    Surah surah,
  ) async {
    final folders = _storage.localFolders;

    // 1a. Check reciter-specific user folder
    final reciterFolder = folders[reciter.id];
    if (reciterFolder != null) {
      final match = await _findMatchingFileInDir(reciterFolder, surah);
      if (match != null) {
        return ResolvedAudioSource(
          uri: Uri.file(match.path),
          origin: AudioSourceOrigin.localFolder,
        );
      }
    }

    // 1b. Check global user folder
    final globalFolder = folders[StorageService.globalFolderKey];
    if (globalFolder != null) {
      final match = await _findMatchingFileInDir(globalFolder, surah);
      if (match != null) {
        return ResolvedAudioSource(
          uri: Uri.file(match.path),
          origin: AudioSourceOrigin.localFolder,
        );
      }
    }

    // 2. Check app-downloaded file
    final downloadedFile = await getDownloadedFile(reciter, surah);
    if (downloadedFile != null) {
      return ResolvedAudioSource(
        uri: Uri.file(downloadedFile.path),
        origin: AudioSourceOrigin.downloaded,
      );
    }

    // 3. Fallback to direct online stream
    return ResolvedAudioSource(
      uri: Uri.parse(reciter.getStreamUrl(surah.number)),
      origin: AudioSourceOrigin.onlineStream,
    );
  }

  /// Searches [dirPath] for standard local filenames:
  /// - "001 - سورة الفاتحة.mp3"
  /// - "001 - الفاتحة.mp3"
  /// - "001.mp3"
  /// - Any .mp3 file starting with the 3-digit padded Surah number ("001...")
  Future<File?> _findMatchingFileInDir(String dirPath, Surah surah) async {
    try {
      final dir = Directory(dirPath);
      if (!await dir.exists()) return null;

      final sep = Platform.pathSeparator;
      final candidates = [
        '$dirPath$sep${surah.standardLocalFileName}',
        '$dirPath$sep${surah.paddedNumber} - ${surah.name}.mp3',
        '$dirPath$sep${surah.paddedNumber}.mp3',
      ];

      for (final path in candidates) {
        final file = File(path);
        if (await file.exists() && await file.length() > 0) {
          return file;
        }
      }

      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        final fileName = entity.uri.pathSegments.isNotEmpty
            ? entity.uri.pathSegments.last
            : entity.path.split(Platform.pathSeparator).last;
        final lower = fileName.toLowerCase();
        if (lower.endsWith('.mp3') &&
            (lower.startsWith('${surah.paddedNumber} ') ||
                lower.startsWith('${surah.paddedNumber}-') ||
                lower.startsWith('${surah.paddedNumber}_') ||
                lower == '${surah.paddedNumber}.mp3')) {
          if (await entity.length() > 0) return entity;
        }
      }
    } catch (_) {
      // Directory unreadable or permission missing; safely fall back
    }
    return null;
  }

  Future<File?> getDownloadedFile(Reciter reciter, Surah surah) async {
    try {
      final dir = await _getReciterDir(reciter.id, createIfMissing: false);
      final canonical = File(
        '${dir.path}${Platform.pathSeparator}${surah.paddedNumber}.mp3',
      );
      if (await canonical.exists() && await canonical.length() > 0) {
        return canonical;
      }

      // Check legacy filename for backward compatibility
      final legacyDir = await _getLegacyReciterDir(reciter.id);
      final legacyFile = File(
        '${legacyDir.path}${Platform.pathSeparator}${surah.standardLocalFileName}',
      );
      if (await legacyFile.exists() && await legacyFile.length() > 0) {
        return legacyFile;
      }
    } catch (_) {}
    return null;
  }

  /// Scans a directory and returns all Surah numbers (1..114) with non-empty MP3 files.
  Future<Set<int>> _scanDirForSurahNumbers(Directory dir) async {
    final found = <int>{};
    try {
      if (!await dir.exists()) return found;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is File && entity.path.toLowerCase().endsWith('.mp3')) {
          final name = entity.path.split(Platform.pathSeparator).last;
          final match = RegExp(r'^(\d{3})').firstMatch(name);
          if (match != null) {
            final num = int.tryParse(match.group(1)!);
            if (num != null && num >= 1 && num <= 114) {
              if (await entity.length() > 0) {
                found.add(num);
              }
            }
          }
        }
      }
    } catch (_) {}
    return found;
  }

  /// Returns Surah numbers downloaded inside the app for [reciter]
  /// (excluding external user-picked local folders).
  Future<Set<int>> getDownloadedSurahNumbers(Reciter reciter) async {
    final result = <int>{};
    final canonicalDir =
        await _getReciterDir(reciter.id, createIfMissing: false);
    result.addAll(await _scanDirForSurahNumbers(canonicalDir));
    final legacyDir = await _getLegacyReciterDir(reciter.id);
    result.addAll(await _scanDirForSurahNumbers(legacyDir));
    return result;
  }

  /// Returns all Surah numbers currently available offline (app-downloaded OR in local folder).
  Future<Set<int>> getOfflineAvailableSurahs(
    Reciter reciter,
    List<Surah> surahs,
  ) async {
    final available = await getDownloadedSurahNumbers(reciter);

    // Also include files from configured user local folders
    final folders = _storage.localFolders;
    for (final folderPath in [
      folders[reciter.id],
      folders[StorageService.globalFolderKey],
    ]) {
      if (folderPath == null) continue;
      available.addAll(await _scanDirForSurahNumbers(Directory(folderPath)));
    }

    return available;
  }

  /// Downloads a Surah MP3 to `reciters/{reciter_id}/{001}.mp3` with live progress [0.0..1.0].
  /// Uses a `.part` temporary file and atomic rename so interrupted downloads never corrupt files.
  Future<File> downloadSurah(
    Reciter reciter,
    Surah surah, {
    void Function(double progress)? onProgress,
  }) async {
    final key = _downloadKey(reciter.id, surah.number);
    _cancelledDownloads[key] = false;

    final dir = await _getReciterDir(reciter.id, createIfMissing: true);
    final finalFile = File(
      '${dir.path}${Platform.pathSeparator}${surah.paddedNumber}.mp3',
    );
    final tempFile = File('${finalFile.path}.part');

    final client = http.Client();
    _activeClients[key] = client;
    IOSink? sink;
    try {
      final request = http.Request(
        'GET',
        Uri.parse(reciter.getStreamUrl(surah.number)),
      );
      final response = await client
          .send(request)
          .timeout(const Duration(seconds: 30));

      if (_cancelledDownloads[key] == true) {
        throw const DownloadCancelledException();
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'فشل تحميل السورة (رمز الخطأ ${response.statusCode})',
        );
      }

      final totalBytes = response.contentLength ?? 0;
      var receivedBytes = 0;
      final fileSink = tempFile.openWrite();
      sink = fileSink;

      await for (final chunk in response.stream) {
        if (_cancelledDownloads[key] == true) {
          await fileSink.close();
          sink = null;
          if (await tempFile.exists()) await tempFile.delete();
          throw const DownloadCancelledException();
        }
        fileSink.add(chunk);
        receivedBytes += chunk.length;
        if (totalBytes > 0 && onProgress != null) {
          onProgress((receivedBytes / totalBytes).clamp(0.0, 1.0));
        }
      }

      await fileSink.flush();
      await fileSink.close();
      sink = null;

      if (_cancelledDownloads[key] == true) {
        if (await tempFile.exists()) await tempFile.delete();
        throw const DownloadCancelledException();
      }

      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      await tempFile.rename(finalFile.path);
      onProgress?.call(1.0);
      return finalFile;
    } catch (e) {
      await sink?.close();
      if (await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
      if (_cancelledDownloads[key] == true && e is! DownloadCancelledException) {
        throw const DownloadCancelledException();
      }
      rethrow;
    } finally {
      _activeClients.remove(key);
      _cancelledDownloads.remove(key);
      client.close();
    }
  }

  void cancelDownload(Reciter reciter, Surah surah) {
    final key = _downloadKey(reciter.id, surah.number);
    _cancelledDownloads[key] = true;
    _activeClients[key]?.close();
  }

  /// Cancels any active downloads belonging to [reciter].
  void cancelAllActiveForReciter(Reciter reciter) {
    final prefix = '${reciter.id}_';
    final matchingKeys = _activeClients.keys
        .where((k) => k.startsWith(prefix))
        .toList();
    for (final key in matchingKeys) {
      _cancelledDownloads[key] = true;
      _activeClients[key]?.close();
    }
  }

  Future<bool> deleteDownloadedSurah(Reciter reciter, Surah surah) async {
    var deleted = false;
    try {
      final dir = await _getReciterDir(reciter.id, createIfMissing: false);
      final canonical = File(
        '${dir.path}${Platform.pathSeparator}${surah.paddedNumber}.mp3',
      );
      if (await canonical.exists()) {
        await canonical.delete();
        deleted = true;
      }

      final legacyDir = await _getLegacyReciterDir(reciter.id);
      final legacyFile = File(
        '${legacyDir.path}${Platform.pathSeparator}${surah.standardLocalFileName}',
      );
      if (await legacyFile.exists()) {
        await legacyFile.delete();
        deleted = true;
      }
    } catch (_) {}
    return deleted;
  }

  /// Deletes every app-downloaded MP3 (and any leftover `.part` files) for [reciter].
  Future<int> deleteAllDownloadsForReciter(Reciter reciter) async {
    cancelAllActiveForReciter(reciter);
    var deletedCount = 0;

    for (final dir in [
      await _getReciterDir(reciter.id, createIfMissing: false),
      await _getLegacyReciterDir(reciter.id),
    ]) {
      try {
        if (!await dir.exists()) continue;
        await for (final entity in dir.list(followLinks: false)) {
          if (entity is File) {
            final lower = entity.path.toLowerCase();
            if (lower.endsWith('.mp3') || lower.endsWith('.part')) {
              await entity.delete();
              if (lower.endsWith('.mp3')) deletedCount++;
            }
          }
        }
      } catch (_) {}
    }

    return deletedCount;
  }

  Future<int> _sumMp3BytesInDir(Directory dir) async {
    var total = 0;
    try {
      if (!await dir.exists()) return 0;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is File && entity.path.toLowerCase().endsWith('.mp3')) {
          total += await entity.length();
        }
      }
    } catch (_) {}
    return total;
  }

  Future<int> getDownloadedBytesForReciter(Reciter reciter) async {
    final canonicalDir =
        await _getReciterDir(reciter.id, createIfMissing: false);
    final legacyDir = await _getLegacyReciterDir(reciter.id);
    return (await _sumMp3BytesInDir(canonicalDir)) +
        (await _sumMp3BytesInDir(legacyDir));
  }

  /// Returns approximate free storage on Android internal storage in bytes, or null if unsupported.
  Future<int?> getAvailableDeviceStorageBytes() async {
    if (!Platform.isAndroid) return null;
    try {
      final result =
          await _storageChannel.invokeMethod<int>('getAvailableBytes');
      return result;
    } catch (_) {
      return null;
    }
  }
}
