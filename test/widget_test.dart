import 'dart:convert';
import 'dart:io';
import 'package:al_sakeenah/config/app_config.dart';
import 'package:al_sakeenah/config/reciters_config.dart';
import 'package:al_sakeenah/data/adhkar_data.dart';
import 'package:al_sakeenah/data/juz_mapping.dart';
import 'package:al_sakeenah/data/surah_info_data.dart';
import 'package:al_sakeenah/data/surahs_data.dart';
import 'package:al_sakeenah/models/group_khatmah.dart';
import 'package:al_sakeenah/models/khatmah_plan.dart';
import 'package:al_sakeenah/models/prayer_settings.dart';
import 'package:al_sakeenah/models/reading_position.dart';
import 'package:al_sakeenah/models/reciter.dart';
import 'package:al_sakeenah/models/reminder_settings.dart';
import 'package:al_sakeenah/models/sleep_timer_mode.dart';
import 'package:al_sakeenah/models/surah.dart';
import 'package:al_sakeenah/models/surah_text.dart';
import 'package:al_sakeenah/providers/audio_provider.dart';
import 'package:al_sakeenah/providers/library_provider.dart';
import 'package:al_sakeenah/providers/theme_provider.dart';
import 'package:al_sakeenah/screens/group_khatmah_detail_screen.dart';
import 'package:al_sakeenah/services/audio_repository.dart';
import 'package:al_sakeenah/services/ayah_audio_service.dart';
import 'package:al_sakeenah/services/ayah_sync_service.dart';
import 'package:al_sakeenah/services/bulk_download_service.dart';
import 'package:al_sakeenah/services/group_khatmah_service.dart';
import 'package:al_sakeenah/services/media_artwork_service.dart';
import 'package:al_sakeenah/services/prayer_times_service.dart';
import 'package:al_sakeenah/services/quran_audio_handler.dart';
import 'package:al_sakeenah/services/storage_service.dart';
import 'package:al_sakeenah/services/tafsir_service.dart';
import 'package:al_sakeenah/services/update_service.dart';
import 'package:al_sakeenah/utils/hijri_date.dart';
import 'package:al_sakeenah/utils/time_formatter.dart';
import 'package:al_sakeenah/widgets/app_drawer.dart';
import 'package:al_sakeenah/widgets/dedication_sheet.dart';
import 'package:al_sakeenah/widgets/mini_player.dart';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubAudioProvider extends ChangeNotifier implements AudioProvider {
  @override
  final Surah? currentSurah;
  @override
  final Reciter? currentReciter;
  @override
  final bool isPlaying;
  @override
  final bool isLoading = false;
  @override
  final bool hasSleepTimer = false;
  @override
  final Duration position = const Duration(seconds: 42);
  @override
  final Duration duration = const Duration(minutes: 4);

  _StubAudioProvider({
    this.currentSurah,
    this.currentReciter,
    this.isPlaying = false,
  });

  @override
  bool get hasActiveSurah => currentSurah != null && currentReciter != null;

  @override
  bool get canPlayNext =>
      currentSurah != null && currentSurah!.number < 114;

  @override
  Future<void> togglePlayPause() async {}

  @override
  Future<void> playNext() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClient extends http.BaseClient {
  final Future<http.Response> Function(Uri url) handler;
  int requestCount = 0;

  _FakeHttpClient(this.handler);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requestCount++;
    final resp = await handler(request.url);
    return http.StreamedResponse(
      Stream<List<int>>.value(resp.bodyBytes),
      resp.statusCode,
      headers: resp.headers,
      request: request,
    );
  }
}

class _FakeAudioRepository extends AudioRepository {
  final Set<int> storedSurahs;
  final List<int> downloadedCalls = [];
  int? failOnSurahNumber;
  void Function(int surahNumber)? onBeforeDownload;

  _FakeAudioRepository(
    super.storage, {
    Set<int>? initialSurahs,
  }) : storedSurahs = Set<int>.from(initialSurahs ?? const {});

  @override
  Future<Set<int>> getDownloadedSurahNumbers(Reciter reciter) async {
    return Set<int>.from(storedSurahs);
  }

  @override
  Future<File> downloadSurah(
    Reciter reciter,
    Surah surah, {
    void Function(double progress)? onProgress,
  }) async {
    onBeforeDownload?.call(surah.number);
    if (failOnSurahNumber == surah.number) {
      throw const SocketException('No internet connection');
    }
    downloadedCalls.add(surah.number);
    onProgress?.call(0.5);
    onProgress?.call(1.0);
    storedSurahs.add(surah.number);
    return File('${surah.paddedNumber}.mp3');
  }

  @override
  void cancelAllActiveForReciter(Reciter reciter) {}
}

void main() {
  group('SurahsData integrity & search', () {
    test('contains all 114 surahs numbered 1..114 with 6236 total ayahs', () {
      expect(SurahsData.allSurahs.length, 114);
      var totalAyahs = 0;
      for (var i = 0; i < 114; i++) {
        final surah = SurahsData.allSurahs[i];
        expect(surah.number, i + 1);
        expect(surah.name.isNotEmpty, isTrue);
        expect(surah.englishName.isNotEmpty, isTrue);
        expect(surah.ayahCount, greaterThan(0));
        totalAyahs += surah.ayahCount;
      }
      expect(totalAyahs, 6236);
    });

    test('formats standard local filenames correctly', () {
      final fatihah = SurahsData.findByNumber(1);
      final nas = SurahsData.findByNumber(114);
      expect(fatihah.standardLocalFileName, '001 - سورة الفاتحة.mp3');
      expect(nas.standardLocalFileName, '114 - سورة الناس.mp3');
      expect(fatihah.revelationType, RevelationType.makki);
      expect(SurahsData.findByNumber(2).revelationType, RevelationType.madani);
    });

    test('searches by Arabic name, normalized hamza, and Western/Arabic digits', () {
      expect(SurahsData.search('الاخلاص').first.number, 112);
      expect(SurahsData.search('سورة البقرة').first.number, 2);
      expect(SurahsData.search('36').first.number, 36);
      expect(SurahsData.search('٣٦').first.number, 36);
      expect(SurahsData.search('الفاتحة').first.number, 1);
    });

    test('searches by English transliterated Surah names', () {
      expect(SurahsData.search('kahf').first.number, 18);
      expect(SurahsData.search('Al-Kahf').first.number, 18);
      expect(SurahsData.search('yasin').first.number, 36);
      expect(SurahsData.search('yaseen').first.number, 36);
      expect(SurahsData.search('baqara').first.number, 2);
      expect(SurahsData.search('fatiha').first.number, 1);
      expect(SurahsData.search('mulk').first.number, 67);
      expect(SurahsData.search('ikhlas').first.number, 112);
    });
  });

  group('AudioProvider repeat & sleep timer logic', () {
    test('disables LoopMode.one when SleepTimerMode.endOfSurah is active (P0-2)', () {
      expect(
        AudioProvider.computeEffectiveLoopOne(
          isRepeatOne: true,
          sleepTimerMode: SleepTimerMode.off,
        ),
        isTrue,
      );
      expect(
        AudioProvider.computeEffectiveLoopOne(
          isRepeatOne: true,
          sleepTimerMode: SleepTimerMode.minutes30,
        ),
        isTrue,
      );
      expect(
        AudioProvider.computeEffectiveLoopOne(
          isRepeatOne: true,
          sleepTimerMode: SleepTimerMode.endOfSurah,
        ),
        isFalse,
      );
      expect(
        AudioProvider.computeEffectiveLoopOne(
          isRepeatOne: false,
          sleepTimerMode: SleepTimerMode.off,
        ),
        isFalse,
      );
    });
  });

  group('SurahInfoData integrity', () {
    test('provides a complete unique revelation order bijection for 1..114', () {
      const order = SurahInfoData.chronologicalSurahNumbers;
      expect(order.length, 114);
      expect(order.toSet().length, 114);
      for (var num = 1; num <= 114; num++) {
        expect(order.contains(num), isTrue);
      }
      expect(SurahInfoData.getRevelationOrder(96), 1);
      expect(SurahInfoData.getRevelationOrder(1), 5);
      expect(SurahInfoData.getRevelationOrder(110), 114);
    });

    test('provides non-empty summaries for all 114 surahs', () {
      for (final surah in SurahsData.allSurahs) {
        expect(SurahInfoData.getSummary(surah).trim().isNotEmpty, isTrue);
      }
    });
  });

  group('SurahText & Mushaf Pages', () {
    test('strips BOM and duplicated leading Bismillah for non-Fatihah surahs', () {
      final ikhlas = SurahText.fromAlQuranApi({
        'number': 112,
        'name': 'سُورَةُ الإِخْلَاصِ',
        'ayahs': [
          {
            'numberInSurah': 1,
            'page': 604,
            'juz': 30,
            'text': 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ قُلْ هُوَ ٱللَّهُ أَحَدٌ',
          },
        ],
      });
      expect(ikhlas.showBismillahHeader, isTrue);
      expect(ikhlas.ayahs.first.text, 'قُلْ هُوَ ٱللَّهُ أَحَدٌ');
      expect(ikhlas.pages.length, 1);
      expect(ikhlas.pages.first.pageNumber, 604);

      final fatihah = SurahText.fromAlQuranApi({
        'number': 1,
        'name': 'سُورَةُ الفَاتِحَةِ',
        'ayahs': [
          {
            'numberInSurah': 1,
            'page': 1,
            'juz': 1,
            'text': '\uFEFFBِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
          },
        ],
      });
      expect(fatihah.showBismillahHeader, isFalse);
      expect(fatihah.ayahs.first.text.contains('\uFEFF'), isFalse);
    });

    test('groups ayahs accurately across multiple Mushaf pages', () {
      const sample = SurahText(
        surahNumber: 18,
        surahName: 'الكهف',
        ayahs: [
          AyahText(numberInSurah: 1, text: 'الحمد لله', page: 293, juz: 15),
          AyahText(numberInSurah: 2, text: 'قيما', page: 293, juz: 15),
          AyahText(numberInSurah: 5, text: 'ما لهم به من علم', page: 294, juz: 15),
        ],
      );
      expect(sample.pages.length, 2);
      expect(sample.pages[0].pageNumber, 293);
      expect(sample.pages[0].isFirstPageOfSurah, isTrue);
      expect(sample.pages[1].pageNumber, 294);
      expect(sample.pages[1].isFirstPageOfSurah, isFalse);
      expect(sample.pageIndexForAyah(5), 1);
    });

    test('converts numbers to Arabic-Indic digits', () {
      expect(SurahText.toArabicDigits(1), '١');
      expect(SurahText.toArabicDigits(286), '٢٨٦');
    });
  });

  group('AyahSyncResolver', () {
    test('uses precise timestamps and scales smoothly across durations', () {
      const surahText = SurahText(
        surahNumber: 1,
        surahName: 'الفاتحة',
        ayahs: [
          AyahText(numberInSurah: 1, text: 'بسم الله الرحمن الرحيم', page: 1),
          AyahText(numberInSurah: 2, text: 'الحمد لله رب العالمين', page: 1),
          AyahText(numberInSurah: 3, text: 'الرحمن الرحيم', page: 1),
        ],
      );
      const timings = SurahTimingData(
        totalDurationMs: 30000,
        timings: [
          AyahTiming(ayahNumber: 1, startMs: 0, endMs: 10000),
          AyahTiming(ayahNumber: 2, startMs: 10000, endMs: 20000),
          AyahTiming(ayahNumber: 3, startMs: 20000, endMs: 30000),
        ],
      );

      final active = AyahSyncResolver.resolveActiveAyahNumber(
        surahText: surahText,
        position: const Duration(seconds: 15),
        duration: const Duration(seconds: 30),
        preciseTimings: timings,
      );
      expect(active, 2);

      final seekPos = AyahSyncResolver.resolveExactSeekPositionForAyah(
        ayahNumber: 3,
        duration: const Duration(seconds: 30),
        preciseTimings: timings,
      );
      expect(seekPos, const Duration(seconds: 20));

      // Duration mismatch (>4%) should disable exact full-surah seek to prevent wrong-ayah jump
      final mismatchedSeek = AyahSyncResolver.resolveExactSeekPositionForAyah(
        ayahNumber: 3,
        duration: const Duration(seconds: 60),
        preciseTimings: timings,
      );
      expect(mismatchedSeek, isNull);
    });

    test('uses character-weighted proportional sync when no precise timings exist', () {
      const surahText = SurahText(
        surahNumber: 1,
        surahName: 'الفاتحة',
        ayahs: [
          AyahText(numberInSurah: 1, text: 'آية قصيرة', page: 1),
          AyahText(
            numberInSurah: 2,
            text: 'هذه آية طويلة جداً تحتوي على كلمات كثيرة لتأخذ وقتاً أطول في التلاوة',
            page: 1,
          ),
        ],
      );

      final early = AyahSyncResolver.resolveActiveAyahNumber(
        surahText: surahText,
        position: const Duration(seconds: 2),
        duration: const Duration(seconds: 60),
      );
      final late = AyahSyncResolver.resolveActiveAyahNumber(
        surahText: surahText,
        position: const Duration(seconds: 40),
        duration: const Duration(seconds: 60),
      );
      expect(early, 1);
      expect(late, 2);
    });
  });

  group('BulkDownloadService', () {
    test('skips already downloaded surahs and toggles wakelock cleanly', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.init();
      final repo = _FakeAudioRepository(storage, initialSurahs: {1, 3});
      final wakelockEvents = <bool>[];
      final service = BulkDownloadService(
        repo,
        toggleWakelock: (enabled) async => wakelockEvents.add(enabled),
      );

      final subset = SurahsData.allSurahs.take(4).toList();
      BulkDownloadState? lastState;
      await service.startOrResume(
        RecitersConfig.defaultReciter,
        surahsOverride: subset,
        onStateChanged: (s) => lastState = s,
      );

      expect(repo.downloadedCalls, [2, 4]);
      expect(lastState?.status, BulkDownloadStatus.completed);
      expect(lastState?.completedCount, 4);
      expect(wakelockEvents.first, isTrue);
      expect(wakelockEvents.last, isFalse);
    });

    test('preserves completed surahs on network error and resumes cleanly', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.init();
      final repo = _FakeAudioRepository(storage)..failOnSurahNumber = 2;
      final service = BulkDownloadService(
        repo,
        toggleWakelock: (_) async {},
      );

      final subset = SurahsData.allSurahs.take(3).toList();
      BulkDownloadState? lastState;
      await service.startOrResume(
        RecitersConfig.defaultReciter,
        surahsOverride: subset,
        onStateChanged: (s) => lastState = s,
      );

      expect(lastState?.status, BulkDownloadStatus.error);
      expect(lastState?.completedCount, 1);
      expect(lastState?.errorMessage?.contains('انقطع الاتصال'), isTrue);

      repo.failOnSurahNumber = null;
      await service.startOrResume(
        RecitersConfig.defaultReciter,
        surahsOverride: subset,
        onStateChanged: (s) => lastState = s,
      );

      expect(repo.downloadedCalls, [1, 2, 3]);
      expect(lastState?.status, BulkDownloadStatus.completed);
      expect(lastState?.completedCount, 3);
    });
  });

  group('RecitersConfig & Dedication', () {
    test('provides all 10 verified reciters with unique IDs and distinct displayNames', () {
      expect(RecitersConfig.reciters.length, 10);
      final ids = RecitersConfig.reciters.map((r) => r.id).toSet();
      expect(ids.length, RecitersConfig.reciters.length);

      final displayNames = RecitersConfig.reciters.map((r) => r.displayName).toSet();
      expect(displayNames.length, RecitersConfig.reciters.length);

      for (final reciter in RecitersConfig.reciters) {
        final url = reciter.getStreamUrl(1);
        expect(url.startsWith('https://'), isTrue);
        expect(url.endsWith('/001.mp3') || url.endsWith('/1.mp3'), isTrue);
        expect(reciter.style.isNotEmpty, isTrue);
        expect(reciter.riwayah.isNotEmpty, isTrue);

        final ayahUrl = reciter.getEveryAyahUrl(2, 25);
        expect(ayahUrl.startsWith('https://everyayah.com/data/'), isTrue);
        expect(ayahUrl.endsWith('/002025.mp3'), isTrue);
      }
    });

    test('builds exact EveryAyah per-ayah MP3 URLs', () {
      expect(
        Reciter.buildEveryAyahUrl('Alafasy_128kbps', 2, 25),
        'https://everyayah.com/data/Alafasy_128kbps/002025.mp3',
      );
      expect(
        Reciter.buildEveryAyahUrl('Husary_128kbps', 114, 6),
        'https://everyayah.com/data/Husary_128kbps/114006.mp3',
      );
    });

    test('persists and restores auto-saved reading position and manual bookmarks', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.init();
      final repo = _FakeAudioRepository(storage);
      final library = LibraryProvider(storage, repo);

      final pos = ReadingPosition(
        surahNumber: 2,
        pageNumber: 5,
        pageIndex: 3,
        ayahNumber: 25,
        updatedAt: DateTime(2026, 12, 31, 1, 0),
      );
      await library.saveReadingPosition(pos);

      expect(library.lastReadingPosition?.surahNumber, 2);
      expect(library.lastReadingPosition?.pageNumber, 5);
      expect(library.getSavedPositionForSurah(2)?.ayahNumber, 25);

      final added = await library.toggleAyahBookmark(
        surahNumber: 2,
        pageNumber: 5,
        ayahNumber: 25,
        excerpt: 'وبشر الذين آمنوا وعملوا الصالحات',
      );
      expect(added, isTrue);
      expect(library.isAyahBookmarked(2, 25), isTrue);
      expect(library.bookmarkedAyahsInSurah(2), {25});

      // Verify persistence survives a fresh StorageService / LibraryProvider instance
      final reloadedStorage = await StorageService.init();
      expect(reloadedStorage.lastReadingPosition?.pageNumber, 5);
      expect(reloadedStorage.ayahBookmarks.length, 1);
      expect(reloadedStorage.ayahBookmarks.first.ayahNumber, 25);

      final removed = await library.toggleAyahBookmark(
        surahNumber: 2,
        pageNumber: 5,
        ayahNumber: 25,
      );
      expect(removed, isFalse);
      expect(library.isAyahBookmarked(2, 25), isFalse);
    });

    test('includes exact Sadaqah Jariyah dedication text', () {
      expect(
        DedicationSheet.fullDedicationText.contains('أمين محمد عمر الفرا'),
        isTrue,
      );
    });
  });

  group('TimeFormatter', () {
    test('formats durations under and over one hour', () {
      expect(TimeFormatter.formatDuration(const Duration(seconds: 65)), '01:05');
      expect(
        TimeFormatter.formatDuration(
          const Duration(hours: 2, minutes: 5, seconds: 9),
        ),
        '2:05:09',
      );
    });

    test('applies proper Arabic singular, dual, and plural rules in relative time', () {
      final now = DateTime(2026, 12, 30, 21, 0, 0);
      expect(TimeFormatter.formatRelativeTime(now, now: now), 'الآن');
      expect(
        TimeFormatter.formatRelativeTime(
          now.subtract(const Duration(minutes: 1)),
          now: now,
        ),
        'منذ دقيقة',
      );
      expect(
        TimeFormatter.formatRelativeTime(
          now.subtract(const Duration(minutes: 2)),
          now: now,
        ),
        'منذ دقيقتين',
      );
      expect(
        TimeFormatter.formatRelativeTime(
          now.subtract(const Duration(minutes: 4)),
          now: now,
        ),
        'منذ 4 دقائق',
      );
      expect(
        TimeFormatter.formatRelativeTime(
          now.subtract(const Duration(minutes: 15)),
          now: now,
        ),
        'منذ 15 دقيقة',
      );
      expect(
        TimeFormatter.formatRelativeTime(
          now.subtract(const Duration(hours: 1)),
          now: now,
        ),
        'منذ ساعة',
      );
      expect(
        TimeFormatter.formatRelativeTime(
          now.subtract(const Duration(hours: 2)),
          now: now,
        ),
        'منذ ساعتين',
      );
      expect(
        TimeFormatter.formatRelativeTime(
          now.subtract(const Duration(hours: 5)),
          now: now,
        ),
        'منذ 5 ساعات',
      );
      expect(
        TimeFormatter.formatRelativeTime(
          now.subtract(const Duration(days: 1)),
          now: now,
        ),
        'أمس',
      );
      expect(
        TimeFormatter.formatRelativeTime(
          now.subtract(const Duration(days: 2)),
          now: now,
        ),
        'منذ يومين',
      );
      expect(
        TimeFormatter.formatRelativeTime(
          now.subtract(const Duration(days: 4)),
          now: now,
        ),
        'منذ 4 أيام',
      );
    });
  });

  group('UpdateService version comparison & SHA-256 verification', () {
    test('compares semantic versions accurately via isNewerVersion', () {
      expect(UpdateService.isNewerVersion('v1.1.0', '1.0.0'), isTrue);
      expect(UpdateService.isNewerVersion('v1.0.1', '1.0.0'), isTrue);
      expect(UpdateService.isNewerVersion('2.0.0', '1.9.9'), isTrue);
      expect(UpdateService.isNewerVersion('1.1', '1.0.9'), isTrue);
      expect(UpdateService.isNewerVersion('1.1.0', '1.1.0-beta.1'), isTrue);

      expect(UpdateService.isNewerVersion('v1.0.0', '1.0.0'), isFalse);
      expect(UpdateService.isNewerVersion('1.0.0', '1.1.0'), isFalse);
      expect(UpdateService.isNewerVersion('v1.0.0+9', '1.0.0+1'), isFalse);
      expect(UpdateService.isNewerVersion('1.1.0-beta.1', '1.1.0'), isFalse);
    });

    test('extracts exact SHA-256 from SHA256SUMS.txt and release notes', () {
      const arm64Hash =
          'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      const univHash =
          'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
      const sumsFile = '''
$univHash  AlSakeenah-v1.1.0-universal.apk
$arm64Hash  AlSakeenah-v1.1.0-arm64.apk
''';

      expect(
        UpdateService.parseSha256FromText(
          sumsFile,
          apkFileName: 'AlSakeenah-v1.1.0-arm64.apk',
        ),
        arm64Hash,
      );
      expect(
        UpdateService.parseSha256FromText(
          sumsFile,
          apkFileName: 'AlSakeenah-v1.1.0-universal.apk',
        ),
        univHash,
      );
      expect(
        UpdateService.parseSha256FromText(
          'Release notes\nSHA-256: `$arm64Hash`',
        ),
        arm64Hash,
      );
    });

    test('computes and verifies streaming SHA-256 digest of a real file', () async {
      final tempDir = await Directory.systemTemp.createTemp('alsakeenah_sha_');
      try {
        final file = File('${tempDir.path}${Platform.pathSeparator}sample.apk');
        await file.writeAsString('AlSakeenah-Test-Payload');

        final digest = await UpdateService.computeFileSha256(file);
        expect(digest.length, 64);
        expect(
          await UpdateService.verifyFileSha256(file, digest.toUpperCase()),
          isTrue,
        );
        expect(
          await UpdateService.verifyFileSha256(
            file,
            '0000000000000000000000000000000000000000000000000000000000000000',
          ),
          isFalse,
        );
      } finally {
        await tempDir.delete(recursive: true);
      }
    });

    test('points AppConfig to z4all2011-cpu GitHub Releases endpoint and share message', () {
      expect(AppConfig.githubOwner, 'z4all2011-cpu');
      expect(
        AppConfig.latestReleaseApiUrl,
        'https://api.github.com/repos/z4all2011-cpu/AlSakeenah/releases/latest',
      );
      expect(
        AppConfig.latestReleaseWebUrl,
        'https://github.com/z4all2011-cpu/AlSakeenah/releases/latest',
      );
      expect(AppConfig.shareAppMessage.contains('أمين محمد عمر الفرا'), isTrue);
      expect(
        AppConfig.shareAppMessage.contains(AppConfig.latestReleaseWebUrl),
        isTrue,
      );
    });

    test('suppresses auto-update prompt for a dismissed version and resumes for newer versions', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.init();

      // Initially no dismissed version: v1.1.1 should be prompted when on 1.1.0
      expect(storage.dismissedUpdateVersion, isNull);
      expect(
        UpdateService.shouldShowAutoUpdatePrompt(
          latestVersion: 'v1.1.1',
          currentVersion: '1.1.0',
          dismissedVersion: storage.dismissedUpdateVersion,
        ),
        isTrue,
      );

      // User dismisses v1.1.1 -> persists across reloads & suppresses v1.1.1
      await storage.setDismissedUpdateVersion('v1.1.1');
      final reloaded = await StorageService.init();
      expect(reloaded.dismissedUpdateVersion, 'v1.1.1');
      expect(
        UpdateService.shouldShowAutoUpdatePrompt(
          latestVersion: 'v1.1.1',
          currentVersion: '1.1.0',
          dismissedVersion: reloaded.dismissedUpdateVersion,
        ),
        isFalse,
      );
      // Normalized without leading "v" is also suppressed
      expect(
        UpdateService.shouldShowAutoUpdatePrompt(
          latestVersion: '1.1.1',
          currentVersion: '1.1.0',
          dismissedVersion: reloaded.dismissedUpdateVersion,
        ),
        isFalse,
      );

      // Newer release v1.2.0 must show automatically again
      expect(
        UpdateService.shouldShowAutoUpdatePrompt(
          latestVersion: 'v1.2.0',
          currentVersion: '1.1.0',
          dismissedVersion: reloaded.dismissedUpdateVersion,
        ),
        isTrue,
      );

      // Up-to-date current version never shows even if dismissed is older
      expect(
        UpdateService.shouldShowAutoUpdatePrompt(
          latestVersion: 'v1.2.0',
          currentVersion: '1.2.0',
          dismissedVersion: reloaded.dismissedUpdateVersion,
        ),
        isFalse,
      );
    });
  });

  group('AdhkarData & daily progress persistence', () {
    test('provides authentic non-empty Adhkar across all 4 categories with unique IDs', () {
      for (final category in AdhkarCategory.values) {
        final items = AdhkarData.itemsForCategory(category);
        expect(items.isNotEmpty, isTrue);
        for (final item in items) {
          expect(item.id.isNotEmpty, isTrue);
          expect(item.title.trim().isNotEmpty, isTrue);
          expect(item.text.trim().isNotEmpty, isTrue);
          expect(item.virtue.trim().isNotEmpty, isTrue);
          expect(item.targetCount, greaterThan(0));
        }
      }

      final allIds = AdhkarData.allAdhkar.map((e) => e.id).toList();
      expect(allIds.toSet().length, allIds.length);
    });

    test('persists Adhkar counters for the same day and auto-resets on the next day', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.init();

      final dayOne = DateTime(2026, 12, 31, 8, 30);
      final dayOneLater = DateTime(2026, 12, 31, 21, 15);
      final nextDay = DateTime(2027, 1, 1, 6, 0);

      await storage.saveAdhkarProgress(
        {'m_01': 1, 'm_02': 2, 't_01': 33},
        now: dayOne,
      );
      await storage.setTasbihTotalCount(120);

      // Same calendar day -> progress survives reload
      final reloaded = await StorageService.init();
      final sameDayProgress = reloaded.getAdhkarProgress(now: dayOneLater);
      expect(sameDayProgress['m_01'], 1);
      expect(sameDayProgress['m_02'], 2);
      expect(sameDayProgress['t_01'], 33);
      expect(reloaded.tasbihTotalCount, 120);

      // Next calendar day -> daily Adhkar progress resets automatically
      final nextDayProgress = reloaded.getAdhkarProgress(now: nextDay);
      expect(nextDayProgress, isEmpty);
      // Cumulative Tasbih total persists across days
      expect(reloaded.tasbihTotalCount, 120);
    });

    test('strips Arabic diacritics cleanly and persists Adhkar readability preferences', () async {
      expect(
        AdhkarData.stripDiacritics('سُبْحَانَ اللَّهِ وَبِحَمْدِهِ.'),
        'سبحان الله وبحمده.',
      );
      expect(
        AdhkarData.stripDiacritics('اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ'),
        'الله لا إله إلا هو',
      );

      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.init();
      expect(storage.adhkarFontSize, 22.0);
      expect(storage.showAdhkarDiacritics, isTrue);

      await storage.setAdhkarFontSize(34.0);
      await storage.setShowAdhkarDiacritics(false);

      final reloaded = await StorageService.init();
      expect(reloaded.adhkarFontSize, 34.0);
      expect(reloaded.showAdhkarDiacritics, isFalse);
    });
  });

  group('TafsirService parsing & offline disk cache', () {
    test('parses both AlQuran Cloud and jsDelivr Tafsir Muyassar JSON formats', () {
      final primary = SurahTafsir.fromAlQuranCloudJson({
        'code': 200,
        'data': {
          'number': 112,
          'ayahs': [
            {
              'numberInSurah': 1,
              'text': 'قل -أيها الرسول-: هو الله المتفرد بالألوهية والربوبية.',
            },
            {
              'numberInSurah': 2,
              'text': 'الله وحده المقصود في قضاء الحوائج والرغائب.',
            },
          ],
        },
      });
      expect(primary.surahNumber, 112);
      expect(primary.ayahs.length, 2);
      expect(primary.textForAyah(1), contains('المتفرد'));
      expect(primary.textForAyah(2), contains('المقصود'));

      final fallback = SurahTafsir.fromJsDelivrJson([
        {'ayah': 1, 'surah': 112, 'text': 'تفسير الآية الأولى'},
        {'ayah': 2, 'surah': 112, 'text': 'تفسير الآية الثانية'},
      ], surahNumber: 112);
      expect(fallback.surahNumber, 112);
      expect(fallback.textForAyah(1), 'تفسير الآية الأولى');
      expect(fallback.textForAyah(2), 'تفسير الآية الثانية');
    });

    test('fetches Surah Tafsir once, caches to disk, and serves 100% offline thereafter', () async {
      final tempDir = await Directory.systemTemp.createTemp('alsakeenah_tafsir_');
      try {
        final samplePayload = jsonEncode({
          'code': 200,
          'data': {
            'number': 112,
            'ayahs': [
              {
                'numberInSurah': 1,
                'text': 'قل -أيها الرسول-: هو الله الأحد.',
              },
              {
                'numberInSurah': 2,
                'text': 'الله الصمد المقصود في قضاء الحوائج.',
              },
            ],
          },
        });

        final onlineClient = _FakeHttpClient((url) async {
          return http.Response.bytes(
            utf8.encode(samplePayload),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final service1 = TafsirService(
          client: onlineClient,
          cacheDirProvider: () async => tempDir,
        );

        expect(await service1.isCached(112), isFalse);
        final firstLoad = await service1.getSurahTafsir(112);
        expect(firstLoad.fromCache, isFalse);
        expect(firstLoad.textForAyah(1), contains('الأحد'));
        expect(onlineClient.requestCount, 1);
        expect(await service1.isCached(112), isTrue);

        // Fresh service with an offline client that always throws -> must serve from disk cache!
        final offlineClient = _FakeHttpClient((_) async {
          throw const SocketException('No internet');
        });
        final service2 = TafsirService(
          client: offlineClient,
          cacheDirProvider: () async => tempDir,
        );

        final cachedLoad = await service2.getSurahTafsir(112);
        expect(cachedLoad.fromCache, isTrue);
        expect(cachedLoad.textForAyah(2), contains('الصمد'));
        expect(offlineClient.requestCount, 0);

        // Uncached surah while offline throws TafsirFetchException cleanly
        await expectLater(
          service2.getSurahTafsir(113),
          throwsA(isA<TafsirFetchException>()),
        );
      } finally {
        await tempDir.delete(recursive: true);
      }
    });

    test('isolates disk cache between Muyassar and Saadi for the same Surah', () async {
      final tempDir =
          await Directory.systemTemp.createTemp('alsakeenah_multi_tafsir_');
      try {
        final muyassarPayload = jsonEncode({
          'code': 200,
          'data': {
            'number': 112,
            'ayahs': [
              {'numberInSurah': 1, 'text': 'نص التفسير الميسر للإخلاص'},
            ],
          },
        });
        final saadiPayload = jsonEncode([
          {'ayah': 1, 'surah': 112, 'text': 'نص تفسير السعدي للإخلاص'},
        ]);

        final client = _FakeHttpClient((url) async {
          if (url.toString().contains('ar-tafseer-al-saddi')) {
            return http.Response.bytes(utf8.encode(saadiPayload), 200);
          }
          return http.Response.bytes(utf8.encode(muyassarPayload), 200);
        });

        final service = TafsirService(
          client: client,
          cacheDirProvider: () async => tempDir,
        );

        final m = await service.getSurahTafsir(
          112,
          tafsirId: TafsirEdition.muyassarId,
        );
        expect(m.textForAyah(1), 'نص التفسير الميسر للإخلاص');
        expect(
          await service.isCached(112, tafsirId: TafsirEdition.muyassarId),
          isTrue,
        );
        expect(
          await service.isCached(112, tafsirId: TafsirEdition.saadiId),
          isFalse,
        );

        final s = await service.getSurahTafsir(
          112,
          tafsirId: TafsirEdition.saadiId,
        );
        expect(s.textForAyah(1), 'نص تفسير السعدي للإخلاص');
        expect(
          await service.isCached(112, tafsirId: TafsirEdition.saadiId),
          isTrue,
        );

        // Both now serve cleanly offline from their separate cache folders
        final offlineService = TafsirService(
          client: _FakeHttpClient((_) async => throw const SocketException('offline')),
          cacheDirProvider: () async => tempDir,
        );
        final cachedM = await offlineService.getSurahTafsir(
          112,
          tafsirId: TafsirEdition.muyassarId,
        );
        final cachedS = await offlineService.getSurahTafsir(
          112,
          tafsirId: TafsirEdition.saadiId,
        );
        expect(cachedM.fromCache, isTrue);
        expect(cachedS.fromCache, isTrue);
        expect(cachedM.textForAyah(1), 'نص التفسير الميسر للإخلاص');
        expect(cachedS.textForAyah(1), 'نص تفسير السعدي للإخلاص');
      } finally {
        await tempDir.delete(recursive: true);
      }
    });
  });

  group('KhatmahPlan, HifzRangeProgress & Reader Preferences', () {
    test('computes daily targets, auto-links reading pages, and resets daily count next day', () async {
      final day1 = DateTime(2026, 12, 31, 9, 0);
      final day2 = DateTime(2027, 1, 1, 8, 0);

      expect(KhatmahPlan.create(targetDays: 15, now: day1).dailyTargetPages, 40);
      expect(KhatmahPlan.create(targetDays: 30, now: day1).dailyTargetPages, 20);
      expect(KhatmahPlan.create(targetDays: 60, now: day1).dailyTargetPages, 10);

      var plan = KhatmahPlan.create(targetDays: 30, initialPage: 0, now: day1);
      plan = plan.recordPageReached(12, now: day1);
      expect(plan.currentPage, 12);
      expect(plan.pagesReadToday(now: day1), 12);
      expect(plan.remainingPagesToday(now: day1), 8);
      expect(plan.overallPercent, 2);
      expect(plan.nextPageToRead, 13);

      // Completing today's wird
      plan = plan.recordPageReached(20, now: day1);
      expect(plan.pagesReadToday(now: day1), 20);
      expect(plan.remainingPagesToday(now: day1), 0);

      // Next day resets daily counter while keeping overall progress
      expect(plan.pagesReadToday(now: day2), 0);
      expect(plan.remainingPagesToday(now: day2), 20);
      expect(plan.currentPage, 20);

      // Surah page lookup verification
      expect(KhatmahPlan.surahNumberForPage(1), 1);
      expect(KhatmahPlan.surahNumberForPage(2), 2);
      expect(KhatmahPlan.surahNumberForPage(293), 18);
      expect(KhatmahPlan.surahNumberForPage(604), 114);

      // Verify automatic linkage via LibraryProvider.saveReadingPosition
      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.init();
      final library = LibraryProvider(storage, _FakeAudioRepository(storage));
      await library.startOrUpdateKhatmah(targetDays: 30, initialPage: 0);
      await library.saveReadingPosition(
        ReadingPosition(
          surahNumber: 2,
          pageNumber: 5,
          pageIndex: 3,
          ayahNumber: 25,
          updatedAt: DateTime.now(),
        ),
      );
      expect(library.khatmahPlan?.currentPage, 5);
      expect(library.khatmahPlan?.pagesReadToday(), 5);
    });

    test('advances HifzRangeProgress across per-ayah repeats, range loops, and infinite mode', () {
      const finite = HifzRangeConfig(
        startAyah: 1,
        endAyah: 2,
        rangeRepeatCount: 2,
        perAyahRepeatCount: 2,
      );
      var p = HifzRangeProgress.initial(finite);
      expect((p.currentAyah, p.currentAyahPass, p.currentRangePass), (1, 1, 1));
      expect(p.peekNextAyah(finite), 1);

      p = p.advance(finite);
      expect((p.currentAyah, p.currentAyahPass, p.currentRangePass), (1, 2, 1));
      expect(p.peekNextAyah(finite), 2);

      p = p.advance(finite);
      expect((p.currentAyah, p.currentAyahPass, p.currentRangePass), (2, 1, 1));

      p = p.advance(finite);
      expect((p.currentAyah, p.currentAyahPass, p.currentRangePass), (2, 2, 1));
      expect(p.peekNextAyah(finite), 1);

      // Second pass of the range
      p = p.advance(finite);
      expect((p.currentAyah, p.currentAyahPass, p.currentRangePass), (1, 1, 2));
      p = p.advance(finite); // (1, 2, 2)
      p = p.advance(finite); // (2, 1, 2)
      p = p.advance(finite); // (2, 2, 2)
      expect(p.isFinished, isFalse);
      expect(p.peekNextAyah(finite), isNull);

      p = p.advance(finite);
      expect(p.isFinished, isTrue);

      // Infinite mode never finishes
      const infinite = HifzRangeConfig(
        startAyah: 5,
        endAyah: 6,
        rangeRepeatCount: 0,
        perAyahRepeatCount: 1,
      );
      var inf = HifzRangeProgress.initial(infinite);
      for (var i = 0; i < 10; i++) {
        inf = inf.advance(infinite);
        expect(inf.isFinished, isFalse);
      }
      expect(inf.currentRangePass, greaterThan(3));
    });

    test('persists Uthmanic HAFS font preference and preferred Tafsir edition', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.init();
      final library = LibraryProvider(storage, _FakeAudioRepository(storage));

      expect(library.useUthmanicFont, isFalse);
      expect(library.preferredTafsirId, TafsirEdition.muyassarId);

      await library.setUseUthmanicFont(true);
      await library.setPreferredTafsirId(TafsirEdition.saadiId);

      final reloadedStorage = await StorageService.init();
      expect(reloadedStorage.useUthmanicFont, isTrue);
      expect(reloadedStorage.preferredTafsirId, TafsirEdition.saadiId);
    });
  });

  group('ReminderSettings persistence & Friday schedule calculation', () {
    test('provides 5 default reminders and persists edited times and sound/silent mode', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.init();

      final initial = storage.reminderSettings;
      expect(initial.useSound, isTrue);
      expect(initial.orderedItems.length, 5);
      expect(initial.itemById(ReminderSettings.idMorningAdhkar).hour, 7);
      expect(initial.itemById(ReminderSettings.idEveningAdhkar).hour, 17);
      expect(initial.itemById(ReminderSettings.idSurahKahf).hour, 10);
      expect(initial.itemById(ReminderSettings.idSurahKahf).isFridayOnly, isTrue);
      expect(initial.itemById(ReminderSettings.idKhatmahWird).hour, 21);
      expect(initial.itemById(ReminderSettings.idSalawatDhikr).hour, 14);
      expect(initial.itemById(ReminderSettings.idSalawatDhikr).enabled, isFalse);

      // Switch to silent mode and customize Morning + Kahf times
      var updated = initial.copyWithSound(false);
      updated = updated.copyWithItem(
        updated
            .itemById(ReminderSettings.idMorningAdhkar)
            .copyWith(enabled: true, hour: 6, minute: 30),
      );
      updated = updated.copyWithItem(
        updated
            .itemById(ReminderSettings.idSurahKahf)
            .copyWith(enabled: true, hour: 11, minute: 15),
      );
      await storage.saveReminderSettings(updated);

      // Reload from SharedPreferences
      final reloaded = (await StorageService.init()).reminderSettings;
      expect(reloaded.useSound, isFalse);
      expect(reloaded.enabledCount, 2);
      expect(reloaded.itemById(ReminderSettings.idMorningAdhkar).enabled, isTrue);
      expect(reloaded.itemById(ReminderSettings.idMorningAdhkar).hour, 6);
      expect(reloaded.itemById(ReminderSettings.idMorningAdhkar).minute, 30);
      expect(reloaded.itemById(ReminderSettings.idSurahKahf).enabled, isTrue);
      expect(reloaded.itemById(ReminderSettings.idSurahKahf).hour, 11);
      expect(reloaded.itemById(ReminderSettings.idSurahKahf).minute, 15);
    });

    test('computes exact next Friday trigger for Surah Al-Kahf and next daily trigger', () {
      final defaults = ReminderSettings.defaults();
      final kahf = defaults.itemById(ReminderSettings.idSurahKahf); // Friday 10:00
      final morning = defaults.itemById(ReminderSettings.idMorningAdhkar); // Daily 07:00

      // Wednesday 2027-01-06 09:00 -> Friday 2027-01-08 10:00
      final wed = DateTime(2027, 1, 6, 9, 0);
      final nextFromWed = ReminderSettings.computeNextTriggerTime(kahf, now: wed);
      expect(nextFromWed.weekday, DateTime.friday);
      expect(nextFromWed, DateTime(2027, 1, 8, 10, 0));

      // Friday 2027-01-08 08:30 (before 10:00) -> same Friday 10:00
      final friBefore = DateTime(2027, 1, 8, 8, 30);
      final nextFromFriBefore =
          ReminderSettings.computeNextTriggerTime(kahf, now: friBefore);
      expect(nextFromFriBefore, DateTime(2027, 1, 8, 10, 0));

      // Friday 2027-01-08 10:30 (after 10:00) -> next Friday 2027-01-15 10:00
      final friAfter = DateTime(2027, 1, 8, 10, 30);
      final nextFromFriAfter =
          ReminderSettings.computeNextTriggerTime(kahf, now: friAfter);
      expect(nextFromFriAfter.weekday, DateTime.friday);
      expect(nextFromFriAfter, DateTime(2027, 1, 15, 10, 0));

      // Daily reminder after 07:00 rolls to tomorrow 07:00
      final nextMorning = ReminderSettings.computeNextTriggerTime(
        morning,
        now: DateTime(2027, 1, 6, 8, 0),
      );
      expect(nextMorning, DateTime(2027, 1, 7, 7, 0));
    });
  });

  group('PrayerTimesService astronomical calculations & Qibla (v2.0.0)', () {
    test('calculates accurate ordered offline prayer times for Cairo and Makkah', () {
      final cairoSettings = PrayerSettings.defaults();
      final winterDate = DateTime(2027, 1, 1);
      final times = PrayerTimesService.calculateForDate(winterDate, cairoSettings);

      // Strictly chronological order
      expect(times.fajr.isBefore(times.sunrise), isTrue);
      expect(times.sunrise.isBefore(times.dhuhr), isTrue);
      expect(times.dhuhr.isBefore(times.asr), isTrue);
      expect(times.asr.isBefore(times.maghrib), isTrue);
      expect(times.maghrib.isBefore(times.isha), isTrue);

      // Realistic Cairo winter windows (UTC+2, Egyptian General Authority)
      expect(times.fajr.hour, inInclusiveRange(4, 5));
      expect(times.sunrise.hour, inInclusiveRange(6, 7));
      expect(times.dhuhr.hour, inInclusiveRange(11, 12));
      expect(times.asr.hour, inInclusiveRange(14, 15));
      expect(times.maghrib.hour, inInclusiveRange(16, 17));
      expect(times.isha.hour, inInclusiveRange(18, 19));

      // Hanafi Asr is strictly later than Shafi'i Asr
      final hanafiTimes = PrayerTimesService.calculateForDate(
        winterDate,
        cairoSettings.copyWith(madhab: AsrMadhab.hanafi),
      );
      expect(hanafiTimes.asr.isAfter(times.asr), isTrue);

      // Umm al-Qura Isha is strictly 90 minutes after Maghrib
      final makkah = PrayerCitiesData.findById('makkah');
      final makkahTimes = PrayerTimesService.calculateForDate(
        winterDate,
        cairoSettings.copyWith(
          city: makkah,
          method: PrayerCalculationMethod.ummAlQura,
        ),
      );
      expect(makkahTimes.isha.difference(makkahTimes.maghrib).inMinutes, 90);

      // Next prayer rollover after Isha points to tomorrow's Fajr
      final afterIsha = times.isha.add(const Duration(minutes: 30));
      final snap = PrayerTimesService.resolveNextPrayer(
        cairoSettings,
        now: afterIsha,
      );
      expect(snap.nextPrayer, PrayerType.fajr);
      expect(snap.nextTime.day, winterDate.day + 1);

      // Qibla bearing & distance for Cairo (~136° Southeast, ~1286 km)
      final bearing = PrayerTimesService.computeQiblaBearing(
        cairoSettings.city.latitude,
        cairoSettings.city.longitude,
      );
      expect(bearing, inInclusiveRange(133.0, 139.0));
      expect(PrayerTimesService.cardinalDirectionArabic(bearing), 'الجنوب الشرقي');

      final distanceKm = PrayerTimesService.computeDistanceToKaabaKm(
        cairoSettings.city.latitude,
        cairoSettings.city.longitude,
      );
      expect(distanceKm, inInclusiveRange(1250.0, 1330.0));
    });

    test('persists selected PrayerCity and alert toggles in StorageService', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.init();
      final riyadh = PrayerCitiesData.findById('riyadh');
      final updated = storage.prayerSettings.copyWith(
        city: riyadh,
        method: PrayerCalculationMethod.ummAlQura,
        useSound: false,
        prayerAlertsEnabled: const {
          'fajr': true,
          'dhuhr': false,
          'asr': false,
          'maghrib': true,
          'isha': false,
        },
      );
      await storage.savePrayerSettings(updated);

      final reloaded = (await StorageService.init()).prayerSettings;
      expect(reloaded.city.id, 'riyadh');
      expect(reloaded.method, PrayerCalculationMethod.ummAlQura);
      expect(reloaded.useSound, isFalse);
      expect(reloaded.isAlertEnabled(PrayerType.fajr), isTrue);
      expect(reloaded.isAlertEnabled(PrayerType.maghrib), isTrue);
      expect(reloaded.enabledAlertsCount, 2);
    });
  });

  group('UI Navigation: AppDrawer & MiniPlayer Surahs List (v2.0.0)', () {
    testWidgets('opens right-side AppDrawer and renders all 9 ordered items', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.init();
      final themeProvider = ThemeProvider(storage);

      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final scaffoldKey = GlobalKey<ScaffoldState>();

      await tester.pumpWidget(
        ChangeNotifierProvider<ThemeProvider>.value(
          value: themeProvider,
          child: MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                key: scaffoldKey,
                drawer: const AppDrawer(),
                body: Center(
                  child: IconButton(
                    key: const Key('open_drawer_btn'),
                    onPressed: () => scaffoldKey.currentState?.openDrawer(),
                    icon: const Icon(Icons.menu_rounded),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('open_drawer_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_main_drawer')), findsOneWidget);
      expect(find.text('السكينة'), findsOneWidget);
      expect(find.text('صدقة جارية • مجاني بدون إعلانات'), findsOneWidget);
      expect(find.text('مواقيت الصلاة والأذان'), findsOneWidget);
      expect(find.text('المصحف الشريف'), findsOneWidget);
      expect(find.text('التلاوات والقراء'), findsOneWidget);
      expect(find.text('أذكار الصباح والمساء والمسبحة'), findsOneWidget);
      expect(find.text('اتجاه القبلة'), findsOneWidget);
      expect(find.text('التحميلات والمفضلة'), findsOneWidget);
      expect(find.text('التذكيرات اللطيفة والويدجت'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('الإهداء وحول التطبيق'),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('الإهداء وحول التطبيق'), findsOneWidget);
    });

    testWidgets('MiniPlayer opens FullPlayer and links "قائمة السور" pill cleanly at 360dp', (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var fullPlayerOpened = false;
      var surahsListOpened = false;

      final audioStub = _StubAudioProvider(
        currentSurah: SurahsData.findByNumber(2),
        currentReciter: RecitersConfig.defaultReciter,
        isPlaying: true,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AudioProvider>.value(
          value: audioStub,
          child: MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: MiniPlayer(
                    showWhenIdle: true,
                    onOpenFullPlayer: () => fullPlayerOpened = true,
                    onOpenSurahsList: () => surahsListOpened = true,
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('سورة البقرة'), findsOneWidget);
      expect(find.text('قائمة السور'), findsOneWidget);

      await tester.tap(find.byKey(const Key('mini_player_surahs_btn')));
      await tester.pump();
      expect(surahsListOpened, isTrue);

      await tester.tap(find.text('سورة البقرة'));
      await tester.pump();
      expect(fullPlayerOpened, isTrue);
    });
  });

  group('Lock-Screen Media Controls, PNG Artwork & Hijri Ongoing Notification (v2.1.0)', () {
    test('QuranAudioHandler.buildPlaybackState always emits complete controls & systemActions', () {
      final playingState = QuranAudioHandler.buildPlaybackState(
        previous: PlaybackState(),
        playing: true,
        processingState: ProcessingState.ready,
        position: const Duration(seconds: 30),
        bufferedPosition: const Duration(minutes: 2),
        speed: 1.0,
      );

      expect(playingState.controls.length, 4);
      expect(playingState.controls[0], MediaControl.skipToPrevious);
      expect(playingState.controls[1], MediaControl.pause);
      expect(playingState.controls[2], MediaControl.skipToNext);
      expect(playingState.controls[3], MediaControl.stop);
      expect(playingState.androidCompactActionIndices, const [0, 1, 2]);
      expect(playingState.processingState, AudioProcessingState.ready);
      expect(playingState.playing, isTrue);
      expect(
        playingState.systemActions,
        containsAll(const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.play,
          MediaAction.pause,
          MediaAction.playPause,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
          MediaAction.stop,
        }),
      );

      final pausedState = QuranAudioHandler.buildPlaybackState(
        previous: playingState,
        playing: false,
        processingState: ProcessingState.ready,
        position: const Duration(seconds: 45),
        bufferedPosition: const Duration(minutes: 2),
        speed: 1.0,
      );
      expect(pausedState.controls[1], MediaControl.play);
      expect(pausedState.playing, isFalse);

      // Even if player briefly reports idle while active, forceNonIdleWhenActive prevents blank controls
      final forcedActive = QuranAudioHandler.buildPlaybackState(
        previous: PlaybackState(),
        playing: true,
        processingState: ProcessingState.idle,
        position: Duration.zero,
        bufferedPosition: Duration.zero,
        speed: 1.0,
        forceNonIdleWhenActive: true,
      );
      expect(forcedActive.processingState, isNot(AudioProcessingState.idle));
      expect(forcedActive.controls, isNotEmpty);
    });

    test('MediaArtworkService materializes a real file:// PNG URI for MediaItem.artUri', () async {
      final tempDir = await Directory.systemTemp.createTemp('alsakeenah_art_');
      try {
        // Minimal valid PNG header bytes for test verification
        final fakePng = Uint8List.fromList([
          0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00,
        ]);
        final uri = await MediaArtworkService.ensureArtworkFileUri(
          supportDirProvider: () async => tempDir,
          assetLoader: (key) async {
            expect(key, MediaArtworkService.assetPath);
            return ByteData.sublistView(fakePng);
          },
        );

        expect(uri, isNotNull);
        expect(uri!.scheme, 'file');
        expect(uri.path.endsWith('.png'), isTrue);
        final writtenFile = File.fromUri(uri);
        expect(await writtenFile.exists(), isTrue);
        expect(await writtenFile.length(), fakePng.length);
      } finally {
        await tempDir.delete(recursive: true);
      }
    });

    test('HijriDate calculates accurate Arabic dates and handles ±2 day adjustment', () {
      // 1 March 2025 -> 1 Ramadan 1446 AH
      final ramadanStart = HijriDate.fromGregorian(DateTime(2025, 3, 1));
      expect(ramadanStart.year, 1446);
      expect(ramadanStart.month, 9);
      expect(ramadanStart.day, 1);
      expect(ramadanStart.formattedArabic, '1 رمضان 1446 هـ');

      // 1 Jan 2027 -> 22 Rajab 1448 AH; +1 offset -> 23 Rajab 1448 AH
      final base = HijriDate.fromGregorian(DateTime(2027, 1, 1));
      expect(base.year, 1448);
      expect(base.month, 7);
      expect(base.day, 22);
      expect(base.formattedArabic, '22 رجب 1448 هـ');

      final plusOne = HijriDate.fromGregorian(DateTime(2027, 1, 1), dayOffset: 1);
      expect(plusOne.formattedArabic, '23 رجب 1448 هـ');

      final minusTwo = HijriDate.fromGregorian(DateTime(2027, 1, 1), dayOffset: -2);
      expect(minusTwo.formattedArabic, '20 رجب 1448 هـ');

      // Clamps out-of-range offsets safely to [-2, +2]
      final clampedHigh = HijriDate.fromGregorian(DateTime(2027, 1, 1), dayOffset: 10);
      expect(clampedHigh, HijriDate.fromGregorian(DateTime(2027, 1, 1), dayOffset: 2));
      final clampedLow = HijriDate.fromGregorian(DateTime(2027, 1, 1), dayOffset: -9);
      expect(clampedLow, HijriDate.fromGregorian(DateTime(2027, 1, 1), dayOffset: -2));
    });

    test('persists hijriDayOffset and ongoingPrayerNotificationEnabled in StorageService', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.init();

      expect(storage.prayerSettings.hijriDayOffset, 0);
      expect(storage.prayerSettings.ongoingPrayerNotificationEnabled, isFalse);

      final updated = storage.prayerSettings.copyWith(
        hijriDayOffset: 1,
        ongoingPrayerNotificationEnabled: true,
      );
      await storage.savePrayerSettings(updated);

      final reloaded = (await StorageService.init()).prayerSettings;
      expect(reloaded.hijriDayOffset, 1);
      expect(reloaded.ongoingPrayerNotificationEnabled, isTrue);

      // Verify clamping on copyWith
      expect(reloaded.copyWith(hijriDayOffset: 5).hijriDayOffset, 2);
      expect(reloaded.copyWith(hijriDayOffset: -7).hijriDayOffset, -2);
    });
  });

  group('Group Khatmah: JuzMapping, Code Extraction, Model & 360dp UI (v2.2.0)', () {
    test('JuzMapping covers all 30 Juz and 60 Hizb in strictly increasing Mushaf page order', () {
      expect(JuzMapping.juzStarts.length, 30);

      var prevJuzPage = 0;
      for (var j = 1; j <= 30; j++) {
        final start = JuzMapping.forJuz(j);
        expect(start.partNumber, j);
        expect(start.surahNumber, inInclusiveRange(1, 114));
        expect(start.ayahNumber, greaterThanOrEqualTo(1));
        expect(start.mushafPage, greaterThan(prevJuzPage));
        prevJuzPage = start.mushafPage;
      }

      // Spot check well-known Madinah Mushaf starts
      expect(JuzMapping.forJuz(1).surahNumber, 1);
      expect(JuzMapping.forJuz(2).surahNumber, 2);
      expect(JuzMapping.forJuz(2).ayahNumber, 142);
      expect(JuzMapping.forJuz(15).surahNumber, 17);
      expect(JuzMapping.forJuz(30).surahNumber, 78);
      expect(JuzMapping.forJuz(30).mushafPage, 582);

      var prevHizbPage = 0;
      for (var h = 1; h <= 60; h++) {
        final start = JuzMapping.forHizb(h);
        expect(start.partNumber, h);
        expect(start.mushafPage, greaterThan(prevHizbPage));
        prevHizbPage = start.mushafPage;
      }
      expect(JuzMapping.forHizb(30).surahNumber, 18); // Surah Al-Kahf start
      expect(JuzMapping.forHizb(60).surahNumber, 87); // Surah Al-A'la start
    });

    test('extractKhatmahCode extracts 6-char codes from WhatsApp invites, deep links, and raw input', () {
      expect(GroupKhatmahService.extractKhatmahCode('H7K9M2'), 'H7K9M2');
      expect(GroupKhatmahService.extractKhatmahCode('  h7k9m2 '), 'H7K9M2');
      expect(
        GroupKhatmahService.extractKhatmahCode('alsakeenah://khatmah/R4T8W3'),
        'R4T8W3',
      );
      expect(
        GroupKhatmahService.extractKhatmahCode(
          'انضم للختمة:\n🔑 كود الدعوة: N5P2X9\nhttps://alsakeenah-khatmah.example.workers.dev/k/N5P2X9',
        ),
        'N5P2X9',
      );
      expect(
        GroupKhatmahService.extractKhatmahCode('الكود: B3C6D9'),
        'B3C6D9',
      );
      // Rejects invalid characters (0/O/1/I) or ordinary English words without digits
      expect(GroupKhatmahService.extractKhatmahCode('PLEASE'), isNull);
      expect(GroupKhatmahService.extractKhatmahCode('0O1IAB'), isNull);
      expect(GroupKhatmahService.extractKhatmahCode('مرحبا بكم'), isNull);
    });

    test('GroupKhatmah JSON round-trip and progress percentage calculation', () {
      final sampleJson = {
        'code': 'H7K9M2',
        'title': 'ختمة العائلة المباركة',
        'dedication': 'صدقة جارية عن روح الوالد',
        'partsCount': 30,
        'creatorName': 'أحمد',
        'createdAt': 1700000000000,
        'updatedAt': 1700000100000,
        'isCreator': true,
        'parts': List.generate(30, (i) {
          final num = i + 1;
          if (num <= 15) {
            return {
              'partNumber': num,
              'status': 'completed',
              'readerName': 'قارئ $num',
              'isMine': num == 1,
              'updatedAt': 1700000050000,
            };
          } else if (num == 16) {
            return {
              'partNumber': num,
              'status': 'reading',
              'readerName': 'أحمد',
              'isMine': true,
              'updatedAt': 1700000080000,
            };
          }
          return {
            'partNumber': num,
            'status': 'available',
            'readerName': null,
            'isMine': false,
            'updatedAt': 1700000000000,
          };
        }),
      };

      final parsed = GroupKhatmah.fromJson(sampleJson);
      expect(parsed.code, 'H7K9M2');
      expect(parsed.completedCount, 15);
      expect(parsed.readingCount, 1);
      expect(parsed.availableCount, 14);
      expect(parsed.progressPercent, 50);
      expect(parsed.isCompleted, isFalse);
      expect(parsed.activeReadingPartForMe?.partNumber, 16);

      final roundTrip = GroupKhatmah.fromJson(parsed.toJson());
      expect(roundTrip.code, parsed.code);
      expect(roundTrip.completedCount, 15);
      expect(roundTrip.parts.length, 30);
    });

    testWidgets('GroupKhatmahDetailScreen renders cleanly at 360dp with zero overflow', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final sampleKhatmah = GroupKhatmah(
        code: 'H7K9M2',
        title: 'ختمة العائلة في شهر رجب',
        dedication: 'صدقة جارية عن روح المرحوم بإذن الله أمين محمد عمر الفرا',
        partsCount: 30,
        creatorName: 'أحمد',
        createdAt: 1700000000000,
        updatedAt: 1700000100000,
        isCreator: true,
        parts: List.generate(30, (i) {
          final n = i + 1;
          return GroupKhatmahPart(
            partNumber: n,
            status: n <= 6
                ? GroupPartStatus.completed
                : (n == 7 ? GroupPartStatus.reading : GroupPartStatus.available),
            readerName: n <= 6 ? 'سارة' : (n == 7 ? 'أحمد' : null),
            isMine: n == 7,
            updatedAt: 1700000100000,
          );
        }),
      );

      final fakeClient = _FakeHttpClient((url) async {
        return http.Response.bytes(
          utf8.encode(jsonEncode({'ok': true, 'khatmah': sampleKhatmah.toJson()})),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final fakeService = GroupKhatmahService(
        client: fakeClient,
        baseUrl: 'https://test.workers.dev',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: GroupKhatmahDetailScreen(
              code: 'H7K9M2',
              initialKhatmah: sampleKhatmah,
              service: fakeService,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ختمة العائلة في شهر رجب'), findsOneWidget);
      expect(find.text('H7K9M2'), findsOneWidget);
      expect(find.text('6 / 30 جزء مكتمل'), findsOneWidget);
      expect(find.text('20%'), findsOneWidget);
      expect(find.text('افتح الجزء 7 في المصحف'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
