import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../data/surah_info_data.dart';
import '../models/reciter.dart';
import '../models/surah.dart';
import '../models/surah_text.dart';
import '../providers/audio_provider.dart';
import '../providers/library_provider.dart';
import '../services/audio_repository.dart';
import '../services/ayah_sync_service.dart';
import '../services/surah_text_service.dart';
import '../utils/time_formatter.dart';

/// لوحة سفلية قابلة للتمدد بأسلوب تطبيق "آيات" (Ayat):
/// - صفحات المصحف القياسية (1..604) بالرسم العثماني مع تتبع تلقائي (أفقي بين الصفحات
///   وعمودي داخل الصفحة الطويلة) باستخدام Selector لتقليل إعادة البناء وحفظ TapGestureRecognizer.
/// - معلومات السورة الكاملة مع مصدر الصوت ووضع التتبع.
class SurahReaderSheet extends StatefulWidget {
  final int initialTabIndex;

  const SurahReaderSheet({
    super.key,
    this.initialTabIndex = 0,
  });

  static Future<void> show(
    BuildContext context, {
    int initialTabIndex = 0,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SurahReaderSheet(initialTabIndex: initialTabIndex),
    );
  }

  @override
  State<SurahReaderSheet> createState() => _SurahReaderSheetState();
}

class _SurahReaderSheetState extends State<SurahReaderSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final SurahTextService _textService = SurahTextService();
  final AyahSyncService _syncService = AyahSyncService();
  final PageController _pageController = PageController();

  int? _loadedSurahNumber;
  String? _loadedTimingKey;

  SurahText? _surahText;
  bool _isLoadingText = false;
  String? _textError;
  SurahTimingData? _preciseTimings;

  bool _autoFollowEnabled = true;
  int _visiblePageIndex = 0;
  bool _isProgrammaticPageJump = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _ensureLoaded(Surah surah, Reciter reciter) {
    if (_loadedSurahNumber != surah.number) {
      _loadedSurahNumber = surah.number;
      _visiblePageIndex = 0;
      _loadSurahText(surah.number);
    }

    final timingKey = '${reciter.id}_${surah.number}';
    if (_loadedTimingKey != timingKey) {
      _loadedTimingKey = timingKey;
      _loadTimings(reciter, surah.number);
    }
  }

  Future<void> _loadSurahText(int surahNumber) async {
    setState(() {
      _isLoadingText = true;
      _textError = null;
      _surahText = null;
    });

    try {
      final loaded = await _textService.getSurahText(surahNumber);
      if (!mounted || _loadedSurahNumber != surahNumber) return;
      setState(() {
        _surahText = loaded;
        _isLoadingText = false;
      });
    } catch (e) {
      if (!mounted || _loadedSurahNumber != surahNumber) return;
      setState(() {
        _textError = e.toString();
        _isLoadingText = false;
      });
    }
  }

  Future<void> _loadTimings(Reciter reciter, int surahNumber) async {
    final key = '${reciter.id}_$surahNumber';
    setState(() => _preciseTimings = null);
    final timings = await _syncService.getPreciseTimings(reciter, surahNumber);
    if (!mounted || _loadedTimingKey != key) return;
    setState(() => _preciseTimings = timings);
  }

  void _jumpToPage(int targetPage, {bool animate = true}) {
    if (!_pageController.hasClients) return;
    final totalPages = _surahText?.pages.length ?? 0;
    if (totalPages == 0) return;
    final clamped = targetPage.clamp(0, totalPages - 1);
    if (clamped == _visiblePageIndex) return;

    _isProgrammaticPageJump = true;
    setState(() => _visiblePageIndex = clamped);
    final future = animate
        ? _pageController.animateToPage(
            clamped,
            duration: const Duration(milliseconds: 340),
            curve: Curves.easeOutCubic,
          )
        : Future<void>.sync(() => _pageController.jumpToPage(clamped));
    future.whenComplete(() => _isProgrammaticPageJump = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    // Only rebuild outer shell when Surah or Reciter identity changes (NOT on every 200ms audio tick!)
    return Selector<AudioProvider, (Surah?, Reciter?)>(
      selector: (_, a) => (a.currentSurah, a.currentReciter),
      builder: (context, track, _) {
        final surah = track.$1;
        final reciter = track.$2;
        if (surah == null || reciter == null) {
          return const SizedBox.shrink();
        }

        if (_loadedSurahNumber != surah.number ||
            _loadedTimingKey != '${reciter.id}_${surah.number}') {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _ensureLoaded(surah, reciter);
          });
        }

        return DraggableScrollableSheet(
          initialChildSize: 0.90,
          minChildSize: 0.52,
          maxChildSize: 0.97,
          expand: false,
          builder: (context, sheetScrollController) {
            return Container(
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF050807)
                    : theme.scaffoldBackgroundColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(26),
                ),
                border: Border(
                  top: BorderSide(color: colorScheme.outlineVariant),
                ),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colorScheme.onSurface.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),

                  // Compact live playback header isolated inside its own Selector
                  _ReaderLiveHeader(surah: surah, reciter: reciter),

                  // Two-tab segmented switcher
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colorScheme.outlineVariant),
                      ),
                      child: TabBar(
                        controller: _tabController,
                        dividerColor: Colors.transparent,
                        indicatorSize: TabBarIndicatorSize.tab,
                        indicator: BoxDecoration(
                          color: colorScheme.primary,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        labelColor: colorScheme.onPrimary,
                        unselectedLabelColor:
                            colorScheme.onSurface.withValues(alpha: 0.7),
                        labelStyle: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        tabs: const [
                          Tab(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.menu_book_rounded, size: 15),
                                SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    'صفحات المصحف',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Tab(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.info_outline_rounded, size: 15),
                                SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    'معلومات السورة',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 6),

                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        // Selector only triggers Mushaf rebuild when the active Ayah actually changes!
                        Selector<AudioProvider, (int?, bool)>(
                          selector: (_, audio) {
                            final st = _surahText;
                            if (st == null || audio.duration <= Duration.zero) {
                              return (null, false);
                            }
                            final ayah = AyahSyncResolver.resolveActiveAyahNumber(
                              surahText: st,
                              position: audio.position,
                              duration: audio.duration,
                              preciseTimings: _preciseTimings,
                            );
                            return (ayah, true);
                          },
                          builder: (context, syncState, _) {
                            final activeAyahNumber = syncState.$1;
                            final hasDuration = syncState.$2;
                            final activePageIndex =
                                (_surahText != null && activeAyahNumber != null)
                                    ? _surahText!.pageIndexForAyah(
                                        activeAyahNumber,
                                      )
                                    : 0;

                            if (_autoFollowEnabled &&
                                _surahText != null &&
                                hasDuration &&
                                activePageIndex != _visiblePageIndex &&
                                _pageController.hasClients) {
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted && _autoFollowEnabled) {
                                  _jumpToPage(activePageIndex);
                                }
                              });
                            }

                            return _MushafPagesTab(
                              surah: surah,
                              surahText: _surahText,
                              isLoading: _isLoadingText,
                              error: _textError,
                              pageController: _pageController,
                              visiblePageIndex: _visiblePageIndex,
                              activeAyahNumber: activeAyahNumber,
                              activePageIndex: activePageIndex,
                              hasPreciseTimings: _preciseTimings != null,
                              autoFollowEnabled: _autoFollowEnabled,
                              onToggleAutoFollow: () {
                                setState(() {
                                  _autoFollowEnabled = !_autoFollowEnabled;
                                });
                                if (_autoFollowEnabled) {
                                  _jumpToPage(activePageIndex);
                                }
                              },
                              onPageChanged: (idx) {
                                if (!_isProgrammaticPageJump) {
                                  setState(() {
                                    _visiblePageIndex = idx;
                                    if (idx != activePageIndex) {
                                      _autoFollowEnabled = false;
                                    }
                                  });
                                }
                              },
                              onJumpToPage: _jumpToPage,
                              onReturnToActiveAyah: () {
                                setState(() => _autoFollowEnabled = true);
                                _jumpToPage(activePageIndex);
                              },
                              onAyahTapped: (ayahNum) {
                                final st = _surahText;
                                if (st == null) return;
                                final audio = context.read<AudioProvider>();
                                final seekTarget = AyahSyncResolver
                                    .resolveSeekPositionForAyah(
                                  surahText: st,
                                  ayahNumber: ayahNum,
                                  duration: audio.duration,
                                  preciseTimings: _preciseTimings,
                                );
                                audio.seek(seekTarget);
                                setState(() => _autoFollowEnabled = true);
                              },
                              onRetry: () => _loadSurahText(surah.number),
                            );
                          },
                        ),
                        _SurahInfoTab(
                          surah: surah,
                          reciter: reciter,
                          surahText: _surahText,
                          hasPreciseTimings: _preciseTimings != null,
                          scrollController: sheetScrollController,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// Lightweight live header updated only when seconds or play state change.
class _ReaderLiveHeader extends StatelessWidget {
  final Surah surah;
  final Reciter reciter;

  const _ReaderLiveHeader({
    required this.surah,
    required this.reciter,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Selector<AudioProvider, (bool, int, int)>(
      selector: (_, a) => (
        a.isPlaying,
        a.position.inSeconds,
        a.duration.inSeconds,
      ),
      builder: (context, state, _) {
        final isPlaying = state.$1;
        final posSec = state.$2;
        final durSec = state.$3;

        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      surah.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      durSec > 0
                          ? '${reciter.shortName} • ${TimeFormatter.formatDuration(Duration(seconds: posSec))} / ${TimeFormatter.formatDuration(Duration(seconds: durSec))}'
                          : reciter.shortName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurface.withValues(alpha: 0.62),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 36,
                height: 36,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    padding: EdgeInsets.zero,
                    shape: const CircleBorder(),
                    backgroundColor: colorScheme.primaryContainer,
                    foregroundColor: colorScheme.primary,
                  ),
                  onPressed: context.read<AudioProvider>().togglePlayPause,
                  child: Icon(
                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              IconButton(
                tooltip: 'إغلاق',
                visualDensity: VisualDensity.compact,
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, size: 22),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MushafPagesTab extends StatelessWidget {
  final Surah surah;
  final SurahText? surahText;
  final bool isLoading;
  final String? error;
  final PageController pageController;
  final int visiblePageIndex;
  final int? activeAyahNumber;
  final int activePageIndex;
  final bool hasPreciseTimings;
  final bool autoFollowEnabled;
  final VoidCallback onToggleAutoFollow;
  final ValueChanged<int> onPageChanged;
  final void Function(int page, {bool animate}) onJumpToPage;
  final VoidCallback onReturnToActiveAyah;
  final ValueChanged<int> onAyahTapped;
  final VoidCallback onRetry;

  const _MushafPagesTab({
    required this.surah,
    required this.surahText,
    required this.isLoading,
    required this.error,
    required this.pageController,
    required this.visiblePageIndex,
    required this.activeAyahNumber,
    required this.activePageIndex,
    required this.hasPreciseTimings,
    required this.autoFollowEnabled,
    required this.onToggleAutoFollow,
    required this.onPageChanged,
    required this.onJumpToPage,
    required this.onReturnToActiveAyah,
    required this.onAyahTapped,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Selector<LibraryProvider, (double, bool, bool)>(
      selector: (_, lib) => (
        lib.quranFontSize,
        lib.canDecreaseFontSize,
        lib.canIncreaseFontSize,
      ),
      builder: (context, fontState, _) {
        final fontSize = fontState.$1;
        final canDec = fontState.$2;
        final canInc = fontState.$3;
        final library = context.read<LibraryProvider>();

        return Column(
          children: [
            // Compact Reading Toolbar: Sync toggle + LTR A- / A+ controls
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Row(
                  children: [
                    Material(
                      color: autoFollowEnabled
                          ? colorScheme.primaryContainer
                          : colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(9),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(9),
                        onTap: onToggleAutoFollow,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                autoFollowEnabled
                                    ? Icons.sync_rounded
                                    : Icons.sync_disabled_rounded,
                                size: 14,
                                color: autoFollowEnabled
                                    ? colorScheme.primary
                                    : colorScheme.onSurface
                                        .withValues(alpha: 0.55),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                autoFollowEnabled
                                    ? 'تتبع الصوت'
                                    : 'تتبع متوقف',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: autoFollowEnabled
                                      ? colorScheme.primary
                                      : colorScheme.onSurface
                                          .withValues(alpha: 0.6),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        hasPreciseTimings ? 'توقيت دقيق' : 'تتبع تقريبي',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.55),
                          fontSize: 11,
                        ),
                      ),
                    ),
                    // Force LTR so A- and A+ render cleanly (never -A / +A)
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _FontSizeButton(
                            label: 'A-',
                            enabled: canDec,
                            onTap: library.decreaseQuranFontSize,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 7),
                            child: Text(
                              '${fontSize.round()}',
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: colorScheme.primary,
                              ),
                            ),
                          ),
                          _FontSizeButton(
                            label: 'A+',
                            enabled: canInc,
                            onTap: library.increaseQuranFontSize,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            Expanded(
              child: _buildBody(context, theme, colorScheme, isDark, fontSize),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    ThemeData theme,
    ColorScheme colorScheme,
    bool isDark,
    double fontSize,
  ) {
    if (isLoading || (surahText == null && error == null)) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: colorScheme.primary),
            const SizedBox(height: 14),
            Text(
              'جاري تجهيز صفحات ${surah.fullName}...',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
          ],
        ),
      );
    }

    if (error != null || surahText == null || surahText!.pages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off_rounded,
                size: 42,
                color: colorScheme.onSurface.withValues(alpha: 0.45),
              ),
              const SizedBox(height: 12),
              Text(
                'تعذّر تحميل صفحات ${surah.fullName}',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'تأكد من اتصالك بالإنترنت لتحميل السورة لأول مرة؛ وبعدها ستُحفظ تلقائياً لتعمل بدون إنترنت.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.62),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      );
    }

    final pages = surahText!.pages;
    final safeVisibleIdx = visiblePageIndex.clamp(0, pages.length - 1);
    final currentGroup = pages[safeVisibleIdx];

    return Column(
      children: [
        if (!autoFollowEnabled &&
            activeAyahNumber != null &&
            safeVisibleIdx != activePageIndex)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: ActionChip(
              visualDensity: VisualDensity.compact,
              avatar: Icon(
                Icons.my_location_rounded,
                size: 15,
                color: colorScheme.primary,
              ),
              label: Text(
                'العودة للآية الحالية (${SurahText.toArabicDigits(activeAyahNumber!)})',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              backgroundColor: colorScheme.primaryContainer,
              side: BorderSide(
                color: colorScheme.primary.withValues(alpha: 0.4),
              ),
              onPressed: onReturnToActiveAyah,
            ),
          ),

        // Ayat-style swipeable Mushaf Pages
        Expanded(
          child: PageView.builder(
            controller: pageController,
            physics: const BouncingScrollPhysics(),
            itemCount: pages.length,
            onPageChanged: onPageChanged,
            itemBuilder: (context, pageIdx) {
              final group = pages[pageIdx];
              return _MushafPageCard(
                surah: surah,
                surahText: surahText!,
                pageGroup: group,
                fontSize: fontSize,
                activeAyahNumber: activeAyahNumber,
                autoFollowEnabled: autoFollowEnabled,
                onAyahTapped: onAyahTapped,
              );
            },
          ),
        ),

        // Compact bottom Mushaf page navigation footer
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
          child: SafeArea(
            top: false,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton.outlined(
                  tooltip: 'الصفحة السابقة',
                  visualDensity: VisualDensity.compact,
                  onPressed: safeVisibleIdx > 0
                      ? () => onJumpToPage(safeVisibleIdx - 1)
                      : null,
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'صفحة المصحف ${SurahText.toArabicDigits(currentGroup.pageNumber)} • الجزء ${SurahText.toArabicDigits(currentGroup.juzNumber)}',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colorScheme.primary,
                        ),
                      ),
                      Text(
                        pages.length > 1
                            ? 'صفحة ${safeVisibleIdx + 1} من ${pages.length} • اضغط على أي آية للانتقال إليها'
                            : 'اضغط على أي آية للانتقال إليها • محفوظة أوفلاين',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.52),
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton.outlined(
                  tooltip: 'الصفحة التالية',
                  visualDensity: VisualDensity.compact,
                  onPressed: safeVisibleIdx < pages.length - 1
                      ? () => onJumpToPage(safeVisibleIdx + 1)
                      : null,
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// بطاقة صفحة مصحف قياسية بأسلوب تطبيق "آيات" (Ayat):
/// - تحتفظ بـ TapGestureRecognizer مخزّنة في الذاكرة دون إعادة إنشائها مع نبضات الصوت.
/// - تحسب موضع الآية النشطة بدقة وتمرّر الصفحة عمودياً تلقائياً لتبقى الآية مرئية دوماً.
class _MushafPageCard extends StatefulWidget {
  final Surah surah;
  final SurahText surahText;
  final MushafPageGroup pageGroup;
  final double fontSize;
  final int? activeAyahNumber;
  final bool autoFollowEnabled;
  final ValueChanged<int> onAyahTapped;

  const _MushafPageCard({
    required this.surah,
    required this.surahText,
    required this.pageGroup,
    required this.fontSize,
    required this.activeAyahNumber,
    required this.autoFollowEnabled,
    required this.onAyahTapped,
  });

  @override
  State<_MushafPageCard> createState() => _MushafPageCardState();
}

class _MushafPageCardState extends State<_MushafPageCard> {
  final ScrollController _verticalController = ScrollController();
  final Map<int, TapGestureRecognizer> _recognizers = {};
  double _lastContentWidth = 0;

  @override
  void initState() {
    super.initState();
    _rebuildRecognizers();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToActiveAyah(animate: false);
    });
  }

  @override
  void didUpdateWidget(covariant _MushafPageCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageGroup.pageNumber != widget.pageGroup.pageNumber ||
        oldWidget.pageGroup.ayahs.length != widget.pageGroup.ayahs.length) {
      _rebuildRecognizers();
    }
    if (widget.autoFollowEnabled &&
        widget.activeAyahNumber != oldWidget.activeAyahNumber) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToActiveAyah(animate: true);
      });
    }
  }

  void _rebuildRecognizers() {
    for (final r in _recognizers.values) {
      r.dispose();
    }
    _recognizers.clear();
    for (final ayah in widget.pageGroup.ayahs) {
      final num = ayah.numberInSurah;
      _recognizers[num] = TapGestureRecognizer()
        ..onTap = () => widget.onAyahTapped(num);
    }
  }

  void _scrollToActiveAyah({required bool animate}) {
    if (!mounted || !_verticalController.hasClients) return;
    final activeNum = widget.activeAyahNumber;
    if (activeNum == null || !widget.pageGroup.containsAyah(activeNum)) return;
    if (_lastContentWidth <= 0) return;

    final maxScroll = _verticalController.position.maxScrollExtent;
    if (maxScroll <= 0) return;

    // Compute exact character offset of the active Ayah inside the page paragraph
    var charOffset = 0;
    final buffer = StringBuffer();
    for (final ayah in widget.pageGroup.ayahs) {
      if (ayah.numberInSurah == activeNum) {
        charOffset = buffer.length;
      }
      buffer
        ..write(ayah.text)
        ..write(' ﴿')
        ..write(SurahText.toArabicDigits(ayah.numberInSurah))
        ..write('﴾  ');
    }

    final painter = TextPainter(
      text: TextSpan(
        text: buffer.toString(),
        style: GoogleFonts.amiri(fontSize: widget.fontSize, height: 2.1),
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.justify,
    )..layout(maxWidth: _lastContentWidth);

    final caretOffset = painter.getOffsetForCaret(
      TextPosition(offset: charOffset),
      Rect.zero,
    );
    painter.dispose();

    final bismillahOffset = (widget.pageGroup.isFirstPageOfSurah &&
            widget.surahText.showBismillahHeader)
        ? 68.0
        : 0.0;
    final viewportHeight = _verticalController.position.viewportDimension;
    final targetOffset =
        (bismillahOffset + caretOffset.dy - (viewportHeight * 0.25))
            .clamp(0.0, maxScroll);

    if ((targetOffset - _verticalController.offset).abs() < 16) return;

    if (animate) {
      _verticalController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    } else {
      _verticalController.jumpTo(targetOffset);
    }
  }

  @override
  void dispose() {
    _verticalController.dispose();
    for (final r in _recognizers.values) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final paperColor =
        isDark ? const Color(0xFF090E0C) : const Color(0xFFFCF9F2);
    final outerBorderColor = isDark
        ? colorScheme.secondary.withValues(alpha: 0.32)
        : colorScheme.secondary.withValues(alpha: 0.45);
    final innerBorderColor = isDark
        ? colorScheme.primary.withValues(alpha: 0.25)
        : colorScheme.primary.withValues(alpha: 0.22);
    final textColor =
        isDark ? const Color(0xFFEEF4F0) : const Color(0xFF1A241E);
    final activeHighlightBg = isDark
        ? colorScheme.primary.withValues(alpha: 0.24)
        : colorScheme.primary.withValues(alpha: 0.14);

    final baseStyle = GoogleFonts.amiri(
      fontSize: widget.fontSize,
      height: 2.1,
      color: textColor,
    );

    final activeStyle = baseStyle.copyWith(
      backgroundColor: activeHighlightBg,
      color: isDark ? const Color(0xFFFFFFFF) : colorScheme.primary,
    );

    final markerStyle = GoogleFonts.amiri(
      fontSize: (widget.fontSize * 0.78).clamp(15.0, 28.0),
      color: colorScheme.secondary,
      fontWeight: FontWeight.w700,
    );

    final spans = <InlineSpan>[];
    for (final ayah in widget.pageGroup.ayahs) {
      final isActive = widget.activeAyahNumber == ayah.numberInSurah;
      final recognizer = _recognizers[ayah.numberInSurah];

      spans.add(
        TextSpan(
          text: '${ayah.text} ',
          style: isActive ? activeStyle : baseStyle,
          recognizer: recognizer,
        ),
      );
      spans.add(
        TextSpan(
          text: '﴿${SurahText.toArabicDigits(ayah.numberInSurah)}﴾  ',
          style: isActive
              ? markerStyle.copyWith(backgroundColor: activeHighlightBg)
              : markerStyle,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      child: Container(
        decoration: BoxDecoration(
          color: paperColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: outerBorderColor, width: 1.4),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        padding: const EdgeInsets.all(5),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: innerBorderColor, width: 1),
          ),
          child: Column(
            children: [
              // Mushaf Page Header
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withValues(
                    alpha: isDark ? 0.3 : 0.4,
                  ),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(14),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      widget.surah.fullName,
                      style: GoogleFonts.amiri(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.primary,
                      ),
                    ),
                    Text(
                      'الجزء ${SurahText.toArabicDigits(widget.pageGroup.juzNumber)}',
                      style: GoogleFonts.amiri(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.secondary,
                      ),
                    ),
                  ],
                ),
              ),

              // Vertically Auto-Scrolling Ayahs inside the Mushaf Page
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    _lastContentWidth =
                        (constraints.maxWidth - 32).clamp(100.0, 2000.0);
                    return SingleChildScrollView(
                      controller: _verticalController,
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                      child: Column(
                        children: [
                          if (widget.pageGroup.isFirstPageOfSurah &&
                              widget.surahText.showBismillahHeader) ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 12,
                              ),
                              margin: const EdgeInsets.only(bottom: 10),
                              decoration: BoxDecoration(
                                color: colorScheme.primaryContainer.withValues(
                                  alpha: isDark ? 0.25 : 0.35,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: colorScheme.secondary
                                      .withValues(alpha: 0.32),
                                ),
                              ),
                              child: Text(
                                'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.amiri(
                                  fontSize:
                                      (widget.fontSize + 1).clamp(20.0, 34.0),
                                  fontWeight: FontWeight.w700,
                                  color: colorScheme.primary,
                                ),
                              ),
                            ),
                          ],
                          Text.rich(
                            TextSpan(children: spans),
                            textAlign: TextAlign.justify,
                            textDirection: TextDirection.rtl,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              // Ornamental Page Number Footer
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.secondary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    SurahText.toArabicDigits(widget.pageGroup.pageNumber),
                    style: GoogleFonts.amiri(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: colorScheme.secondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SurahInfoTab extends StatelessWidget {
  final Surah surah;
  final Reciter reciter;
  final SurahText? surahText;
  final bool hasPreciseTimings;
  final ScrollController scrollController;

  const _SurahInfoTab({
    required this.surah,
    required this.reciter,
    required this.surahText,
    required this.hasPreciseTimings,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final revelationOrder = SurahInfoData.getRevelationOrder(surah.number);
    final summary = SurahInfoData.getSummary(surah);
    final sourceOrigin = context.select<AudioProvider, AudioSourceOrigin?>(
      (a) => a.currentSourceOrigin,
    );

    final pages = surahText?.pages ?? const <MushafPageGroup>[];
    final pageRangeLabel = pages.isEmpty
        ? null
        : (pages.length == 1
            ? 'صفحة ${pages.first.pageNumber}'
            : 'صفحة ${pages.first.pageNumber} - ${pages.last.pageNumber}');

    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.auto_stories_rounded,
                    color: colorScheme.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'بطاقة السورة',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _InfoMetricTile(
                    label: 'اسم السورة',
                    value: surah.fullName,
                    icon: Icons.menu_book_outlined,
                  ),
                  _InfoMetricTile(
                    label: 'رقمها في المصحف',
                    value: '${surah.number} من 114',
                    icon: Icons.tag_rounded,
                  ),
                  _InfoMetricTile(
                    label: 'مكان النزول',
                    value: surah.revelationType.arabicLabel,
                    icon: Icons.location_on_outlined,
                  ),
                  _InfoMetricTile(
                    label: 'عدد الآيات',
                    value: surah.ayahCountLabel,
                    icon: Icons.format_list_numbered_rtl_rounded,
                  ),
                  _InfoMetricTile(
                    label: 'ترتيب النزول',
                    value: 'رقم $revelationOrder',
                    icon: Icons.timeline_rounded,
                  ),
                  if (pageRangeLabel != null)
                    _InfoMetricTile(
                      label: 'صفحات المصحف',
                      value: pageRangeLabel,
                      icon: Icons.import_contacts_rounded,
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.lightbulb_outline_rounded,
                    color: colorScheme.secondary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'نبذة مختصرة',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                summary,
                style: theme.textTheme.bodyMedium?.copyWith(
                  height: 1.7,
                  color: colorScheme.onSurface.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.headphones_rounded,
                    color: colorScheme.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'معلومات التلاوة والتتبع الصوتي',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _DetailRow(label: 'القارئ', value: reciter.displayName),
              _DetailRow(
                label: 'الرواية والأسلوب',
                value: '${reciter.riwayah} • ${reciter.style}',
              ),
              _DetailRow(label: 'البلد', value: reciter.country),
              _DetailRow(
                label: 'مصدر الصوت',
                value: sourceOrigin != null
                    ? (sourceOrigin.isOffline
                        ? '${sourceOrigin.arabicLabel} (بدون إنترنت)'
                        : 'بث مباشر عبر الإنترنت')
                    : 'جاهز للاستئناف',
                highlight: sourceOrigin?.isOffline ?? false,
              ),
              _DetailRow(
                label: 'وضع تتبع الآيات',
                value: hasPreciseTimings
                    ? 'توقيت دقيق للآيات (محفوظ محلياً)'
                    : 'تتبع تقريبي موزون حسب طول الآيات',
                highlight: hasPreciseTimings,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FontSizeButton extends StatelessWidget {
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  const _FontSizeButton({
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: enabled
          ? colorScheme.primaryContainer
          : colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          child: Text(
            label,
            textDirection: TextDirection.ltr,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: enabled
                      ? colorScheme.primary
                      : colorScheme.onSurface.withValues(alpha: 0.3),
                ),
          ),
        ),
      ),
    );
  }
}

class _InfoMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _InfoMetricTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      constraints: const BoxConstraints(minWidth: 136),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: colorScheme.primary),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.58),
                ),
              ),
              Text(
                value,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _DetailRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurface.withValues(alpha: 0.62),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: highlight ? colorScheme.primary : colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
