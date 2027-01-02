import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:al_sakeenah/features/kids/data/kids_bedtime_stories_data.dart';
import 'package:al_sakeenah/features/kids/data/kids_data.dart';
import 'package:al_sakeenah/features/kids/data/kids_quiz_data.dart';
import 'package:al_sakeenah/features/kids/data/kids_wudu_prayer_data.dart';
import 'package:al_sakeenah/features/kids/models/kids_profile.dart';
import 'package:al_sakeenah/features/kids/screens/kids_adhkar_screen.dart';
import 'package:al_sakeenah/features/kids/screens/kids_bedtime_stories_screen.dart';
import 'package:al_sakeenah/features/kids/screens/kids_certificates_screen.dart';
import 'package:al_sakeenah/features/kids/screens/kids_games_hub_screen.dart';
import 'package:al_sakeenah/features/kids/screens/kids_garden_certs_screen.dart';
import 'package:al_sakeenah/features/kids/screens/kids_garden_screen.dart';
import 'package:al_sakeenah/features/kids/screens/kids_home_screen.dart';
import 'package:al_sakeenah/features/kids/screens/kids_letters_screen.dart';
import 'package:al_sakeenah/features/kids/screens/kids_story_puzzle_screen.dart';
import 'package:al_sakeenah/features/kids/screens/kids_wudu_prayer_screen.dart';
import 'package:al_sakeenah/features/kids/services/kids_storage_service.dart';
import 'package:al_sakeenah/features/kids/services/kids_voice_service.dart';
import 'package:al_sakeenah/features/kids/widgets/parental_gate_dialog.dart';
import 'package:al_sakeenah/services/app_update_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class _MockHttpClient extends http.BaseClient {
  int requests = 0;
  final Future<http.Response> Function(Uri url) handler;

  _MockHttpClient(this.handler);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests += 1;
    final res = await handler(request.url);
    return http.StreamedResponse(
      Stream.value(res.bodyBytes),
      res.statusCode,
      headers: res.headers,
    );
  }
}

void main() {
  group('Kids Corner Storage Isolation & Multi-Profile Management', () {
    test('uses strictly kids_* keys and leaves adult SharedPreferences untouched', () async {
      SharedPreferences.setMockInitialValues({
        'last_surah_number': 18,
        'selected_reciter_id': 'al_zain_mohammed_ahmed',
        'is_dark_mode': true,
      });

      final prefs = await SharedPreferences.getInstance();
      final kidsStorage = KidsStorageService(prefs);
      final controller = KidsController(kidsStorage);
      addTearDown(controller.dispose);

      expect(controller.profiles.length, 2);
      final added = await controller.addProfile(
        name: 'يوسف',
        avatarId: 'star',
        level: KidsAdaptiveLevel.sprout,
      );
      expect(controller.activeProfile.id, added.id);
      expect(controller.activeProfile.name, 'يوسف');

      await controller.markDhikrSaidToday(KidsData.dailyAdhkar.first.id);
      await controller.toggleMemorizedSurah(112);

      // Switch back to first child and ensure profiles remain isolated
      await controller.selectProfile(controller.profiles.first.id);
      expect(controller.activeProfile.name, 'عمر');
      expect(controller.activeProfile.memorizedSurahs, isEmpty);

      // Verify all newly written keys strictly begin with `kids_`
      final newKeys = prefs.getKeys().where(
            (k) =>
                k != 'last_surah_number' &&
                k != 'selected_reciter_id' &&
                k != 'is_dark_mode',
          );
      expect(newKeys, isNotEmpty);
      for (final k in newKeys) {
        expect(k.startsWith('kids_'), isTrue, reason: 'Unexpected non-kids key: $k');
      }

      // Adult app keys remain completely untouched!
      expect(prefs.getInt('last_surah_number'), 18);
      expect(prefs.getString('selected_reciter_id'), 'al_zain_mohammed_ahmed');
      expect(prefs.getBool('is_dark_mode'), isTrue);
    });
  });

  group('Adaptive Level Progression & Automatic Promotion at 80%', () {
    test('auto-promotes child from sprout to explorer once >= 80% completion is reached', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await KidsStorageService.init();
      final controller = KidsController(storage);
      addTearDown(controller.dispose);

      expect(controller.activeProfile.level, KidsAdaptiveLevel.sprout);
      expect(controller.pendingPromotedLevel, isNull);

      for (var i = 0; i < 10; i++) {
        await controller.markLetterExplored(KidsData.arabicLetters[i].letter);
      }
      for (var i = 0; i < 4; i++) {
        await controller.markDhikrSaidToday(KidsData.dailyAdhkar[i].id);
      }
      for (var i = 0; i < 3; i++) {
        await controller.markPuzzleCompleted(KidsData.storyPuzzles[i].id);
      }
      expect(controller.activeProfile.level, KidsAdaptiveLevel.sprout);
      expect(controller.activeProfile.levelCompletionRatio(), closeTo(0.75, 0.01));

      final starsBefore = controller.activeProfile.stars;
      await controller.toggleMemorizedSurah(114);

      expect(controller.activeProfile.level, KidsAdaptiveLevel.explorer);
      expect(controller.pendingPromotedLevel, KidsAdaptiveLevel.explorer);
      expect(controller.activeProfile.stars, starsBefore + 8);
    });
  });

  group('Parental Gate Math Challenge & Gentle Bedtime Screen Timer', () {
    test('verifies multiplication answers in both Western and Arabic-Indic digits', () {
      const challenge = ParentalMathChallenge(6, 7);
      expect(challenge.answer, 42);
      expect(challenge.questionArabic, '6 × 7 = ؟');
      expect(challenge.verify('42'), isTrue);
      expect(challenge.verify(' ٤٢ '), isTrue);
      expect(challenge.verify('41'), isFalse);
      expect(challenge.verify('abc'), isFalse);
    });

    test('activates bedtime timer, expires gently into sleep lock, and unlocks cleanly', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await KidsStorageService.init();
      final controller = KidsController(storage);
      addTearDown(controller.dispose);

      expect(controller.isBedtimeExpired, isFalse);
      await controller.setBedtimeMinutes(10);
      expect(controller.bedtimeSecondsRemaining, 600);
      expect(controller.parental.bedtimeMinutes, 10);

      for (var i = 0; i < 600; i++) {
        controller.tickBedtimeOneSecond();
      }
      expect(controller.isBedtimeExpired, isTrue);
      expect(controller.bedtimeSecondsRemaining, 0);

      controller.unlockAfterBedtime();
      expect(controller.isBedtimeExpired, isFalse);
    });
  });

  group('Kids Story Puzzle Slicing & Completion across All Levels', () {
    test('slices and solves 2x2, 3x2, 3x3, 4x3, and 4x4 grids cleanly', () {
      final levelGrids = [
        KidsAdaptiveLevel.sprout.puzzleGridForStory(0),
        KidsAdaptiveLevel.explorer.puzzleGridForStory(0),
        KidsAdaptiveLevel.explorer.puzzleGridForStory(1),
        KidsAdaptiveLevel.hero.puzzleGridForStory(0),
        KidsAdaptiveLevel.hero.puzzleGridForStory(1),
      ];
      expect(levelGrids, [(2, 2), (2, 3), (3, 3), (3, 4), (4, 4)]);

      for (final (rows, cols) in levelGrids) {
        final board = KidsPuzzleBoardLogic.create(
          rows: rows,
          cols: cols,
          random: math.Random(42),
        );
        expect(board.totalPieces, rows * cols);
        expect(board.trayPieces.length, rows * cols);
        expect(board.isSolved, isFalse);

        final firstPiece = board.trayPieces.first;
        final wrongSlot = (firstPiece + 1) % board.totalPieces;
        expect(board.tryPlacePiece(firstPiece, wrongSlot), isFalse);
        expect(board.movesCount, 1);

        for (final pieceId in List<int>.from(board.trayPieces)) {
          expect(board.magneticSnapPiece(pieceId), isTrue);
        }
        expect(board.isSolved, isTrue);
        expect(board.trayPieces, isEmpty);
        expect(board.earnedEfficiencyBonus, isTrue);
      }
    });

    test('includes all 8 storybook puzzles, 28 letters, 14 adhkar, and stable voiceKeys', () {
      expect(KidsData.storyPuzzles.length, 8);
      for (var i = 0; i < KidsData.storyPuzzles.length; i++) {
        final s = KidsData.storyPuzzles[i];
        expect(s.voiceKey, 'puzzle_${(i + 1).toString().padLeft(2, '0')}');
        expect(s.assetPath.startsWith('assets/kids/puzzles/'), isTrue);
        expect(s.assetPath.endsWith('.webp'), isTrue);
        expect(s.sentences.length, greaterThanOrEqualTo(4));
        expect(s.lesson.trim(), isNotEmpty);
      }
      expect(KidsData.arabicLetters.length, 28);
      for (var i = 0; i < KidsData.arabicLetters.length; i++) {
        expect(
          KidsData.arabicLetters[i].voiceKey,
          'letter_${(i + 1).toString().padLeft(2, '0')}',
        );
      }
      expect(KidsData.dailyAdhkar.length, 14);
      for (var i = 0; i < KidsData.dailyAdhkar.length; i++) {
        expect(
          KidsData.dailyAdhkar[i].voiceKey,
          'dhikr_${(i + 1).toString().padLeft(2, '0')}',
        );
      }
      expect(KidsData.praisePhrases.length, 5);
    });
  });

  group('100 Islamic Quiz Questions, 20 Bedtime Stories & Wudu/Prayer Integrity', () {
    test('contains exactly 100 vetted unique quiz questions balanced across 4 pillars & 3 levels', () {
      expect(KidsQuizData.allQuestions.length, 100);
      final ids = <String>{};
      final categoryCounts = <KidsQuizCategory, int>{};
      final levelCounts = <KidsAdaptiveLevel, int>{};

      for (final q in KidsQuizData.allQuestions) {
        expect(ids.add(q.id), isTrue, reason: 'Duplicate question id ${q.id}');
        expect(q.question.trim(), isNotEmpty);
        expect(q.options.length, greaterThanOrEqualTo(3));
        expect(q.correctIndex, inInclusiveRange(0, q.options.length - 1));
        expect(q.explanation.trim(), isNotEmpty);
        categoryCounts[q.category] = (categoryCounts[q.category] ?? 0) + 1;
        levelCounts[q.difficulty] = (levelCounts[q.difficulty] ?? 0) + 1;
      }

      for (final cat in KidsQuizCategory.values) {
        expect(categoryCounts[cat], 25, reason: 'Expected 25 questions in $cat');
      }
      for (final lvl in KidsAdaptiveLevel.values) {
        expect(levelCounts[lvl], greaterThanOrEqualTo(30));
      }

      // Picking a round prioritizes child adaptive level and shuffles options (NOT stuck at index 0!)
      final sproutRound = KidsQuizData.pickRound(
        level: KidsAdaptiveLevel.sprout,
        random: math.Random(7),
      );
      expect(sproutRound.length, 5);
      expect(
        sproutRound.every((q) => q.difficulty == KidsAdaptiveLevel.sprout),
        isTrue,
      );

      // Verify shuffling across 30 picked questions distributes correctIndex beyond 0 while keeping true answer intact
      final allShuffled = KidsQuizData.pickRound(
        level: KidsAdaptiveLevel.hero,
        count: 30,
        random: math.Random(1234),
      );
      final nonZeroCount = allShuffled.where((q) => q.correctIndex != 0).length;
      expect(nonZeroCount, greaterThan(10));
      for (final sq in allShuffled) {
        final orig = KidsQuizData.allQuestions.firstWhere((o) => o.id == sq.id);
        expect(sq.options[sq.correctIndex], orig.options[orig.correctIndex]);
      }
    });

    test('contains exactly 20 diacritized bedtime stories with story_01..story_20 & 3 lessons each', () {
      expect(KidsBedtimeStoriesData.stories.length, 20);
      final ids = <String>{};
      for (var i = 0; i < KidsBedtimeStoriesData.stories.length; i++) {
        final s = KidsBedtimeStoriesData.stories[i];
        expect(ids.add(s.id), isTrue);
        expect(s.voiceKey, 'story_${(i + 1).toString().padLeft(2, '0')}');
        expect(s.title.trim(), isNotEmpty);
        expect(s.paragraphs.length, greaterThanOrEqualTo(4));
        expect(s.lessons.length, 3);
      }
      expect(KidsWuduPrayerData.wuduSteps.length, 10);
      expect(KidsWuduPrayerData.wuduOrderGameCards.length, 6);
      expect(KidsWuduPrayerData.prayerSteps.length, 8);
      expect(KidsWuduPrayerData.fiveDailyPrayers.length, 5);
    });
  });

  group('Interactive Games Logic (Wudu Order, Dhikr Match, Complete Ayah)', () {
    test('Wudu ordering game enforces exact order 0..5 and unlocks wuduMastered badge', () async {
      final game = KidsWuduOrderingLogic.create(math.Random(11));
      expect(game.isSolved, isFalse);
      expect(game.remaining.length, 6);

      // Picking a wrong card increments mistakes and does not advance
      final wrongCard = game.remaining.firstWhere((c) => c.orderIndex != 0);
      expect(game.trySelectCard(wrongCard), isFalse);
      expect(game.mistakes, 1);
      expect(game.placed, isEmpty);

      // Picking cards in order 0..5 solves cleanly
      for (var step = 0; step < 6; step++) {
        final next = game.remaining.firstWhere((c) => c.orderIndex == step);
        expect(game.trySelectCard(next), isTrue);
      }
      expect(game.isSolved, isTrue);

      SharedPreferences.setMockInitialValues({});
      final storage = await KidsStorageService.init();
      final ctrl = KidsController(storage);
      addTearDown(ctrl.dispose);

      expect(ctrl.activeProfile.wuduMastered, isFalse);
      await ctrl.markWuduMastered();
      expect(ctrl.activeProfile.wuduMastered, isTrue);
      final wuduBadge = KidsData.badges.firstWhere((b) => b.id == 'b_wudu');
      expect(wuduBadge.isUnlocked(ctrl.activeProfile), isTrue);
    });

    test('Dhikr Match builds valid 3-option rounds and Complete Ayah prioritizes memorized surahs', () {
      final dhikrRound = KidsDhikrMatchQuestion.buildRound(random: math.Random(5));
      expect(dhikrRound.length, 5);
      for (final q in dhikrRound) {
        expect(q.options.length, 3);
        expect(q.options.where((o) => q.isCorrect(o)).length, 1);
      }

      final ayahRound = KidsQuizData.pickAyahRound(
        memorizedSurahs: const {112, 108},
        random: math.Random(3),
      );
      expect(ayahRound.length, 5);
      // Surah 112 (2 challenges) + Surah 108 (2 challenges) -> first 4 must come from {112, 108}!
      for (var i = 0; i < 4; i++) {
        expect({112, 108}.contains(ayahRound[i].surahNumber), isTrue);
        expect(ayahRound[i].options.contains(ayahRound[i].missingWord), isTrue);
      }
    });
  });

  group('Weekly Parent Summary, Family JSON Backup & voiceKey Fallback', () {
    test('calculates rolling 7-day weekly summary accurately and ignores older days', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await KidsStorageService.init();
      final ctrl = KidsController(storage);
      addTearDown(ctrl.dispose);

      final today = DateTime(2027, 1, 15, 12);
      final threeDaysAgo = DateTime(2027, 1, 12, 12);
      final tenDaysAgo = DateTime(2027, 1, 5, 12);

      // Activity 10 days ago (should NOT be counted in last 7 days)
      await ctrl.recordSurahListened(now: tenDaysAgo);
      // Activities within last 7 days
      await ctrl.recordSurahListened(now: threeDaysAgo);
      await ctrl.markDhikrSaidToday(KidsData.dailyAdhkar.first.id, now: threeDaysAgo);
      await ctrl.markPuzzleCompleted(KidsData.storyPuzzles.first.id, now: today);
      await ctrl.recordQuizRoundCompleted(correctCount: 4, now: today);
      await ctrl.markBedtimeStoryCompleted(KidsBedtimeStoriesData.stories.first.id, now: today);

      final summary = ctrl.weeklySummaryFor(ctrl.activeProfile.id, now: today);
      expect(summary.surahsListened, 1);
      expect(summary.adhkarSaid, 1);
      expect(summary.puzzlesCompleted, 1);
      expect(summary.quizRounds, 1);
      expect(summary.storiesCompleted, 1);
      expect(summary.activeDays, 2);
    });

    test('exports lightweight (< 30 KB) JSON backup, restores accurately, and rejects invalid JSON', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await KidsStorageService.init();
      final ctrl1 = KidsController(storage);
      addTearDown(ctrl1.dispose);

      await ctrl1.addProfile(
        name: 'حمزة',
        avatarId: 'sun',
        level: KidsAdaptiveLevel.hero,
      );
      await ctrl1.toggleMemorizedSurah(112);
      await ctrl1.markWuduMastered();
      await ctrl1.markBedtimeStoryCompleted('bs_01');
      await ctrl1.setSfxEnabled(false);

      final exported = ctrl1.exportFamilyBackupJson();
      expect(utf8.encode(exported).length, lessThan(30 * 1024));

      // Fresh clean device storage
      SharedPreferences.setMockInitialValues({});
      final freshStorage = await KidsStorageService.init();
      final ctrl2 = KidsController(freshStorage);
      addTearDown(ctrl2.dispose);

      // Invalid JSON must fail safely without corrupting defaults
      final badRes = await ctrl2.importFamilyBackupJson('{"schema":"wrong"}');
      expect(badRes.ok, isFalse);
      expect(ctrl2.profiles.length, 2);

      // Valid JSON restores everything cleanly
      final okRes = await ctrl2.importFamilyBackupJson(exported);
      expect(okRes.ok, isTrue);
      expect(okRes.profilesCount, 3);
      expect(ctrl2.activeProfile.name, 'حمزة');
      expect(ctrl2.activeProfile.level, KidsAdaptiveLevel.hero);
      expect(ctrl2.activeProfile.memorizedSurahs.contains(112), isTrue);
      expect(ctrl2.activeProfile.wuduMastered, isTrue);
      expect(ctrl2.activeProfile.completedBedtimeStories.contains('bs_01'), isTrue);
      expect(ctrl2.parental.sfxEnabled, isFalse);
    });

    test('KidsVoiceService resolves voiceKey priority: cache file -> bundled asset -> nativeTts', () async {
      // 1. Cached human recording exists -> localFile
      final fromCache = await KidsVoiceService.resolveVoiceSource(
        voiceKey: 'letter_01',
        cacheFilePathResolver: (k) async => '/cache/kids_voice/$k.mp3',
        fileExists: (p) async => p == '/cache/kids_voice/letter_01.mp3',
        assetExists: (_) async => false,
      );
      expect(fromCache.kind, KidsVoiceSourceKind.localFile);
      expect(fromCache.path, '/cache/kids_voice/letter_01.mp3');

      // 2. Bundled human MP3 exists in assets/kids/voice/ -> bundledAsset
      final fromAsset = await KidsVoiceService.resolveVoiceSource(
        voiceKey: 'dhikr_02',
        cacheFilePathResolver: (_) async => null,
        fileExists: (_) async => false,
        assetExists: (a) async => a == 'assets/kids/voice/dhikr_02.mp3',
      );
      expect(fromAsset.kind, KidsVoiceSourceKind.bundledAsset);
      expect(fromAsset.path, 'assets/kids/voice/dhikr_02.mp3');

      // 3. Neither exists yet -> seamless fallback to nativeTts
      final fallback = await KidsVoiceService.resolveVoiceSource(
        voiceKey: 'story_01',
        cacheFilePathResolver: (_) async => null,
        fileExists: (_) async => false,
        assetExists: (_) async => false,
      );
      expect(fallback.kind, KidsVoiceSourceKind.nativeTts);
    });
  });

  group('Quiet AppUpdateService Version Comparison & 7-Day Throttle', () {
    test('compares semantic versions accurately', () {
      expect(AppUpdateService.isNewerVersion('v2.4.0', '2.3.0'), isTrue);
      expect(AppUpdateService.isNewerVersion('v2.3.1', '2.3.0'), isTrue);
      expect(AppUpdateService.isNewerVersion('v3.0.0', '2.9.9'), isTrue);
      expect(AppUpdateService.isNewerVersion('v2.3.0', '2.3.0'), isFalse);
      expect(AppUpdateService.isNewerVersion('v2.2.9', '2.3.0'), isFalse);
    });

    test('checks GitHub at most once every 7 days and stays silent on network failure', () async {
      SharedPreferences.setMockInitialValues({});
      final day1 = DateTime(2027, 1, 1, 10, 0);
      final day3 = DateTime(2027, 1, 3, 10, 0);
      final day9 = DateTime(2027, 1, 9, 10, 0);

      final client = _MockHttpClient((_) async {
        return http.Response.bytes(
          utf8.encode(jsonEncode({
            'tag_name': 'v2.4.0',
            'html_url': 'https://github.com/z4all2011-cpu/AlSakeenah/releases/tag/v2.4.0',
          })),
          200,
        );
      });

      final service = AppUpdateService(client: client);
      final res1 = await service.checkQuietly(now: day1, currentVersionOverride: '2.3.0');
      expect(res1?.latestTag, 'v2.4.0');
      expect(client.requests, 1);

      final res2 = await service.checkQuietly(now: day3, currentVersionOverride: '2.3.0');
      expect(res2?.latestTag, 'v2.4.0');
      expect(client.requests, 1);

      final res3 = await service.checkQuietly(now: day9, currentVersionOverride: '2.3.0');
      expect(res3?.latestTag, 'v2.4.0');
      expect(client.requests, 2);

      final offlineService = AppUpdateService(
        client: _MockHttpClient((_) async => throw const SocketException('offline')),
      );
      SharedPreferences.setMockInitialValues({});
      final offlineRes =
          await offlineService.checkQuietly(now: day1, currentVersionOverride: '2.3.0');
      expect(offlineRes, isNull);
    });
  });

  group('Kids Corner 360dp Responsive UI (Day & Night, Zero Overflow)', () {
    testWidgets('KidsHomeScreen renders all 8 cards cleanly at 360dp in Day & Night modes', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = await KidsStorageService.init();
      final controller = KidsController(storage);
      addTearDown(controller.dispose);

      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: KidsHomeScreen(controller: controller),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('المصحف المعلّم'), findsOneWidget);
      expect(find.text('أذكاري'), findsOneWidget);
      expect(find.text('الوضوء والصلاة'), findsOneWidget);
      expect(find.text('بازل القصص'), findsOneWidget);
      expect(find.text('قفل الأهل'), findsOneWidget);

      // Scroll down to verify the remaining 4 cards in the 8-card grid
      await tester.drag(find.byType(GridView), const Offset(0, -350));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('الحروف المضيئة'), findsOneWidget);
      expect(find.text('العب وتعلّم'), findsOneWidget);
      expect(find.text('قصص قبل النوم'), findsOneWidget);
      expect(find.text('حديقتي وشهاداتي'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Toggle Night Bedtime Theme
      await controller.setNightTheme(true);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);

      // Trigger Bedtime Expired Lock Overlay
      await controller.setBedtimeMinutes(10);
      for (var i = 0; i < 600; i++) {
        controller.tickBedtimeOneSecond();
      }
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text('تعب الهلال وحان وقت اللعب بعيداً عن الهاتف، نراك غداً يا بطل!'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('Kids Day Mode stays 100% isolated when adult app is in OLED Dark Mode', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = await KidsStorageService.init();
      final controller = KidsController(storage);
      addTearDown(controller.dispose);
      expect(controller.parental.isNightTheme, isFalse);

      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: KidsHomeScreen(controller: controller),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      final innerContext = tester.element(find.text('المصحف المعلّم'));
      expect(Theme.of(innerContext).brightness, Brightness.light);
      expect(tester.takeException(), isNull);
    });

    testWidgets('All Kids sub-screens and ParentalSettingsSheet render cleanly at 360dp in Day & Night', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = await KidsStorageService.init();
      final controller = KidsController(storage);
      addTearDown(controller.dispose);

      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final screens = <Widget>[
        KidsAdhkarScreen(controller: controller),
        KidsLettersScreen(controller: controller),
        KidsWuduPrayerScreen(controller: controller),
        KidsGamesHubScreen(controller: controller),
        KidsBedtimeStoriesScreen(controller: controller),
        KidsGardenAndCertsScreen(controller: controller),
        KidsGardenScreen(controller: controller),
        KidsCertificatesScreen(controller: controller),
        Scaffold(
          body: ParentalSettingsSheet(
            controller: controller,
            onExitKidsCorner: () {},
            onOpenCertificate: () {},
          ),
        ),
      ];

      for (final isNight in [false, true]) {
        await controller.setNightTheme(isNight);
        for (final screen in screens) {
          await tester.pumpWidget(
            MaterialApp(
              theme: isNight ? ThemeData.dark() : ThemeData.light(),
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: screen,
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 220));
          expect(tester.takeException(), isNull);
        }
      }
    });
  });
}
