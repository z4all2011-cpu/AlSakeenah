import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/kids_data.dart';
import '../models/kids_profile.dart';
import 'kids_voice_service.dart';

/// خدمة تخزين معزولة تماماً لركن «براعم السكينة»:
/// جميع المفاتيح تستخدم بادئة `kids_*` فقط ولا تمس أي مفتاح في التطبيق الأساسي.
class KidsStorageService {
  static const String kProfiles = 'kids_profiles_v1';
  static const String kActiveProfileId = 'kids_active_profile_id_v1';
  static const String kParentalSettings = 'kids_parental_settings_v1';
  static const String kTeacherReciterId = 'kids_teacher_reciter_id_v1';
  static const String kActivityLog = 'kids_activity_log_v1';

  static const String backupSchema = 'alsakeenah_kids_backup_v1';

  final SharedPreferences _prefs;

  KidsStorageService(this._prefs);

  static Future<KidsStorageService> init() async {
    final prefs = await SharedPreferences.getInstance();
    return KidsStorageService(prefs);
  }

  static String todayKey([DateTime? now]) {
    final d = now ?? DateTime.now();
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  List<KidsProfile> loadProfiles({DateTime? now}) {
    final raw = _prefs.getString(kProfiles);
    final today = todayKey(now);
    if (raw == null || raw.isEmpty) {
      return [
        KidsProfile(
          id: 'child_1',
          name: 'عمر',
          avatarId: 'crescent',
          level: KidsAdaptiveLevel.sprout,
          completedAdhkarDate: today,
        ),
        KidsProfile(
          id: 'child_2',
          name: 'سارة',
          avatarId: 'flower',
          level: KidsAdaptiveLevel.explorer,
          completedAdhkarDate: today,
        ),
      ];
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final list = decoded
          .whereType<Map<String, dynamic>>()
          .map(KidsProfile.fromJson)
          .map((p) {
        if (p.completedAdhkarDate != today) {
          return p.copyWith(
            completedAdhkarToday: const {},
            completedAdhkarDate: today,
          );
        }
        return p;
      }).toList();
      return list.isEmpty ? loadProfiles(now: now) : list;
    } catch (_) {
      return [
        KidsProfile(
          id: 'child_1',
          name: 'عمر',
          avatarId: 'crescent',
          level: KidsAdaptiveLevel.sprout,
          completedAdhkarDate: today,
        ),
      ];
    }
  }

  Future<void> saveProfiles(List<KidsProfile> profiles) {
    return _prefs.setString(
      kProfiles,
      jsonEncode(profiles.map((p) => p.toJson()).toList()),
    );
  }

  String? get activeProfileId => _prefs.getString(kActiveProfileId);

  Future<void> setActiveProfileId(String id) =>
      _prefs.setString(kActiveProfileId, id);

  KidsParentalSettings loadParentalSettings() {
    final raw = _prefs.getString(kParentalSettings);
    if (raw == null || raw.isEmpty) return const KidsParentalSettings();
    try {
      return KidsParentalSettings.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return const KidsParentalSettings();
    }
  }

  Future<void> saveParentalSettings(KidsParentalSettings settings) =>
      _prefs.setString(kParentalSettings, jsonEncode(settings.toJson()));

  String get teacherReciterId =>
      _prefs.getString(kTeacherReciterId) ?? KidsData.teacherReciters.first.id;

  Future<void> setTeacherReciterId(String id) =>
      _prefs.setString(kTeacherReciterId, id);

  KidsActivityLog loadActivityLog() {
    final raw = _prefs.getString(kActivityLog);
    if (raw == null || raw.isEmpty) return const KidsActivityLog();
    try {
      return KidsActivityLog.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const KidsActivityLog();
    }
  }

  Future<void> saveActivityLog(KidsActivityLog log) =>
      _prefs.setString(kActivityLog, jsonEncode(log.toJson()));
}

/// متحكّم حالة ركن «براعم السكينة» (يُنشأ كسولاً فقط عند فتح الركن).
class KidsController extends ChangeNotifier {
  final KidsStorageService _storage;

  List<KidsProfile> _profiles;
  String _activeId;
  KidsParentalSettings _parental;
  String _teacherReciterId;
  KidsActivityLog _activityLog;

  // Bedtime screen timer state
  Timer? _bedtimeTimer;
  int _bedtimeSecondsRemaining = 0;
  bool _isBedtimeExpired = false;

  // Pending level-up celebration to show gently to the child
  KidsAdaptiveLevel? _pendingPromotedLevel;

  KidsController(this._storage, {DateTime? now})
      : _profiles = _storage.loadProfiles(now: now),
        _activeId = '',
        _parental = _storage.loadParentalSettings(),
        _teacherReciterId = _storage.teacherReciterId,
        _activityLog = _storage.loadActivityLog() {
    final storedActive = _storage.activeProfileId;
    if (storedActive != null && _profiles.any((p) => p.id == storedActive)) {
      _activeId = storedActive;
    } else {
      _activeId = _profiles.first.id;
    }
    KidsVoiceService.sfxEnabled = _parental.sfxEnabled;
    if (_parental.bedtimeMinutes > 0) {
      startBedtimeTimer(_parental.bedtimeMinutes);
    }
  }

  List<KidsProfile> get profiles => List.unmodifiable(_profiles);
  KidsProfile get activeProfile => _profiles.firstWhere(
        (p) => p.id == _activeId,
        orElse: () => _profiles.first,
      );
  KidsParentalSettings get parental => _parental;
  KidsTeacherReciter get teacherReciter =>
      KidsData.reciterById(_teacherReciterId);
  KidsActivityLog get activityLog => _activityLog;

  KidsWeeklySummary weeklySummaryFor(String childId, {DateTime? now}) =>
      _activityLog.summarizeLast7Days(childId, now: now);

  bool get isBedtimeExpired => _isBedtimeExpired;
  int get bedtimeSecondsRemaining => _bedtimeSecondsRemaining;
  KidsAdaptiveLevel? get pendingPromotedLevel => _pendingPromotedLevel;

  void clearPendingPromotion() {
    if (_pendingPromotedLevel == null) return;
    _pendingPromotedLevel = null;
    notifyListeners();
  }

  Future<void> selectProfile(String id) async {
    if (!_profiles.any((p) => p.id == id) || _activeId == id) return;
    _activeId = id;
    notifyListeners();
    await _storage.setActiveProfileId(id);
  }

  Future<KidsProfile> addProfile({
    required String name,
    required String avatarId,
    required KidsAdaptiveLevel level,
  }) async {
    final profile = KidsProfile(
      id: 'child_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      avatarId: avatarId,
      level: level,
      completedAdhkarDate: KidsStorageService.todayKey(),
    );
    _profiles = [..._profiles, profile];
    _activeId = profile.id;
    notifyListeners();
    await Future.wait([
      _storage.saveProfiles(_profiles),
      _storage.setActiveProfileId(profile.id),
    ]);
    return profile;
  }

  Future<void> updateActiveProfileMeta({
    String? name,
    String? avatarId,
    KidsAdaptiveLevel? level,
  }) async {
    await _mutateActive((p) {
      final levelChanged = level != null && level != p.level;
      return p.copyWith(
        name: name?.trim().isNotEmpty == true ? name!.trim() : p.name,
        avatarId: avatarId ?? p.avatarId,
        level: level ?? p.level,
        autoPromotionCelebratedForCurrentLevel:
            levelChanged ? false : p.autoPromotionCelebratedForCurrentLevel,
      );
    }, checkAutoPromote: false);
  }

  Future<void> deleteProfile(String id) async {
    if (_profiles.length <= 1) return;
    _profiles = _profiles.where((p) => p.id != id).toList();
    if (_activeId == id) {
      _activeId = _profiles.first.id;
      await _storage.setActiveProfileId(_activeId);
    }
    notifyListeners();
    await _storage.saveProfiles(_profiles);
  }

  Future<void> recordSurahListened({DateTime? now}) async {
    await _logActivity(surahs: 1, now: now);
  }

  Future<void> toggleMemorizedSurah(int surahNumber, {DateTime? now}) async {
    await _mutateActive((p) {
      final updated = Set<int>.from(p.memorizedSurahs);
      int deltaStars = 0;
      if (updated.contains(surahNumber)) {
        updated.remove(surahNumber);
      } else {
        updated.add(surahNumber);
        deltaStars = 3;
      }
      return p.copyWith(
        memorizedSurahs: updated,
        stars: p.stars + deltaStars,
      );
    });
    await _logActivity(surahs: 1, now: now);
  }

  Future<bool> markDhikrSaidToday(String dhikrId, {DateTime? now}) async {
    final today = KidsStorageService.todayKey(now);
    final current = activeProfile;
    final todaySet = current.completedAdhkarDate == today
        ? Set<String>.from(current.completedAdhkarToday)
        : <String>{};
    if (todaySet.contains(dhikrId)) return false;

    todaySet.add(dhikrId);
    await _mutateActive(
      (p) => p.copyWith(
        completedAdhkarToday: todaySet,
        completedAdhkarDate: today,
        stars: p.stars + 1,
      ),
    );
    await _logActivity(adhkar: 1, now: now);
    return true;
  }

  Future<bool> markPuzzleCompleted(
    String storyId, {
    bool bonusMoveStar = false,
    DateTime? now,
  }) async {
    final alreadyDone = activeProfile.completedPuzzles.contains(storyId);
    final earnedStars = (alreadyDone ? 1 : 2) + (bonusMoveStar ? 1 : 0);
    await _mutateActive((p) {
      final updated = Set<String>.from(p.completedPuzzles)..add(storyId);
      return p.copyWith(
        completedPuzzles: updated,
        stars: p.stars + earnedStars,
      );
    });
    await _logActivity(puzzles: 1, now: now);
    return !alreadyDone;
  }

  Future<bool> markLetterExplored(String letter) async {
    final already = activeProfile.exploredLetters.contains(letter);
    if (already) return false;
    await _mutateActive((p) {
      final updated = Set<String>.from(p.exploredLetters)..add(letter);
      return p.copyWith(
        exploredLetters: updated,
        stars: p.stars + 1,
      );
    });
    return true;
  }

  Future<bool> markWuduMastered({DateTime? now}) async {
    final firstTime = !activeProfile.wuduMastered;
    await _mutateActive((p) {
      return p.copyWith(
        wuduMastered: true,
        stars: p.stars + (firstTime ? 2 : 1),
      );
    });
    await _logActivity(quiz: 1, now: now);
    return firstTime;
  }

  Future<bool> markBedtimeStoryCompleted(
    String storyId, {
    DateTime? now,
  }) async {
    final firstTime = !activeProfile.completedBedtimeStories.contains(storyId);
    await _mutateActive((p) {
      final updated = Set<String>.from(p.completedBedtimeStories)..add(storyId);
      return p.copyWith(
        completedBedtimeStories: updated,
        stars: p.stars + (firstTime ? 2 : 1),
      );
    });
    await _logActivity(stories: 1, now: now);
    return firstTime;
  }

  Future<void> recordQuizRoundCompleted({
    required int correctCount,
    DateTime? now,
  }) async {
    final reward = correctCount.clamp(1, 5);
    await _mutateActive((p) {
      return p.copyWith(
        quizRoundsCompleted: p.quizRoundsCompleted + 1,
        stars: p.stars + reward,
      );
    });
    await _logActivity(quiz: 1, now: now);
  }

  Future<void> awardBonusStars(int stars) async {
    if (stars <= 0) return;
    await _mutateActive((p) => p.copyWith(stars: p.stars + stars));
  }

  Future<void> setTeacherReciter(String reciterId) async {
    if (_teacherReciterId == reciterId) return;
    _teacherReciterId = reciterId;
    notifyListeners();
    await _storage.setTeacherReciterId(reciterId);
  }

  // --- Parental Lock, SFX Mute & Bedtime Timer ---
  Future<void> setParentalLocked(bool locked) async {
    _parental = _parental.copyWith(isLocked: locked);
    notifyListeners();
    await _storage.saveParentalSettings(_parental);
  }

  Future<void> setNightTheme(bool isNight) async {
    _parental = _parental.copyWith(isNightTheme: isNight);
    notifyListeners();
    await _storage.saveParentalSettings(_parental);
  }

  Future<void> setSfxEnabled(bool enabled) async {
    _parental = _parental.copyWith(sfxEnabled: enabled);
    KidsVoiceService.sfxEnabled = enabled;
    notifyListeners();
    await _storage.saveParentalSettings(_parental);
  }

  Future<void> setBedtimeMinutes(int minutes) async {
    _parental = _parental.copyWith(bedtimeMinutes: minutes);
    await _storage.saveParentalSettings(_parental);
    if (minutes <= 0) {
      _stopBedtimeTimer(clearExpired: true);
    } else {
      startBedtimeTimer(minutes);
    }
    notifyListeners();
  }

  void startBedtimeTimer(int minutes) {
    _bedtimeTimer?.cancel();
    _isBedtimeExpired = false;
    _bedtimeSecondsRemaining = minutes * 60;
    _bedtimeTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      tickBedtimeOneSecond();
    });
  }

  /// Exposed cleanly for unit tests & 1-second timer tick.
  void tickBedtimeOneSecond() {
    if (_bedtimeSecondsRemaining <= 0) return;
    _bedtimeSecondsRemaining -= 1;
    if (_bedtimeSecondsRemaining <= 0) {
      _bedtimeSecondsRemaining = 0;
      _isBedtimeExpired = true;
      _bedtimeTimer?.cancel();
      _bedtimeTimer = null;
    }
    notifyListeners();
  }

  void unlockAfterBedtime({int? extendMinutes}) {
    _isBedtimeExpired = false;
    if (extendMinutes != null && extendMinutes > 0) {
      startBedtimeTimer(extendMinutes);
    } else {
      _stopBedtimeTimer(clearExpired: true);
    }
    notifyListeners();
  }

  void _stopBedtimeTimer({required bool clearExpired}) {
    _bedtimeTimer?.cancel();
    _bedtimeTimer = null;
    _bedtimeSecondsRemaining = 0;
    if (clearExpired) _isBedtimeExpired = false;
  }

  // --- Family JSON Backup (Export / Import) ---
  String exportFamilyBackupJson({DateTime? now}) {
    final payload = {
      'schema': KidsStorageService.backupSchema,
      'exportedAt': (now ?? DateTime.now()).toIso8601String(),
      'activeProfileId': _activeId,
      'teacherReciterId': _teacherReciterId,
      'parental': _parental.toJson(),
      'profiles': _profiles.map((p) => p.toJson()).toList(),
      'activityLog': _activityLog.pruneOld(now: now).toJson(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<KidsBackupImportResult> importFamilyBackupJson(String rawJson) async {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        return const KidsBackupImportResult(
          ok: false,
          errorMessage: 'تنسيق الملف غير صالح (يجب أن يكون ملف JSON صحيحاً).',
        );
      }
      if (decoded['schema'] != KidsStorageService.backupSchema) {
        return const KidsBackupImportResult(
          ok: false,
          errorMessage: 'هذا الملف ليس نسخة احتياطية صالحة لركن براعم السكينة.',
        );
      }
      final rawProfiles = decoded['profiles'];
      if (rawProfiles is! List || rawProfiles.isEmpty) {
        return const KidsBackupImportResult(
          ok: false,
          errorMessage: 'النسخة الاحتياطية لا تحتوي على ملفات أطفال.',
        );
      }
      final parsedProfiles = rawProfiles
          .whereType<Map<String, dynamic>>()
          .map(KidsProfile.fromJson)
          .where((p) => p.id.trim().isNotEmpty && p.name.trim().isNotEmpty)
          .toList();
      if (parsedProfiles.isEmpty) {
        return const KidsBackupImportResult(
          ok: false,
          errorMessage: 'تعذّر قراءة ملفات الأطفال من النسخة الاحتياطية.',
        );
      }

      final parsedParental = decoded['parental'] is Map<String, dynamic>
          ? KidsParentalSettings.fromJson(
              decoded['parental'] as Map<String, dynamic>,
            )
          : _parental;
      final parsedReciter = decoded['teacherReciterId'] as String?;
      final parsedLog = decoded['activityLog'] is Map<String, dynamic>
          ? KidsActivityLog.fromJson(
              decoded['activityLog'] as Map<String, dynamic>,
            )
          : const KidsActivityLog();
      final requestedActive = decoded['activeProfileId'] as String?;

      _profiles = parsedProfiles;
      _activeId = (requestedActive != null &&
              _profiles.any((p) => p.id == requestedActive))
          ? requestedActive
          : _profiles.first.id;
      _parental = parsedParental;
      KidsVoiceService.sfxEnabled = _parental.sfxEnabled;
      if (parsedReciter != null && parsedReciter.isNotEmpty) {
        _teacherReciterId = KidsData.reciterById(parsedReciter).id;
      }
      _activityLog = parsedLog;

      await Future.wait([
        _storage.saveProfiles(_profiles),
        _storage.setActiveProfileId(_activeId),
        _storage.saveParentalSettings(_parental),
        _storage.setTeacherReciterId(_teacherReciterId),
        _storage.saveActivityLog(_activityLog),
      ]);
      notifyListeners();

      return KidsBackupImportResult(
        ok: true,
        profilesCount: _profiles.length,
      );
    } catch (_) {
      return const KidsBackupImportResult(
        ok: false,
        errorMessage: 'ملف النسخة الاحتياطية تالف أو غير مقروء.',
      );
    }
  }

  Future<void> _logActivity({
    int surahs = 0,
    int adhkar = 0,
    int puzzles = 0,
    int quiz = 0,
    int stories = 0,
    DateTime? now,
  }) async {
    _activityLog = _activityLog
        .record(
          childId: activeProfile.id,
          dateKey: KidsStorageService.todayKey(now),
          surahs: surahs,
          adhkar: adhkar,
          puzzles: puzzles,
          quiz: quiz,
          stories: stories,
        )
        .pruneOld(now: now);
    notifyListeners();
    await _storage.saveActivityLog(_activityLog);
  }

  Future<void> _mutateActive(
    KidsProfile Function(KidsProfile current) transform, {
    bool checkAutoPromote = true,
  }) async {
    final idx = _profiles.indexWhere((p) => p.id == _activeId);
    if (idx < 0) return;

    var updated = transform(_profiles[idx]);

    // Adaptive auto-promotion when the child reaches >= 80% of current level
    if (checkAutoPromote && updated.shouldAutoPromote) {
      final next = updated.level.nextLevel!;
      updated = updated.copyWith(
        level: next,
        stars: updated.stars + 5,
        autoPromotionCelebratedForCurrentLevel: false,
      );
      _pendingPromotedLevel = next;
    }

    final list = List<KidsProfile>.from(_profiles);
    list[idx] = updated;
    _profiles = list;
    notifyListeners();
    await _storage.saveProfiles(_profiles);
  }

  @override
  void dispose() {
    _bedtimeTimer?.cancel();
    super.dispose();
  }
}
