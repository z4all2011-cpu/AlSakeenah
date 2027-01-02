import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../data/adhkar_data.dart';
import '../data/surahs_data.dart';
import '../models/khatmah_plan.dart';
import '../models/prayer_settings.dart';
import '../providers/audio_provider.dart';
import '../providers/library_provider.dart';
import '../providers/theme_provider.dart';
import '../services/prayer_times_service.dart';
import '../services/reminder_service.dart';
import '../services/update_service.dart';
import '../theme/app_theme.dart';
import '../utils/hijri_date.dart';
import '../widgets/app_drawer.dart';
import '../widgets/dedication_sheet.dart';
import '../widgets/khatmah_sheet.dart';
import '../widgets/mini_player.dart';
import '../widgets/update_dialog.dart';
import 'adhkar_screen.dart';
import 'full_player_screen.dart';
import 'group_khatmah_detail_screen.dart';
import 'mushaf_screen.dart';
import 'prayer_times_screen.dart';
import 'qibla_screen.dart';
import 'recitations_screen.dart';

/// الشاشة الرئيسية الموحّدة لتطبيق «السكينة» (v2.0.0):
/// - شريط علوي نظيف: زر القائمة الجانبية اليمين ☰ + الشعار والعنوان الكامل، وفي اليسار القبلة والبحث والوضع الليلي.
/// - بطاقة مواقيت الصلاة الزمردية بالعد التنازلي الحي وشريط الصلوات الخمس.
/// - بطاقات داعمة: متابعة القراءة والختمة، أذكار الصباح/المساء والمسبحة، وفهرس التلاوات.
/// - شريط التشغيل السفلي العائم مع زر «قائمة السور».
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final UpdateService _updateService = UpdateService();
  StreamSubscription<bool>? _audioNotificationSub;
  Timer? _clockTimer;
  DateTime _now = DateTime.now();
  String? _lastShownError;
  bool _isDrawerOpen = false;
  static bool _didSilentUpdateCheck = false;

  SystemUiOverlayStyle _overlayStyleFor({
    required bool isDark,
    required bool drawerOpen,
  }) {
    final lightStatusIcons = isDark || drawerOpen;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness:
          lightStatusIcons ? Brightness.light : Brightness.dark,
      statusBarBrightness:
          lightStatusIcons ? Brightness.dark : Brightness.light,
      systemNavigationBarColor:
          isDark ? AppTheme.darkBackground : AppTheme.lightBackground,
      systemNavigationBarIconBrightness:
          isDark ? Brightness.light : Brightness.dark,
    );
  }

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _bindNotificationInteractions();
    _scheduleSilentUpdateCheck();
  }

  void _bindNotificationInteractions() {
    _audioNotificationSub = AudioService.notificationClicked.listen((clicked) {
      if (!clicked || !mounted) return;
      final audio = context.read<AudioProvider>();
      if (audio.hasActiveSurah && (ModalRoute.of(context)?.isCurrent ?? true)) {
        FullPlayerScreen.open(context);
      }
    });

    ReminderService.setOnReminderTapListener(_handleReminderTarget);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final initialTarget = await ReminderService.consumeInitialTarget();
      if (initialTarget != null && initialTarget.isNotEmpty && mounted) {
        _handleReminderTarget(initialTarget);
      }
      if (mounted) {
        final library = context.read<LibraryProvider>();
        if (library.prayerSettings.ongoingPrayerNotificationEnabled) {
          await ReminderService.syncOngoingPrayerNotification(
            library.prayerSettings,
          );
        }
      }
    });
  }

  void _handleReminderTarget(String target) {
    if (!mounted) return;
    if (target.startsWith('khatmah_group:')) {
      final code = target.substring('khatmah_group:'.length).trim().toUpperCase();
      if (code.length == 6) {
        GroupKhatmahDetailScreen.open(context, code: code);
      }
      return;
    }
    switch (target) {
      case 'adhkar_morning':
        AdhkarScreen.open(context, initialCategory: AdhkarCategory.morning);
        break;
      case 'adhkar_evening':
        AdhkarScreen.open(context, initialCategory: AdhkarCategory.evening);
        break;
      case 'adhkar_tasbih':
        AdhkarScreen.open(context, initialCategory: AdhkarCategory.tasbih);
        break;
      case 'surah_kahf':
        MushafScreen.open(context, initialSurahNumber: 18);
        break;
      case 'prayer_times':
        PrayerTimesScreen.open(context);
        break;
      case 'khatmah':
        _openContinueReading(context, context.read<LibraryProvider>());
        break;
    }
  }

  /// Non-blocking startup update check after 3 seconds respecting dismissed version.
  void _scheduleSilentUpdateCheck() {
    if (_didSilentUpdateCheck) return;
    _didSilentUpdateCheck = true;

    Future.delayed(const Duration(seconds: 3), () async {
      if (!mounted) return;
      final result = await _updateService.checkForUpdate();
      if (!mounted || !result.hasUpdate || result.updateInfo == null) return;

      final info = result.updateInfo!;
      final library = context.read<LibraryProvider>();
      final shouldShow = UpdateService.shouldShowAutoUpdatePrompt(
        latestVersion: info.tagName,
        currentVersion: info.currentVersion,
        dismissedVersion: library.dismissedUpdateVersion,
      );
      if (!shouldShow || !mounted) return;

      await UpdateDialog.show(
        context,
        updateInfo: info,
        updateService: _updateService,
        onDismissVersion: (version) => library.dismissUpdateVersion(version),
      );
    });
  }

  void _openContinueReading(BuildContext context, LibraryProvider library) {
    final plan = library.khatmahPlan;
    final lastPos = library.lastReadingPosition;
    if (lastPos != null) {
      MushafScreen.open(
        context,
        initialSurahNumber: lastPos.surahNumber,
        initialPageIndex: lastPos.pageIndex,
        initialSelectedAyah: lastPos.ayahNumber,
      );
    } else if (plan != null) {
      final nextPage = plan.nextPageToRead;
      final surahNum = KhatmahPlan.surahNumberForPage(nextPage);
      final startPage = KhatmahPlan.surahStartPages[surahNum - 1];
      MushafScreen.open(
        context,
        initialSurahNumber: surahNum,
        initialPageIndex: (nextPage - startPage).clamp(0, 100),
      );
    } else {
      MushafScreen.open(context, initialSurahNumber: 1);
    }
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _audioNotificationSub?.cancel();
    ReminderService.setOnReminderTapListener(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Consumer3<ThemeProvider, LibraryProvider, AudioProvider>(
      builder: (context, themeProvider, library, audio, _) {
        if (audio.errorMessage != null &&
            audio.errorMessage != _lastShownError) {
          _lastShownError = audio.errorMessage;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(audio.errorMessage!)),
            );
            audio.clearError();
            _lastShownError = null;
          });
        }

        final prayerSettings = library.prayerSettings;
        final todayPrayers =
            PrayerTimesService.calculateForDate(_now, prayerSettings);
        final nextPrayer = PrayerTimesService.resolveNextPrayer(
          prayerSettings,
          now: _now,
        );
        final hijriDate = HijriDate.fromGregorian(
          _now,
          dayOffset: prayerSettings.hijriDayOffset,
        );

        // Dynamic Morning (Fajr -> Asr) vs Evening (Asr -> Fajr) Adhkar selection
        final isMorningWindow = _now.isAfter(todayPrayers.fajr) &&
            _now.isBefore(todayPrayers.asr);
        final activeAdhkarCategory =
            isMorningWindow ? AdhkarCategory.morning : AdhkarCategory.evening;

        final overlayStyle = _overlayStyleFor(
          isDark: isDark,
          drawerOpen: _isDrawerOpen,
        );

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle,
          child: Scaffold(
            key: _scaffoldKey,
            drawer: const AppDrawer(),
            onDrawerChanged: (isOpened) {
              if (_isDrawerOpen != isOpened) {
                setState(() => _isDrawerOpen = isOpened);
              }
              SystemChrome.setSystemUIOverlayStyle(
                _overlayStyleFor(isDark: isDark, drawerOpen: isOpened),
              );
            },
            body: SafeArea(
            bottom: false,
            child: Stack(
              children: [
                Column(
                  children: [
                    // Clean Header Bar: Right (☰ + Logo + Full Title) | Left (Qibla, Search, Theme)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                      child: Row(
                        children: [
                          _TopIconBtn(
                            key: const Key('home_drawer_button'),
                            tooltip: 'القائمة الرئيسية',
                            icon: Icons.menu_rounded,
                            onTap: () =>
                                _scaffoldKey.currentState?.openDrawer(),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              Icons.auto_stories_rounded,
                              color: colorScheme.primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'السكينة',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 18,
                                    height: 1.15,
                                  ),
                                ),
                                Text(
                                  'تلاوات قرآنية هادئة',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 11.5,
                                    color: colorScheme.onSurface
                                        .withValues(alpha: 0.65),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          _TopIconBtn(
                            tooltip: 'اتجاه القبلة',
                            icon: Icons.explore_outlined,
                            onTap: () => QiblaScreen.open(context),
                          ),
                          const SizedBox(width: 6),
                          _TopIconBtn(
                            tooltip: 'البحث عن سورة',
                            icon: Icons.search_rounded,
                            onTap: () => RecitationsScreen.showQuickSheet(
                              context,
                              autoFocusSearch: true,
                            ),
                          ),
                          const SizedBox(width: 6),
                          _TopIconBtn(
                            tooltip: isDark
                                ? 'الوضع النهاري الهادئ'
                                : 'الوضع الليلي (OLED)',
                            icon: isDark
                                ? Icons.light_mode_rounded
                                : Icons.dark_mode_rounded,
                            onTap: themeProvider.toggleTheme,
                          ),
                        ],
                      ),
                    ),

                    // Scrollable Main Dashboard
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 112),
                        children: [
                          // 1. Hero Prayer Times Card (Emerald + Gold + Live Countdown + Hijri Date + 5-Prayer Strip)
                          _HeroPrayerCard(
                            cityName: prayerSettings.city.arabicName,
                            hijriDateText: hijriDate.formattedArabic,
                            todayPrayers: todayPrayers,
                            nextPrayer: nextPrayer,
                            onTapCard: () => PrayerTimesScreen.open(context),
                          ),

                          const SizedBox(height: 14),

                          // 2. Continue Reading & Daily Khatmah Card
                          _ContinueReadingKhatmahCard(
                            library: library,
                            onContinueReading: () =>
                                _openContinueReading(context, library),
                            onOpenKhatmahSettings: () =>
                                KhatmahSheet.show(context),
                          ),

                          const SizedBox(height: 12),

                          // 3. Dynamic Morning/Evening Adhkar & Tasbih Card
                          _AdhkarDashboardCard(
                            category: activeAdhkarCategory,
                            library: library,
                            onOpenAdhkar: () => AdhkarScreen.open(
                              context,
                              initialCategory: activeAdhkarCategory,
                            ),
                          ),

                          const SizedBox(height: 12),

                          // 4. Quick Access Strip: Mushaf + Recitations
                          Row(
                            children: [
                              Expanded(
                                child: _QuickFeatureTile(
                                  icon: Icons.menu_book_rounded,
                                  title: 'المصحف الشريف',
                                  subtitle: 'قراءة وحفظ وتفسير',
                                  onTap: () => MushafScreen.open(context),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _QuickFeatureTile(
                                  icon: Icons.headphones_rounded,
                                  title: 'التلاوات والقراء',
                                  subtitle: '114 سورة • 10 قراء',
                                  onTap: () => RecitationsScreen.open(context),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),

                          // Subtle Sadaqah Jariyah Footer
                          Material(
                            color: colorScheme.primaryContainer.withValues(
                              alpha: isDark ? 0.25 : 0.45,
                            ),
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => DedicationSheet.show(context),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: colorScheme.secondary
                                        .withValues(alpha: 0.28),
                                  ),
                                ),
                                child: Text(
                                  DedicationSheet.fullDedicationText,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    height: 1.55,
                                    fontWeight: FontWeight.w600,
                                    color: colorScheme.onSurface
                                        .withValues(alpha: 0.84),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // Floating Bottom Mini Player with "قائمة السور" pill button
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: MiniPlayer(
                    showWhenIdle: true,
                    onOpenFullPlayer: () => FullPlayerScreen.open(context),
                    onOpenSurahsList: () =>
                        RecitationsScreen.showQuickSheet(context),
                  ),
                ),
              ],
            ),
          ),
          ),
        );
      },
    );
  }
}

class _HeroPrayerCard extends StatelessWidget {
  final String cityName;
  final String hijriDateText;
  final DailyPrayerTimes todayPrayers;
  final NextPrayerSnapshot nextPrayer;
  final VoidCallback onTapCard;

  const _HeroPrayerCard({
    required this.cityName,
    required this.hijriDateText,
    required this.todayPrayers,
    required this.nextPrayer,
    required this.onTapCard,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTapCard,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: isDark
                  ? const [
                      Color(0xFF0C2E1E),
                      Color(0xFF092216),
                      Color(0xFF06150E),
                    ]
                  : const [
                      Color(0xFF115E3A),
                      Color(0xFF0F5132),
                      Color(0xFF0A3923),
                    ],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: const Color(0xFFD9B66B).withValues(alpha: 0.48),
              width: 1.2,
            ),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: const Color(0xFF0F5132).withValues(alpha: 0.22),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Row: City + Hijri Date
              Row(
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            color: Color(0xFFD9B66B),
                            size: 14,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              cityName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Flexible(
                          child: Text(
                            hijriDateText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFF3DCA0),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(
                          Icons.chevron_left_rounded,
                          color: Color(0xFFD9B66B),
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Next Prayer Name & Live Countdown
              Text(
                nextPrayer.nextPrayer.fullArabicTitle,
                style: const TextStyle(
                  color: Color(0xFFF3DCA0),
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      alignment: AlignmentDirectional.centerStart,
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'متبقي ${nextPrayer.formattedCountdown}  •  ${PrayerTimesService.formatTimeArabic(nextPrayer.nextTime)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 19,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // 5-Prayer Horizontal Strip
              Row(
                children: todayPrayers.obligatoryPrayers.map((entry) {
                  final (type, time) = entry;
                  final isHighlighted = type == nextPrayer.nextPrayer;
                  return Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2.5),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 3,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: isHighlighted
                            ? const Color(0xFFD9B66B).withValues(alpha: 0.22)
                            : Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: isHighlighted
                              ? const Color(0xFFD9B66B)
                              : Colors.white.withValues(alpha: 0.12),
                          width: isHighlighted ? 1.3 : 0.8,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              type.arabicName,
                              maxLines: 1,
                              style: TextStyle(
                                color: isHighlighted
                                    ? const Color(0xFFF3DCA0)
                                    : const Color(0xFFD2E5DA),
                                fontWeight: isHighlighted
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              PrayerTimesService.formatTimeArabic(time),
                              maxLines: 1,
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: isHighlighted
                                    ? FontWeight.w800
                                    : FontWeight.w700,
                                fontSize: 10.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContinueReadingKhatmahCard extends StatelessWidget {
  final LibraryProvider library;
  final VoidCallback onContinueReading;
  final VoidCallback onOpenKhatmahSettings;

  const _ContinueReadingKhatmahCard({
    required this.library,
    required this.onContinueReading,
    required this.onOpenKhatmahSettings,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final lastPos = library.lastReadingPosition;
    final khatmah = library.khatmahPlan;

    final String locationLine;
    if (lastPos != null) {
      final surah = SurahsData.findByNumber(lastPos.surahNumber);
      locationLine = '${surah.fullName} • ص ${lastPos.pageNumber}';
    } else if (khatmah != null) {
      final nextPage = khatmah.nextPageToRead;
      final surah =
          SurahsData.findByNumber(KhatmahPlan.surahNumberForPage(nextPage));
      locationLine = '${surah.fullName} • ص $nextPage';
    } else {
      locationLine = 'سورة الفاتحة • ابدأ قراءة المصحف الآن';
    }

    final double dailyProgress = khatmah?.todayProgress() ?? 0.0;
    final int dailyPercent = (dailyProgress * 100).round();
    final String wirdSubtitle = khatmah != null
        ? 'ورد اليوم: ${khatmah.pagesReadToday()} / ${khatmah.dailyTargetPages} صفحة • $dailyPercent%'
        : 'اضغط لضبط خطة ختمة يومية (604 صفحات)';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF101916) : cs.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.auto_stories_rounded,
                  color: cs.primary,
                  size: 21,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'متابعة القراءة والختمة',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      locationLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: onContinueReading,
                child: const Text(
                  'متابعة',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onOpenKhatmahSettings,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        wirdSubtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.onSurface.withValues(alpha: 0.72),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      khatmah != null ? 'تعديل الختمة' : 'بدء ختمة',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: cs.secondary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                if (khatmah != null) ...[
                  const SizedBox(height: 6),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: dailyProgress,
                        minHeight: 5,
                        backgroundColor:
                            cs.primaryContainer.withValues(alpha: 0.5),
                        valueColor: AlwaysStoppedAnimation(cs.primary),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AdhkarDashboardCard extends StatelessWidget {
  final AdhkarCategory category;
  final LibraryProvider library;
  final VoidCallback onOpenAdhkar;

  const _AdhkarDashboardCard({
    required this.category,
    required this.library,
    required this.onOpenAdhkar,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final items = AdhkarData.itemsForCategory(category);
    final progress = library.getAdhkarProgressToday();
    final completed =
        items.where((i) => (progress[i.id] ?? 0) >= i.targetCount).length;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF101916) : cs.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: cs.secondary.withValues(alpha: isDark ? 0.35 : 0.42),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: cs.secondary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              category.icon,
              color: cs.secondary,
              size: 21,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${category.fullTitle} والمسبحة',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  completed > 0
                      ? 'أنجزت $completed من ${items.length} ذكراً • أذكار اليوم'
                      : '${items.length} ذكراً • أذكار اليوم أوفلاين',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurface.withValues(alpha: 0.7),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              foregroundColor: cs.primary,
              side: BorderSide(color: cs.primary.withValues(alpha: 0.45)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: onOpenAdhkar,
            child: const Text(
              'قراءة الأذكار',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickFeatureTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _QuickFeatureTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Material(
      color: isDark ? const Color(0xFF101916) : cs.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: cs.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        color: cs.onSurface.withValues(alpha: 0.62),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopIconBtn extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  const _TopIconBtn({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: cs.surface,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: Container(
            width: 35,
            height: 35,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Icon(
              icon,
              size: 19,
              color: cs.onSurface.withValues(alpha: 0.85),
            ),
          ),
        ),
      ),
    );
  }
}
