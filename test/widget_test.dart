import 'dart:io';
import 'package:al_sakeenah/config/app_config.dart';
import 'package:al_sakeenah/config/reciters_config.dart';
import 'package:al_sakeenah/data/surah_info_data.dart';
import 'package:al_sakeenah/data/surahs_data.dart';
import 'package:al_sakeenah/models/reading_position.dart';
import 'package:al_sakeenah/models/reciter.dart';
import 'package:al_sakeenah/models/sleep_timer_mode.dart';
import 'package:al_sakeenah/models/surah.dart';
import 'package:al_sakeenah/models/surah_text.dart';
import 'package:al_sakeenah/providers/audio_provider.dart';
import 'package:al_sakeenah/providers/library_provider.dart';
import 'package:al_sakeenah/services/audio_repository.dart';
import 'package:al_sakeenah/services/ayah_sync_service.dart';
import 'package:al_sakeenah/services/bulk_download_service.dart';
import 'package:al_sakeenah/services/storage_service.dart';
import 'package:al_sakeenah/services/update_service.dart';
import 'package:al_sakeenah/utils/time_formatter.dart';
import 'package:al_sakeenah/widgets/dedication_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
}
