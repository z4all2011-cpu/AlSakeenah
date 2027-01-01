import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// يُجهّز غلاف مشغّل التلاوات (512x512 PNG حقيقي) كملف محلي داخل مجلد دعم التطبيق
/// ليمرّر عبر `Uri.file(...)` في `MediaItem.artUri`، فتقرأه خدمة `audio_service`
/// وتعرضه كصورة حقيقية على شاشة القفل وستارة الإشعارات بدلاً من أيقونة النوتة (♪).
class MediaArtworkService {
  MediaArtworkService._();

  static const String assetPath = 'assets/images/player_artwork.png';
  static const String _cachedFileName = 'player_artwork_v1.png';

  static Uri? _cachedFileUri;
  static Future<Uri?>? _inFlight;

  /// يُعيد `file://.../player_artwork_v1.png` بعد نسخه لمرة واحدة إلى التخزين المحلي.
  static Future<Uri?> ensureArtworkFileUri({
    Future<Directory> Function()? supportDirProvider,
    Future<ByteData> Function(String key)? assetLoader,
  }) {
    if (supportDirProvider == null && assetLoader == null) {
      if (_cachedFileUri != null) {
        return Future<Uri?>.value(_cachedFileUri);
      }
      return _inFlight ??= _materialize(
        supportDirProvider: getApplicationSupportDirectory,
        assetLoader: rootBundle.load,
      ).then((uri) {
        _cachedFileUri = uri;
        _inFlight = null;
        return uri;
      });
    }
    return _materialize(
      supportDirProvider: supportDirProvider ?? getApplicationSupportDirectory,
      assetLoader: assetLoader ?? rootBundle.load,
    );
  }

  static Future<Uri?> _materialize({
    required Future<Directory> Function() supportDirProvider,
    required Future<ByteData> Function(String key) assetLoader,
  }) async {
    try {
      final dir = await supportDirProvider();
      final outFile = File('${dir.path}${Platform.pathSeparator}$_cachedFileName');
      if (!await outFile.exists() || await outFile.length() == 0) {
        final data = await assetLoader(assetPath);
        final bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        await outFile.parent.create(recursive: true);
        await outFile.writeAsBytes(bytes, flush: true);
      }
      return Uri.file(outFile.path);
    } catch (_) {
      return null;
    }
  }

  /// للاستخدام في الاختبارات فقط لإعادة ضبط الذاكرة المؤقتة.
  static void resetCacheForTesting() {
    _cachedFileUri = null;
    _inFlight = null;
  }
}
