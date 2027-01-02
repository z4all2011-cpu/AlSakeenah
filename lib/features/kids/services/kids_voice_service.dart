import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

/// مصدر الصوت المختار لنطق عبارة أطفال عبر [KidsVoiceService].
enum KidsVoiceSourceKind {
  localFile,
  bundledAsset,
  nativeTts,
}

class KidsVoiceResolvedSource {
  final KidsVoiceSourceKind kind;
  final String? path;

  const KidsVoiceResolvedSource(this.kind, [this.path]);
}

/// طبقة تجريد الصوت لركن «براعم السكينة» (100% أوفلاين):
/// - تدعم معرّفاً صوتياً ثابتاً `voiceKey` (مثل `letter_01`, `dhikr_01`, `puzzle_01`, `story_01`, `praise_01`).
/// - تفحص أولاً وجود تسجيل بشري محلي في الكاش أو `assets/kids/voice/$voiceKey.mp3`
///   وتشغّله فوراً عبر `just_audio`، وإذا لم يتوفر تستخدم Android TTS العربي تلقائياً.
/// - تضم مؤثرات لمس لطيفة غير موسيقية (`pop`, `snap`, `sparkle`) مع خيار كتمها من إعدادات الأهل.
class KidsVoiceService {
  static const MethodChannel _channel =
      MethodChannel('com.alsakeenah.al_sakeenah/kids_tts');

  static bool sfxEnabled = true;

  static bool _handlerRegistered = false;
  static void Function()? _onDoneCallback;
  static void Function()? _onArabicUnavailableCallback;
  static bool _arabicUnavailableNotifiedOnce = false;
  static AudioPlayer? _clipPlayer;
  static Set<String>? _cachedAssetSet;

  static void _ensureHandler() {
    if (_handlerRegistered) return;
    _handlerRegistered = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onTtsStatus') {
        final args = call.arguments;
        final status = args is Map ? args['status']?.toString() : null;
        if (status == 'ready') {
          _arabicUnavailableNotifiedOnce = false;
        } else if (status == 'arabic_unavailable') {
          _notifyArabicUnavailable();
        }
        return;
      }
      if (call.method == 'onSpeakError') {
        if (call.arguments?.toString() == 'arabic_unavailable') {
          _notifyArabicUnavailable();
        }
        final cb = _onDoneCallback;
        _onDoneCallback = null;
        cb?.call();
        return;
      }
      if (call.method == 'onSpeakDone') {
        final cb = _onDoneCallback;
        _onDoneCallback = null;
        cb?.call();
      }
    });
  }

  static void _notifyArabicUnavailable() {
    if (_arabicUnavailableNotifiedOnce) return;
    _arabicUnavailableNotifiedOnce = true;
    _onArabicUnavailableCallback?.call();
  }

  /// المسار القياسي لتسجيل بشري مدمج مستقبلاً داخل أصول التطبيق.
  static String assetPathForVoiceKey(String voiceKey) =>
      'assets/kids/voice/$voiceKey.mp3';

  /// يحدّد مصدر التشغيل وفق أولوية: ملف مخصّص -> كاش محلي -> أصل مدمج -> Android TTS.
  /// دالة قابلة للاختبار مباشرة دون الاعتماد على محرك صوت حقيقي.
  static Future<KidsVoiceResolvedSource> resolveVoiceSource({
    String? voiceKey,
    String? optionalAudioFilePath,
    Future<bool> Function(String filePath)? fileExists,
    Future<bool> Function(String assetPath)? assetExists,
    Future<String?> Function(String voiceKey)? cacheFilePathResolver,
  }) async {
    final checkFile = fileExists ??
        (String path) async => File(path).existsSync() && File(path).lengthSync() > 128;
    final checkAsset = assetExists ?? _hasBundledAsset;

    if (optionalAudioFilePath != null && optionalAudioFilePath.isNotEmpty) {
      if (await checkFile(optionalAudioFilePath)) {
        return KidsVoiceResolvedSource(
          KidsVoiceSourceKind.localFile,
          optionalAudioFilePath,
        );
      }
    }

    if (voiceKey != null && voiceKey.trim().isNotEmpty) {
      final cleanKey = voiceKey.trim();
      final cachedPath = cacheFilePathResolver != null
          ? await cacheFilePathResolver(cleanKey)
          : await _defaultCachedVoicePath(cleanKey);
      if (cachedPath != null && await checkFile(cachedPath)) {
        return KidsVoiceResolvedSource(
          KidsVoiceSourceKind.localFile,
          cachedPath,
        );
      }

      final assetPath = assetPathForVoiceKey(cleanKey);
      if (await checkAsset(assetPath)) {
        return KidsVoiceResolvedSource(
          KidsVoiceSourceKind.bundledAsset,
          assetPath,
        );
      }
    }

    return const KidsVoiceResolvedSource(KidsVoiceSourceKind.nativeTts);
  }

  static Future<String?> _defaultCachedVoicePath(String voiceKey) async {
    try {
      final dir = await getApplicationSupportDirectory();
      return '${dir.path}${Platform.pathSeparator}kids_voice${Platform.pathSeparator}$voiceKey.mp3';
    } catch (_) {
      return null;
    }
  }

  static Future<bool> _hasBundledAsset(String assetPath) async {
    try {
      if (_cachedAssetSet == null) {
        final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
        _cachedAssetSet = manifest.listAssets().toSet();
      }
      return _cachedAssetSet!.contains(assetPath);
    } catch (_) {
      return false;
    }
  }

  /// يفتح إعدادات تحويل النص إلى كلام في أندرويد ليسهل على ولي الأمر تفعيل العربية.
  static Future<void> openTtsSettings() async {
    try {
      await _channel.invokeMethod<bool>('openTtsSettings');
    } catch (_) {}
  }

  /// يعرض إشعاراً لطيفاً لولي الأمر إذا لم تتوفر أي حزمة صوت عربي على الجهاز.
  static void showArabicVoiceGuidance(BuildContext context) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 6),
          content: const Text(
            'لم تُثبّت حزمة الصوت العربي للنطق على هذا الجهاز بعد؛ يمكنك تفعيلها من إعدادات النطق.',
          ),
          action: SnackBarAction(
            label: 'إعدادات النطق',
            onPressed: openTtsSettings,
          ),
        ),
      );
  }

  /// تهيئة كسولة لمحرك SoundPool الأصلي (تُستدعى فقط عند فتح ركن الأطفال).
  static Future<void> preloadSfx() async {
    try {
      await _channel.invokeMethod<bool>('loadSfx');
    } catch (_) {}
  }

  /// تفريغ SoundPool تلقائياً عند مغادرة ركن الأطفال.
  static Future<void> releaseSfx() async {
    try {
      await _channel.invokeMethod<bool>('releaseSfx');
    } catch (_) {}
  }

  /// مؤثرات لمس خشبية دافئة فورية (< 5ms) عبر Android SoundPool:
  static Future<void> playPop() => _playSfx('pop');
  static Future<void> playSnap() => _playSfx('snap');
  static Future<void> playSparkle() => _playSfx('sparkle');

  static Future<void> _playSfx(String name) async {
    if (!sfxEnabled) return;
    try {
      await _channel.invokeMethod<bool>('playSfx', {'name': name});
    } catch (_) {
      // Never interrupt UI or tests if platform channel is absent
    }
  }

  /// ينطق النص العربي المشكول: يفحص أولاً `voiceKey` (ملف كاش أو أصل MP3 بشري)،
  /// وإذا لم يوجد يستخدم Android TTS كبديل سلس.
  static Future<void> speak(
    String text, {
    String? voiceKey,
    double rate = 0.85,
    double pitch = 1.04,
    String? optionalAudioFilePath,
    void Function()? onComplete,
    void Function()? onArabicUnavailable,
  }) async {
    await stop();
    _ensureHandler();
    if (onArabicUnavailable != null) {
      _onArabicUnavailableCallback = onArabicUnavailable;
    }

    final resolved = await resolveVoiceSource(
      voiceKey: voiceKey,
      optionalAudioFilePath: optionalAudioFilePath,
    );

    if (resolved.kind == KidsVoiceSourceKind.localFile &&
        resolved.path != null) {
      try {
        _clipPlayer ??= AudioPlayer();
        await _clipPlayer!.setFilePath(resolved.path!);
        _attachClipCompletion(onComplete);
        unawaited(_clipPlayer!.play());
        return;
      } catch (_) {}
    } else if (resolved.kind == KidsVoiceSourceKind.bundledAsset &&
        resolved.path != null) {
      try {
        _clipPlayer ??= AudioPlayer();
        await _clipPlayer!.setAsset(resolved.path!);
        _attachClipCompletion(onComplete);
        unawaited(_clipPlayer!.play());
        return;
      } catch (_) {}
    }

    _onDoneCallback = onComplete;
    try {
      await _channel.invokeMethod<bool>('speak', {
        'text': text,
        'rate': rate,
        'pitch': pitch,
      });
    } catch (_) {
      final cb = _onDoneCallback;
      _onDoneCallback = null;
      cb?.call();
    }
  }

  static void _attachClipCompletion(void Function()? onComplete) {
    _onDoneCallback = onComplete;
    unawaited(
      _clipPlayer!.playerStateStream
          .firstWhere((s) => s.processingState == ProcessingState.completed)
          .then((_) {
        final cb = _onDoneCallback;
        _onDoneCallback = null;
        cb?.call();
      }),
    );
  }

  /// يوقف النطق أو المقطع الصوتي فوراً.
  static Future<void> stop() async {
    _onDoneCallback = null;
    try {
      await _clipPlayer?.stop();
    } catch (_) {}
    try {
      await _channel.invokeMethod<bool>('stop');
    } catch (_) {}
  }

  /// يتلو قائمة جمل بالتتابع مع إشعار رقم الجملة الحالية لتظليلها في القصة.
  static Future<void> speakSequence(
    List<String> sentences, {
    List<String?>? voiceKeys,
    required bool Function() isActive,
    required void Function(int index) onSentenceStart,
    void Function()? onFinished,
    void Function()? onArabicUnavailable,
  }) async {
    for (var i = 0; i < sentences.length; i++) {
      if (!isActive()) return;
      onSentenceStart(i);
      final completer = Completer<void>();
      final vKey = (voiceKeys != null && i < voiceKeys.length)
          ? voiceKeys[i]
          : null;
      await speak(
        sentences[i],
        voiceKey: vKey,
        onArabicUnavailable: onArabicUnavailable,
        onComplete: () {
          if (!completer.isCompleted) completer.complete();
        },
      );
      await completer.future.timeout(
        const Duration(seconds: 22),
        onTimeout: () {},
      );
      if (!isActive()) return;
      await Future<void>.delayed(const Duration(milliseconds: 220));
    }
    if (isActive()) {
      onFinished?.call();
    }
  }
}
