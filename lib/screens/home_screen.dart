import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/reciters_config.dart';
import '../data/adhkar_data.dart';
import '../data/surahs_data.dart';
import '../models/khatmah_plan.dart';
import '../models/recent_play.dart';
import '../models/surah.dart';
import '../providers/audio_provider.dart';
import '../providers/download_provider.dart';
import '../providers/library_provider.dart';
import '../providers/theme_provider.dart';
import '../services/reminder_service.dart';
import '../services/share_service.dart';
import '../services/update_service.dart';
import '../utils/time_formatter.dart';
import '../widgets/dedication_sheet.dart';
import '../widgets/khatmah_sheet.dart';
import '../widgets/mini_player.dart';
import '../widgets/reciter_selector.dart';
import '../widgets/surah_card.dart';
import '../widgets/surah_reader_sheet.dart';
import '../widgets/update_dialog.dart';
import 'adhkar_screen.dart';
import 'downloads_manager_screen.dart';
import 'full_player_screen.dart';

/// الشاشة الرئيسية لتطبيق "السكينة - تلاوات قرآنية".
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  final UpdateService _updateService = UpdateService();
  StreamSubscription<bool>? _audioNotificationSub;
  String? _lastShownError;
  static bool _didSilentUpdateCheck = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _bindNotificationInteractions();
    _scheduleSilentUpdateCheck();
  }

  void _bindNotificationInteractions() {
    // Tapping the ongoing media playback notification opens FullPlayerScreen directly
    _audioNotificationSub = AudioService.notificationClicked.listen((clicked) {
      if (!clicked || !mounted) return;
      final audio = context.read<AudioProvider>();
      if (audio.hasActiveSurah && (ModalRoute.of(context)?.isCurrent ?? true)) {
        FullPlayerScreen.open(context);
      }
    });

    // Tapping a scheduled gentle reminder opens its exact screen directly
    ReminderService.setOnReminderTapListener(_handleReminderTarget);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final initialTarget = await ReminderService.consumeInitialTarget();
      if (initialTarget != null && initialTarget.isNotEmpty && mounted) {
        _handleReminderTarget(initialTarget);
      }
    });
  }

  void _handleReminderTarget(String target) {
    if (!mounted) return;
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
        SurahReaderSheet.show(
          context,
          initialTabIndex: 0,
          initialSurahNumber: 18,
        );
        break;
      case 'khatmah':
        final library = context.read<LibraryProvider>();
        final plan = library.khatmahPlan;
        if (plan != null) {
          final nextPage = plan.nextPageToRead;
          final surahNum = KhatmahPlan.surahNumberForPage(nextPage);
          final startPage = KhatmahPlan.surahStartPages[surahNum - 1];
          SurahReaderSheet.show(
            context,
            initialTabIndex: 0,
            initialSurahNumber: surahNum,
            initialPageIndex: (nextPage - startPage).clamp(0, 100),
          );
        } else {
          final lastPos = library.lastReadingPosition;
          if (lastPos != null) {
            SurahReaderSheet.show(
              context,
              initialTabIndex: 0,
              initialSurahNumber: lastPos.surahNumber,
              initialPageIndex: lastPos.pageIndex,
              initialSelectedAyah: lastPos.ayahNumber,
            );
          } else {
            KhatmahSheet.show(context);
          }
        }
        break;
    }
  }

  /// Runs a non-blocking update check 3 seconds after HomeScreen mounts
  /// so cold-start rendering is never delayed. Automatically opens UpdateDialog
  /// if a newer release exists and has not been dismissed by the user.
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

  @override
  void dispose() {
    _audioNotificationSub?.cancel();
    ReminderService.setOnReminderTapListener(null);
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleDownloadOrManage(
    BuildContext context,
    LibraryProvider library,
    Surah surah,
  ) async {
    if (library.isDownloading(surah.number)) {
      library.cancelDownload(surah);
      return;
    }

    if (library.isOfflineAvailable(surah.number)) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(surah.fullName),
          content: const Text(
            'هذه السورة متوفرة للتشغيل بدون إنترنت. هل ترغب بحذف النسخة المحمّلة داخل التطبيق؟',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, true),
              child: const Text(
                'حذف التحميل',
                style: TextStyle(color: Color(0xFFD9534F)),
              ),
            ),
          ],
        ),
      );
      if (confirm == true && context.mounted) {
        final deleted = await library.deleteDownload(surah);
        if (context.mounted) {
          context
              .read<DownloadProvider>()
              .refreshReciterStats(library.selectedReciter);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                deleted
                    ? 'تم حذف النسخة المحمّلة لـ ${surah.fullName}'
                    : 'السورة متوفرة من مجلدك المحلي ولم تُحذف',
              ),
            ),
          );
        }
      }
      return;
    }

    final error = await library.downloadSurah(surah);
    if (context.mounted) {
      context
          .read<DownloadProvider>()
          .refreshReciterStats(library.selectedReciter);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error ??
                'تم تحميل ${surah.fullName} بصوت ${library.selectedReciter.shortName}',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Consumer4<ThemeProvider, LibraryProvider, AudioProvider,
        DownloadProvider>(
      builder: (context, themeProvider, library, audio, downloads, _) {
        // Show any playback error once via SnackBar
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

        final isKeyboardVisible = MediaQuery.of(context).viewInsets.bottom > 0;
        final showMiniPlayer = audio.hasActiveSurah && !isKeyboardVisible;
        final bottomListPadding = showMiniPlayer ? 108.0 : 20.0;

        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: Stack(
              children: [
                Column(
                  children: [
                    // Header Bar
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(
                              Icons.auto_stories_rounded,
                              color: colorScheme.primary,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'السكينة',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    height: 1.15,
                                  ),
                                ),
                                Text(
                                  'تلاوات قرآنية هادئة',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurface
                                        .withValues(alpha: 0.62),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          // Share App button
                          _HeaderActionButton(
                            tooltip: 'مشاركة التطبيق',
                            icon: Icons.share_rounded,
                            onTap: () => ShareService.shareApp(context),
                          ),
                          const SizedBox(width: 6),
                          // Sadaqah Jariyah / Settings & Reminders button
                          _HeaderActionButton(
                            tooltip: 'صدقة جارية / الإعدادات',
                            icon: Icons.volunteer_activism_outlined,
                            onTap: () => DedicationSheet.show(context),
                          ),
                          const SizedBox(width: 6),
                          // Full Quran Offline Downloads Manager button
                          _HeaderActionButton(
                            tooltip: 'إدارة التحميلات (أوفلاين)',
                            icon: Icons.download_for_offline_outlined,
                            showBadge: downloads.hasAnyActiveDownload,
                            onTap: () => DownloadsManagerScreen.open(context),
                          ),
                          const SizedBox(width: 6),
                          // Quick Day / OLED Dark Mode toggle
                          _HeaderActionButton(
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

                    // Reciter Selector Strip
                    ReciterSelector(
                      selectedReciter: library.selectedReciter,
                      completedReciterIds: downloads.completedReciterIds,
                      onReciterSelected: (reciter) {
                        library.selectReciter(reciter);
                      },
                    ),

                    const SizedBox(height: 12),

                    // Search Bar
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TextField(
                        controller: _searchController,
                        onChanged: library.setSearchQuery,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'ابحث باسم السورة أو رقمها...',
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            color: colorScheme.primary,
                          ),
                          suffixIcon: library.searchQuery.isNotEmpty
                              ? IconButton(
                                  tooltip: 'مسح البحث',
                                  onPressed: () {
                                    _searchController.clear();
                                    library.setSearchQuery('');
                                  },
                                  icon: const Icon(Icons.close_rounded),
                                )
                              : null,
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Quick "Continue Reading", Bookmarks, Adhkar & Khatmah Strip
                    if (!isKeyboardVisible) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: _ReadingResumeBar(library: library),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                        child: _AdhkarAndKhatmahRow(library: library),
                      ),
                    ],

                    // Segmented Tabs: All Surahs / Favorites / Recently Played
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: colorScheme.outlineVariant),
                        ),
                        child: TabBar(
                          controller: _tabController,
                          dividerColor: Colors.transparent,
                          indicatorSize: TabBarIndicatorSize.tab,
                          labelPadding:
                              const EdgeInsets.symmetric(horizontal: 4),
                          indicator: BoxDecoration(
                            color: colorScheme.primary,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          labelColor: colorScheme.onPrimary,
                          unselectedLabelColor:
                              colorScheme.onSurface.withValues(alpha: 0.7),
                          labelStyle: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          unselectedLabelStyle:
                              theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          tabs: const [
                            Tab(
                              child: Text(
                                'جميع السور',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Tab(
                              child: Text(
                                'المفضلة',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Tab(
                              child: Text(
                                'آخر ما استمعت إليه',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Tab Views
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          _AllSurahsTab(
                            surahs: library.filteredSurahs,
                            library: library,
                            audio: audio,
                            bottomPadding: bottomListPadding,
                            onDownloadOrManage: (surah) =>
                                _handleDownloadOrManage(
                              context,
                              library,
                              surah,
                            ),
                          ),
                          _FavoritesTab(
                            surahs: library.favoriteSurahs,
                            library: library,
                            audio: audio,
                            bottomPadding: bottomListPadding,
                            onDownloadOrManage: (surah) =>
                                _handleDownloadOrManage(
                              context,
                              library,
                              surah,
                            ),
                          ),
                          _RecentPlaysTab(
                            recents: library.filteredRecentPlays,
                            library: library,
                            audio: audio,
                            bottomPadding: bottomListPadding,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // Floating Mini Player at the bottom (auto-hides while typing in search)
                if (showMiniPlayer)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: MiniPlayer(
                      onOpenFullPlayer: () => FullPlayerScreen.open(context),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _HeaderActionButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final bool showBadge;

  const _HeaderActionButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.showBadge = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: onTap,
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: showBadge
                    ? colorScheme.primary
                    : colorScheme.outlineVariant,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: showBadge
                      ? colorScheme.primary
                      : colorScheme.onSurface.withValues(alpha: 0.85),
                ),
                if (showBadge)
                  Positioned(
                    top: 7,
                    right: 7,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: colorScheme.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AllSurahsTab extends StatelessWidget {
  final List<Surah> surahs;
  final LibraryProvider library;
  final AudioProvider audio;
  final double bottomPadding;
  final ValueChanged<Surah> onDownloadOrManage;

  const _AllSurahsTab({
    required this.surahs,
    required this.library,
    required this.audio,
    required this.bottomPadding,
    required this.onDownloadOrManage,
  });

  @override
  Widget build(BuildContext context) {
    if (surahs.isEmpty) {
      return const _EmptyStateView(
        icon: Icons.search_off_rounded,
        title: 'لا توجد سورة مطابقة للبحث',
        subtitle: 'جرّب البحث باسم السورة مثل "الكهف" أو رقمها مثل "18"',
      );
    }

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPadding),
      itemCount: surahs.length + 1,
      itemBuilder: (context, index) {
        if (index == surahs.length) {
          return const _SubtleDedicationFooter();
        }
        final surah = surahs[index];
        final isCurrent = audio.currentSurah?.number == surah.number &&
            audio.currentReciter?.id == library.selectedReciter.id;

        return SurahCard(
          surah: surah,
          isCurrentSurah: isCurrent,
          isPlaying: isCurrent && audio.isPlaying,
          isFavorite: library.isFavorite(surah.number),
          isOfflineAvailable: library.isOfflineAvailable(surah.number),
          downloadProgress: library.getDownloadProgress(surah.number),
          onTap: () {
            if (isCurrent) {
              audio.togglePlayPause();
            } else {
              audio.playSurah(surah, reciter: library.selectedReciter);
            }
          },
          onToggleFavorite: () => library.toggleFavorite(surah.number),
          onDownloadOrManage: () => onDownloadOrManage(surah),
        );
      },
    );
  }
}

class _FavoritesTab extends StatelessWidget {
  final List<Surah> surahs;
  final LibraryProvider library;
  final AudioProvider audio;
  final double bottomPadding;
  final ValueChanged<Surah> onDownloadOrManage;

  const _FavoritesTab({
    required this.surahs,
    required this.library,
    required this.audio,
    required this.bottomPadding,
    required this.onDownloadOrManage,
  });

  @override
  Widget build(BuildContext context) {
    if (surahs.isEmpty) {
      return const _EmptyStateView(
        icon: Icons.favorite_border_rounded,
        title: 'قائمة المفضلة فارغة',
        subtitle: 'اضغط على أيقونة القلب بجانب أي سورة لحفظها والوصول إليها سريعاً',
      );
    }

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPadding),
      itemCount: surahs.length + 1,
      itemBuilder: (context, index) {
        if (index == surahs.length) {
          return const _SubtleDedicationFooter();
        }
        final surah = surahs[index];
        final isCurrent = audio.currentSurah?.number == surah.number &&
            audio.currentReciter?.id == library.selectedReciter.id;

        return SurahCard(
          surah: surah,
          isCurrentSurah: isCurrent,
          isPlaying: isCurrent && audio.isPlaying,
          isFavorite: true,
          isOfflineAvailable: library.isOfflineAvailable(surah.number),
          downloadProgress: library.getDownloadProgress(surah.number),
          onTap: () {
            if (isCurrent) {
              audio.togglePlayPause();
            } else {
              audio.playSurah(surah, reciter: library.selectedReciter);
            }
          },
          onToggleFavorite: () => library.toggleFavorite(surah.number),
          onDownloadOrManage: () => onDownloadOrManage(surah),
        );
      },
    );
  }
}

class _RecentPlaysTab extends StatelessWidget {
  final List<RecentPlay> recents;
  final LibraryProvider library;
  final AudioProvider audio;
  final double bottomPadding;

  const _RecentPlaysTab({
    required this.recents,
    required this.library,
    required this.audio,
    required this.bottomPadding,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (recents.isEmpty) {
      return const _EmptyStateView(
        icon: Icons.history_rounded,
        title: 'لم تستمع إلى أي سورة بعد',
        subtitle: 'سيظهر هنا سجل تلاواتك الأخيرة لتتمكن من إكمال الاستماع من حيث توقفت',
      );
    }

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPadding),
      itemCount: recents.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'متابعة من حيث توقفت',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colorScheme.onSurface.withValues(alpha: 0.72),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextButton.icon(
                  onPressed: library.clearRecentPlays,
                  icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                  label: const Text('مسح السجل'),
                ),
              ],
            ),
          );
        }

        final item = recents[index - 1];
        final surah = SurahsData.findByNumber(item.surahNumber);
        final reciter = RecitersConfig.findById(item.reciterId);
        final isCurrent = audio.currentSurah?.number == surah.number &&
            audio.currentReciter?.id == reciter.id;

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isCurrent
                  ? colorScheme.primary.withValues(alpha: 0.65)
                  : colorScheme.outlineVariant,
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () {
                library.selectReciter(reciter);
                audio.playSurah(
                  surah,
                  reciter: reciter,
                  startPosition: Duration(milliseconds: item.positionMs),
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(
                            isCurrent && audio.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                surah.fullName,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${reciter.displayName} • ${TimeFormatter.formatRelativeTime(item.playedAt)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurface
                                      .withValues(alpha: 0.62),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          TimeFormatter.formatDuration(
                            Duration(milliseconds: item.positionMs),
                          ),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    if (item.durationMs > 0) ...[
                      const SizedBox(height: 10),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: item.progress,
                            minHeight: 4,
                            backgroundColor: colorScheme.primaryContainer
                                .withValues(alpha: 0.5),
                            valueColor:
                                AlwaysStoppedAnimation(colorScheme.primary),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _EmptyStateView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _EmptyStateView({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 32).clamp(0.0, double.infinity),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer.withValues(alpha: 0.6),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 30, color: colorScheme.primary),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurface.withValues(alpha: 0.62),
                      height: 1.45,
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

class _ReadingResumeBar extends StatelessWidget {
  final LibraryProvider library;

  const _ReadingResumeBar({required this.library});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final lastPos = library.lastReadingPosition;
    final bookmarkCount = library.ayahBookmarks.length;

    final resumeTitle = lastPos != null
        ? 'متابعة القراءة: ${SurahsData.findByNumber(lastPos.surahNumber).fullName} • ص ${lastPos.pageNumber}'
        : 'تصفح المصحف والفواصل';

    return Row(
      children: [
        Expanded(
          child: Material(
            color: colorScheme.primaryContainer.withValues(
              alpha: isDark ? 0.35 : 0.55,
            ),
            borderRadius: BorderRadius.circular(13),
            child: InkWell(
              borderRadius: BorderRadius.circular(13),
              onTap: () {
                if (lastPos != null) {
                  SurahReaderSheet.show(
                    context,
                    initialTabIndex: 0,
                    initialSurahNumber: lastPos.surahNumber,
                    initialPageIndex: lastPos.pageIndex,
                    initialSelectedAyah: lastPos.ayahNumber,
                  );
                } else {
                  SurahReaderSheet.show(
                    context,
                    initialTabIndex: 0,
                    initialSurahNumber: 1,
                  );
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: colorScheme.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.menu_book_rounded,
                      size: 16,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        resumeTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Material(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(13),
          child: InkWell(
            borderRadius: BorderRadius.circular(13),
            onTap: () => SurahReaderSheet.show(
              context,
              initialTabIndex: 1,
              initialSurahNumber: lastPos?.surahNumber ?? 1,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: bookmarkCount > 0
                      ? colorScheme.secondary.withValues(alpha: 0.5)
                      : colorScheme.outlineVariant,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    bookmarkCount > 0
                        ? Icons.bookmarks_rounded
                        : Icons.bookmarks_outlined,
                    size: 16,
                    color: bookmarkCount > 0
                        ? colorScheme.secondary
                        : colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    bookmarkCount > 0 ? 'الفواصل ($bookmarkCount)' : 'الفواصل',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: bookmarkCount > 0
                          ? colorScheme.secondary
                          : colorScheme.onSurface.withValues(alpha: 0.78),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AdhkarAndKhatmahRow extends StatelessWidget {
  final LibraryProvider library;

  const _AdhkarAndKhatmahRow({required this.library});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final isMorning = DateTime.now().hour < 15;
    final activeCategory =
        isMorning ? AdhkarCategory.morning : AdhkarCategory.evening;
    final items = AdhkarData.itemsForCategory(activeCategory);
    final progress = library.getAdhkarProgressToday();
    final completedAdhkar =
        items.where((i) => (progress[i.id] ?? 0) >= i.targetCount).length;

    final khatmah = library.khatmahPlan;
    final String khatmahSubtitle;
    if (khatmah == null) {
      khatmahSubtitle = 'ابدأ ختمة يومية';
    } else if (khatmah.isCompleted) {
      khatmahSubtitle = 'مكتملة 100% ✓';
    } else {
      final rem = khatmah.remainingPagesToday();
      khatmahSubtitle = rem == 0
          ? 'تم ورد اليوم ✓ • ${khatmah.overallPercent}%'
          : 'متبقي $rem ص • ${khatmah.overallPercent}%';
    }

    return Row(
      children: [
        // Adhkar & Tasbih Card
        Expanded(
          child: Material(
            color: colorScheme.surface,
            borderRadius: BorderRadius.circular(13),
            child: InkWell(
              borderRadius: BorderRadius.circular(13),
              onTap: () => AdhkarScreen.open(context),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: colorScheme.secondary
                        .withValues(alpha: isDark ? 0.35 : 0.42),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      activeCategory.icon,
                      size: 17,
                      color: colorScheme.secondary,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'الأذكار والمسبحة',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            completedAdhkar > 0
                                ? '${activeCategory.shortLabel}: $completedAdhkar/${items.length}'
                                : 'صباح • مساء • أوفلاين',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 10.5,
                              color:
                                  colorScheme.onSurface.withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        // Daily Khatmah Tracker Card
        Expanded(
          child: Material(
            color: khatmah != null
                ? colorScheme.primaryContainer.withValues(
                    alpha: isDark ? 0.25 : 0.38,
                  )
                : colorScheme.surface,
            borderRadius: BorderRadius.circular(13),
            child: InkWell(
              borderRadius: BorderRadius.circular(13),
              onTap: () => KhatmahSheet.show(context),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: khatmah != null
                        ? colorScheme.primary.withValues(alpha: 0.4)
                        : colorScheme.outlineVariant,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.track_changes_rounded,
                      size: 17,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'ورد الختمة اليومي',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: colorScheme.primary,
                            ),
                          ),
                          Text(
                            khatmahSubtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 10.5,
                              color:
                                  colorScheme.onSurface.withValues(alpha: 0.65),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SubtleDedicationFooter extends StatelessWidget {
  const _SubtleDedicationFooter();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 12),
      child: Material(
        color: colorScheme.primaryContainer.withValues(
          alpha: isDark ? 0.25 : 0.45,
        ),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => DedicationSheet.show(context),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colorScheme.secondary.withValues(alpha: 0.28),
              ),
            ),
            child: Column(
              children: [
                Text(
                  DedicationSheet.fullDedicationText,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    height: 1.55,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
