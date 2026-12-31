import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../data/surah_info_data.dart';
import '../data/surahs_data.dart';
import '../models/reading_position.dart';
import '../models/reciter.dart';
import '../models/surah.dart';
import '../models/surah_text.dart';
import '../providers/audio_provider.dart';
import '../providers/download_provider.dart';
import '../providers/library_provider.dart';
import '../services/audio_repository.dart';
import '../services/ayah_audio_service.dart';
import '../services/ayah_sync_service.dart';
import '../services/surah_text_service.dart';
import '../utils/time_formatter.dart';
import 'ayah_card_share_sheet.dart';
import 'ayah_tafsir_sheet.dart';
import 'hifz_range_sheet.dart';

/// لوحة سفلية متطورة لقراءة صفحات المصحف بأسلوب تطبيق «آيات»:
/// - حفظ تلقائي لموضع القراءة (آخر سورة وصفحة وآية) في SharedPreferences.
/// - علامات مرجعية يدوية (Bookmarks) على أي آية مع تمييز بصري وتبويب وصول سريع.
/// - تشغيل منفصل ودقيق 100% لأي آية عبر EveryAyah مع تخزين مؤقت وتكرار للحفظ.
/// - تتبع صوتي دقيق بالملي ثانية للقراء المدعومين بدون إزاحة البسملة.
class SurahReaderSheet extends StatefulWidget {
  final int initialTabIndex;
  final int? initialSurahNumber;
  final int? initialPageIndex;
  final int? initialSelectedAyah;

  const SurahReaderSheet({
    super.key,
    this.initialTabIndex = 0,
    this.initialSurahNumber,
    this.initialPageIndex,
    this.initialSelectedAyah,
  });

  static Future<void> show(
    BuildContext context, {
    int initialTabIndex = 0,
    int? initialSurahNumber,
    int? initialPageIndex,
    int? initialSelectedAyah,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      builder: (_) => SurahReaderSheet(
        initialTabIndex: initialTabIndex,
        initialSurahNumber: initialSurahNumber,
        initialPageIndex: initialPageIndex,
        initialSelectedAyah: initialSelectedAyah,
      ),
    );
  }

  @override
  State<SurahReaderSheet> createState() => _SurahReaderSheetState();
}

class _SurahReaderSheetState extends State<SurahReaderSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();
  final SurahTextService _textService = SurahTextService();
  final AyahSyncService _syncService = AyahSyncService();
  final AyahAudioService _ayahAudioService = AyahAudioService();
  final PageController _pageController = PageController();

  late int _viewingSurahNumber;
  int? _loadedSurahNumber;
  String? _loadedTimingKey;

  SurahText? _surahText;
  bool _isLoadingText = false;
  String? _textError;
  SurahTimingData? _preciseTimings;

  bool _autoFollowEnabled = true;
  int _visiblePageIndex = 0;
  bool _isProgrammaticPageJump = false;

  bool _isFullScreen = false;
  bool _showFullScreenHud = false;
  bool _systemUiHidden = false;
  bool _wakelockAcquiredByReader = false;

  bool _recitationMode = false;
  final Set<int> _revealedAyahs = {};

  int? _pendingInitialPageIndex;
  int? _pendingTargetAyah;
  int? _selectedAyahNumber;

  late final LibraryProvider _libraryRef;
  DownloadProvider? _downloadProviderRef;

  @override
  void initState() {
    super.initState();
    _libraryRef = context.read<LibraryProvider>();
    try {
      _downloadProviderRef = context.read<DownloadProvider>();
    } catch (_) {
      _downloadProviderRef = null;
    }
    final audio = context.read<AudioProvider>();

    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );

    _viewingSurahNumber = widget.initialSurahNumber ??
        audio.currentSurah?.number ??
        _libraryRef.lastReadingPosition?.surahNumber ??
        1;

    _pendingInitialPageIndex = widget.initialPageIndex;
    _pendingTargetAyah = widget.initialSelectedAyah;
    _selectedAyahNumber = widget.initialSelectedAyah;

    // If opened directly to a bookmark or saved reading position, start in reading mode
    if (widget.initialSurahNumber != null ||
        widget.initialPageIndex != null ||
        widget.initialSelectedAyah != null) {
      _autoFollowEnabled = false;
    }
  }

  @override
  void dispose() {
    _restoreSystemUiAndWakelock();
    _persistCurrentReadingPosition();
    _ayahAudioService.dispose();
    _tabController.dispose();
    _pageController.dispose();
    _sheetController.dispose();
    super.dispose();
  }

  Future<void> _enterFullScreen() async {
    if (_isFullScreen) return;
    if (_tabController.index != 0) {
      _tabController.animateTo(0);
    }

    setState(() {
      _isFullScreen = true;
      _showFullScreenHud = false;
    });

    if (_sheetController.isAttached) {
      _sheetController.animateTo(
        1.0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }

    _systemUiHidden = true;
    try {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } catch (_) {}

    _wakelockAcquiredByReader = true;
    try {
      await WakelockPlus.enable();
    } catch (_) {}
  }

  Future<void> _exitFullScreen() async {
    if (!_isFullScreen) return;

    setState(() {
      _isFullScreen = false;
      _showFullScreenHud = false;
    });

    _restoreSystemUiAndWakelock();

    if (_sheetController.isAttached) {
      _sheetController.animateTo(
        0.92,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _toggleFullScreen() {
    if (_isFullScreen) {
      _exitFullScreen();
    } else {
      _enterFullScreen();
    }
  }

  void _toggleFullScreenHud() {
    if (!_isFullScreen) return;
    setState(() => _showFullScreenHud = !_showFullScreenHud);
  }

  void _restoreSystemUiAndWakelock() {
    if (_systemUiHidden) {
      _systemUiHidden = false;
      try {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      } catch (_) {}
    }

    if (_wakelockAcquiredByReader) {
      _wakelockAcquiredByReader = false;
      final keepAwakeForDownload =
          _downloadProviderRef?.hasAnyActiveDownload ?? false;
      if (!keepAwakeForDownload) {
        try {
          WakelockPlus.disable();
        } catch (_) {}
      }
    }
  }

  void _persistCurrentReadingPosition() {
    final st = _surahText;
    if (st == null || st.pages.isEmpty) return;
    final safeIdx = _visiblePageIndex.clamp(0, st.pages.length - 1);
    final group = st.pages[safeIdx];
    final ayahNum = (_selectedAyahNumber != null &&
            group.containsAyah(_selectedAyahNumber!))
        ? _selectedAyahNumber!
        : group.ayahs.first.numberInSurah;

    _libraryRef.saveReadingPosition(
      ReadingPosition(
        surahNumber: st.surahNumber,
        pageNumber: group.pageNumber,
        pageIndex: safeIdx,
        ayahNumber: ayahNum,
        updatedAt: DateTime.now(),
      ),
    );
  }

  void _ensureLoaded(int surahNumber, Reciter reciter) {
    if (_loadedSurahNumber != surahNumber) {
      _loadedSurahNumber = surahNumber;
      _visiblePageIndex = 0;
      _loadSurahText(surahNumber);
    }

    final timingKey = '${reciter.id}_$surahNumber';
    if (_loadedTimingKey != timingKey) {
      _loadedTimingKey = timingKey;
      _loadTimings(reciter, surahNumber);
    }
  }

  Future<void> _loadSurahText(int surahNumber) async {
    setState(() {
      _isLoadingText = true;
      _textError = null;
      _surahText = null;
      _revealedAyahs.clear();
    });

    try {
      final loaded = await _textService.getSurahText(surahNumber);
      if (!mounted || _loadedSurahNumber != surahNumber) return;

      // Determine which page to restore (explicit target > saved per-surah position > 0)
      var targetPageIdx = 0;
      if (_pendingTargetAyah != null) {
        targetPageIdx = loaded.pageIndexForAyah(_pendingTargetAyah!);
      } else if (_pendingInitialPageIndex != null) {
        targetPageIdx =
            _pendingInitialPageIndex!.clamp(0, loaded.pages.length - 1);
      } else if (!_autoFollowEnabled ||
          !context.read<AudioProvider>().isPlaying) {
        final saved = _libraryRef.getSavedPositionForSurah(surahNumber);
        if (saved != null && loaded.pages.isNotEmpty) {
          targetPageIdx = saved.pageIndex.clamp(0, loaded.pages.length - 1);
        }
      }

      _pendingInitialPageIndex = null;
      _pendingTargetAyah = null;

      setState(() {
        _surahText = loaded;
        _visiblePageIndex = targetPageIdx;
        _isLoadingText = false;
      });

      if (targetPageIdx > 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _pageController.hasClients) {
            _jumpToPage(targetPageIdx, animate: false);
          }
        });
      }

      _persistCurrentReadingPosition();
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

    _isProgrammaticPageJump = true;
    setState(() => _visiblePageIndex = clamped);
    final future = animate
        ? _pageController.animateToPage(
            clamped,
            duration: const Duration(milliseconds: 340),
            curve: Curves.easeOutCubic,
          )
        : Future<void>.sync(() => _pageController.jumpToPage(clamped));
    future.whenComplete(() {
      _isProgrammaticPageJump = false;
      if (mounted) _persistCurrentReadingPosition();
    });
  }

  void _navigateToBookmarkOrPosition({
    required int surahNumber,
    int? pageIndex,
    int? ayahNumber,
  }) {
    _ayahAudioService.stop();
    setState(() {
      _autoFollowEnabled = false;
      _selectedAyahNumber = ayahNumber;
      _pendingInitialPageIndex = pageIndex;
      _pendingTargetAyah = ayahNumber;
    });

    if (_viewingSurahNumber == surahNumber && _surahText != null) {
      final idx = ayahNumber != null
          ? _surahText!.pageIndexForAyah(ayahNumber)
          : (pageIndex ?? 0);
      _tabController.animateTo(0);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _jumpToPage(idx);
      });
    } else {
      setState(() => _viewingSurahNumber = surahNumber);
      _tabController.animateTo(0);
    }
  }

  Future<void> _playIsolatedAyah(int ayahNumber, Reciter reciter) async {
    // Pause main Surah player so two audio streams never talk over each other
    final audio = context.read<AudioProvider>();
    if (audio.isPlaying) {
      await audio.togglePlayPause();
    }
    await _ayahAudioService.playAyah(
      reciter: reciter,
      surahNumber: _viewingSurahNumber,
      ayahNumber: ayahNumber,
    );
  }

  Future<void> _openHifzRangePicker(Surah surah, Reciter reciter) async {
    final st = _surahText;
    var defaultStart = _selectedAyahNumber ?? 1;
    if (_selectedAyahNumber == null && st != null && st.pages.isNotEmpty) {
      final safeIdx = _visiblePageIndex.clamp(0, st.pages.length - 1);
      defaultStart = st.pages[safeIdx].ayahs.first.numberInSurah;
    }
    final defaultEnd = (defaultStart + 4).clamp(defaultStart, surah.ayahCount);

    final config = await HifzRangeSheet.show(
      context,
      surah: surah,
      initialStartAyah: defaultStart,
      initialEndAyah: defaultEnd,
      activeConfig: _ayahAudioService.state.value.rangeConfig,
    );
    if (config == null || !mounted) return;

    // Pause main Surah audio so Hifz range playback never overlaps it
    final audio = context.read<AudioProvider>();
    if (audio.isPlaying) {
      await audio.togglePlayPause();
    }

    setState(() {
      _autoFollowEnabled = false;
      _selectedAyahNumber = null;
    });

    if (st != null) {
      final targetIdx = st.pageIndexForAyah(config.startAyah);
      if (targetIdx != _visiblePageIndex) {
        _jumpToPage(targetIdx);
      }
    }

    await _ayahAudioService.playRange(
      reciter: reciter,
      surahNumber: surah.number,
      config: config,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Selector<AudioProvider, (Surah?, Reciter?)>(
      selector: (_, a) => (a.currentSurah, a.currentReciter),
      builder: (context, track, _) {
        final playingSurah = track.$1;
        final reciter =
            track.$2 ?? context.read<LibraryProvider>().selectedReciter;

        // If user was following active audio and audio advanced to next Surah, follow it
        if (_autoFollowEnabled &&
            playingSurah != null &&
            playingSurah.number != _viewingSurahNumber &&
            widget.initialSurahNumber == null) {
          _viewingSurahNumber = playingSurah.number;
        }

        final surah = SurahsData.findByNumber(_viewingSurahNumber);
        final isViewingPlayingSurah = playingSurah?.number == surah.number;

        if (_loadedSurahNumber != surah.number ||
            _loadedTimingKey != '${reciter.id}_${surah.number}') {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _ensureLoaded(surah.number, reciter);
          });
        }

        final topSafeInset = MediaQuery.paddingOf(context).top;

        return PopScope(
          canPop: !_isFullScreen,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _isFullScreen) {
              _exitFullScreen();
            }
          },
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.only(top: _isFullScreen ? 0 : topSafeInset),
            child: DraggableScrollableSheet(
              controller: _sheetController,
              initialChildSize: 0.92,
              minChildSize: 0.54,
              maxChildSize: 1.0,
              expand: false,
              builder: (context, sheetScrollController) {
                return Container(
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF050807)
                        : theme.scaffoldBackgroundColor,
                    borderRadius: _isFullScreen
                        ? BorderRadius.zero
                        : const BorderRadius.vertical(
                            top: Radius.circular(26),
                          ),
                    border: _isFullScreen
                        ? null
                        : Border(
                            top: BorderSide(color: colorScheme.outlineVariant),
                          ),
                  ),
                  child: Column(
                    children: [
                      if (!_isFullScreen) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: colorScheme.onSurface.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),

                        // Compact Live Header
                        _ReaderLiveHeader(
                          surah: surah,
                          reciter: reciter,
                          isViewingPlayingSurah: isViewingPlayingSurah,
                          onStopAyahPlayer: _ayahAudioService.stop,
                        ),

                        // 3-Tab Segmented Switcher: Mushaf / Bookmarks / Info
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Container(
                            height: 38,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12),
                              border:
                                  Border.all(color: colorScheme.outlineVariant),
                            ),
                            child: TabBar(
                              controller: _tabController,
                              dividerColor: Colors.transparent,
                              indicatorSize: TabBarIndicatorSize.tab,
                              labelPadding:
                                  const EdgeInsets.symmetric(horizontal: 4),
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
                                      Icon(Icons.menu_book_rounded, size: 14),
                                      SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          'المصحف',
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
                                      Icon(Icons.bookmarks_outlined, size: 14),
                                      SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          'العلامات',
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
                                      Icon(Icons.info_outline_rounded,
                                          size: 14),
                                      SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          'معلومات',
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
                      ],

                      Expanded(
                        key: const ValueKey('reader_tab_bar_view_expanded'),
                        child: TabBarView(
                          controller: _tabController,
                          physics: _isFullScreen
                              ? const NeverScrollableScrollPhysics()
                              : null,
                          children: [
                            // Tab 1: Ayat-style Mushaf Pages + Auto-Save + Single-Ayah Playback
                            Selector<AudioProvider, (int?, bool, bool)>(
                              selector: (_, audio) {
                                final st = _surahText;
                                if (!isViewingPlayingSurah ||
                                    st == null ||
                                    audio.duration <= Duration.zero) {
                                  return (null, false, false);
                                }
                                final exact =
                                    AyahSyncResolver.isExactDurationMatch(
                                  audioDuration: audio.duration,
                                  preciseTimings: _preciseTimings,
                                );
                                final ayah =
                                    AyahSyncResolver.resolveActiveAyahNumber(
                                  surahText: st,
                                  position: audio.position,
                                  duration: audio.duration,
                                  preciseTimings: _preciseTimings,
                                );
                                return (ayah, true, exact);
                              },
                              builder: (context, syncState, _) {
                                final activeAyahNumber = syncState.$1;
                                final hasDuration = syncState.$2;
                                final isExactSync = syncState.$3;

                                final activePageIndex = (_surahText != null &&
                                        activeAyahNumber != null)
                                    ? _surahText!.pageIndexForAyah(
                                        activeAyahNumber,
                                      )
                                    : 0;

                                if (_autoFollowEnabled &&
                                    isViewingPlayingSurah &&
                                    _surahText != null &&
                                    hasDuration &&
                                    activePageIndex != _visiblePageIndex &&
                                    _pageController.hasClients) {
                                  WidgetsBinding.instance
                                      .addPostFrameCallback((_) {
                                    if (mounted && _autoFollowEnabled) {
                                      _jumpToPage(activePageIndex);
                                    }
                                  });
                                }

                                return _MushafPagesTab(
                                  surah: surah,
                                  reciter: reciter,
                                  surahText: _surahText,
                                  isLoading: _isLoadingText,
                                  error: _textError,
                                  pageController: _pageController,
                                  visiblePageIndex: _visiblePageIndex,
                                  activeAyahNumber: activeAyahNumber,
                                  selectedAyahNumber: _selectedAyahNumber,
                                  activePageIndex: activePageIndex,
                                  isViewingPlayingSurah: isViewingPlayingSurah,
                                  isExactSync: isExactSync,
                                  autoFollowEnabled: _autoFollowEnabled,
                                  isFullScreen: _isFullScreen,
                                  showFullScreenHud: _showFullScreenHud,
                                  recitationMode: _recitationMode,
                                  revealedAyahs: Set<int>.unmodifiable(
                                    _revealedAyahs,
                                  ),
                                  ayahAudioService: _ayahAudioService,
                                  onToggleAutoFollow: () {
                                    setState(() {
                                      _autoFollowEnabled = !_autoFollowEnabled;
                                    });
                                    if (_autoFollowEnabled &&
                                        isViewingPlayingSurah) {
                                      _jumpToPage(activePageIndex);
                                    }
                                  },
                                  onToggleFullScreen: _toggleFullScreen,
                                  onToggleFullScreenHud: _toggleFullScreenHud,
                                  onOpenHifzRange: () =>
                                      _openHifzRangePicker(surah, reciter),
                                  onToggleRecitationMode: () {
                                    setState(() {
                                      _recitationMode = !_recitationMode;
                                      _revealedAyahs.clear();
                                    });
                                  },
                                  onRevealAllAyahs: () {
                                    final st = _surahText;
                                    if (st == null) return;
                                    setState(() {
                                      _revealedAyahs.addAll(
                                        st.ayahs.map((a) => a.numberInSurah),
                                      );
                                    });
                                  },
                                  onHideAllAyahs: () {
                                    setState(() => _revealedAyahs.clear());
                                  },
                                  onStopAyahPlayer: _ayahAudioService.stop,
                                  onPageChanged: (idx) {
                                    if (!_isProgrammaticPageJump) {
                                      setState(() {
                                        _visiblePageIndex = idx;
                                        if (idx != activePageIndex) {
                                          _autoFollowEnabled = false;
                                        }
                                      });
                                      _persistCurrentReadingPosition();
                                    }
                                  },
                                  onJumpToPage: _jumpToPage,
                                  onReturnToActiveAyah: () {
                                    setState(() => _autoFollowEnabled = true);
                                    _jumpToPage(activePageIndex);
                                  },
                                  onAyahTapped: (ayahNum) {
                                    if (_recitationMode &&
                                        !_revealedAyahs.contains(ayahNum)) {
                                      setState(
                                        () => _revealedAyahs.add(ayahNum),
                                      );
                                      return;
                                    }
                                    setState(() {
                                      _selectedAyahNumber =
                                          _selectedAyahNumber == ayahNum
                                              ? null
                                              : ayahNum;
                                    });
                                    _persistCurrentReadingPosition();
                                  },
                                  onSelectAyah: (ayahNum) {
                                    setState(() {
                                      _selectedAyahNumber = ayahNum;
                                    });
                                    _persistCurrentReadingPosition();
                                  },
                                  onDismissAyahPanel: () {
                                    _ayahAudioService.stop();
                                    setState(() => _selectedAyahNumber = null);
                                  },
                                  onPlaySingleAyah: (ayahNum) =>
                                      _playIsolatedAyah(ayahNum, reciter),
                                  onSeekFullSurahToAyah: isExactSync
                                      ? (ayahNum) {
                                          final audio =
                                              context.read<AudioProvider>();
                                          final target = AyahSyncResolver
                                              .resolveExactSeekPositionForAyah(
                                            ayahNumber: ayahNum,
                                            duration: audio.duration,
                                            preciseTimings: _preciseTimings,
                                          );
                                          if (target != null) {
                                            _ayahAudioService.stop();
                                            audio.seek(target);
                                            if (!audio.isPlaying) {
                                              audio.togglePlayPause();
                                            }
                                            setState(() {
                                              _autoFollowEnabled = true;
                                              _selectedAyahNumber = null;
                                            });
                                          }
                                        }
                                      : null,
                                  onRetry: () => _loadSurahText(surah.number),
                                );
                              },
                            ),

                            // Tab 2: Bookmarks & Auto-Saved Reading Position
                            _BookmarksTab(
                              scrollController: sheetScrollController,
                              onOpenLocation: (surahNum, pageIdx, ayahNum) =>
                                  _navigateToBookmarkOrPosition(
                                surahNumber: surahNum,
                                pageIndex: pageIdx,
                                ayahNumber: ayahNum,
                              ),
                            ),

                            // Tab 3: Surah & Sync Info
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
            ),
          ),
        );
      },
    );
  }
}

class _ReaderLiveHeader extends StatelessWidget {
  final Surah surah;
  final Reciter reciter;
  final bool isViewingPlayingSurah;
  final Future<void> Function() onStopAyahPlayer;

  const _ReaderLiveHeader({
    required this.surah,
    required this.reciter,
    required this.isViewingPlayingSurah,
    required this.onStopAyahPlayer,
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

        final subtitle = (isViewingPlayingSurah && durSec > 0)
            ? '${reciter.shortName} • ${TimeFormatter.formatDuration(Duration(seconds: posSec))} / ${TimeFormatter.formatDuration(Duration(seconds: durSec))}'
            : '${surah.revelationType.arabicLabel} • ${surah.ayahCountLabel}';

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
                      subtitle,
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
                  onPressed: () async {
                    await onStopAyahPlayer();
                    if (!context.mounted) return;
                    final audio = context.read<AudioProvider>();
                    if (isViewingPlayingSurah) {
                      audio.togglePlayPause();
                    } else {
                      audio.playSurah(surah, reciter: reciter);
                    }
                  },
                  child: Icon(
                    (isViewingPlayingSurah && isPlaying)
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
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
  final Reciter reciter;
  final SurahText? surahText;
  final bool isLoading;
  final String? error;
  final PageController pageController;
  final int visiblePageIndex;
  final int? activeAyahNumber;
  final int? selectedAyahNumber;
  final int activePageIndex;
  final bool isViewingPlayingSurah;
  final bool isExactSync;
  final bool autoFollowEnabled;
  final bool isFullScreen;
  final bool showFullScreenHud;
  final bool recitationMode;
  final Set<int> revealedAyahs;
  final AyahAudioService ayahAudioService;
  final VoidCallback onToggleAutoFollow;
  final VoidCallback onToggleFullScreen;
  final VoidCallback onToggleFullScreenHud;
  final VoidCallback onOpenHifzRange;
  final VoidCallback onToggleRecitationMode;
  final VoidCallback onRevealAllAyahs;
  final VoidCallback onHideAllAyahs;
  final Future<void> Function() onStopAyahPlayer;
  final ValueChanged<int> onPageChanged;
  final void Function(int page, {bool animate}) onJumpToPage;
  final VoidCallback onReturnToActiveAyah;
  final ValueChanged<int> onAyahTapped;
  final ValueChanged<int> onSelectAyah;
  final VoidCallback onDismissAyahPanel;
  final ValueChanged<int> onPlaySingleAyah;
  final ValueChanged<int>? onSeekFullSurahToAyah;
  final VoidCallback onRetry;

  const _MushafPagesTab({
    required this.surah,
    required this.reciter,
    required this.surahText,
    required this.isLoading,
    required this.error,
    required this.pageController,
    required this.visiblePageIndex,
    required this.activeAyahNumber,
    required this.selectedAyahNumber,
    required this.activePageIndex,
    required this.isViewingPlayingSurah,
    required this.isExactSync,
    required this.autoFollowEnabled,
    required this.isFullScreen,
    required this.showFullScreenHud,
    required this.recitationMode,
    required this.revealedAyahs,
    required this.ayahAudioService,
    required this.onToggleAutoFollow,
    required this.onToggleFullScreen,
    required this.onToggleFullScreenHud,
    required this.onOpenHifzRange,
    required this.onToggleRecitationMode,
    required this.onRevealAllAyahs,
    required this.onHideAllAyahs,
    required this.onStopAyahPlayer,
    required this.onPageChanged,
    required this.onJumpToPage,
    required this.onReturnToActiveAyah,
    required this.onAyahTapped,
    required this.onSelectAyah,
    required this.onDismissAyahPanel,
    required this.onPlaySingleAyah,
    required this.onSeekFullSurahToAyah,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Selector<LibraryProvider, (double, bool, bool, Set<int>, bool)>(
      selector: (_, lib) => (
        lib.quranFontSize,
        lib.canDecreaseFontSize,
        lib.canIncreaseFontSize,
        lib.bookmarkedAyahsInSurah(surah.number),
        lib.useUthmanicFont,
      ),
      builder: (context, libState, _) {
        final fontSize = libState.$1;
        final canDec = libState.$2;
        final canInc = libState.$3;
        final bookmarkedAyahs = libState.$4;
        final useUthmanicFont = libState.$5;
        final library = context.read<LibraryProvider>();

        return Column(
          children: [
            // Compact Reading Toolbar: Sync toggle + LTR A- / A+ + Full-Screen toggle
            if (!isFullScreen)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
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
                              horizontal: 7,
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
                                      : 'قراءة حرة',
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
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          isExactSync ? 'توقيت دقيق' : 'سماع منفرد دقيق',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurface.withValues(alpha: 0.55),
                            fontSize: 11,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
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
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 6),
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
                      const SizedBox(width: 6),
                      Tooltip(
                        message: 'ملء الشاشة',
                        child: Material(
                          color: colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(9),
                          child: InkWell(
                            key: const Key('reader_fullscreen_toggle'),
                            borderRadius: BorderRadius.circular(9),
                            onTap: onToggleFullScreen,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 4,
                              ),
                              child: Icon(
                                Icons.fullscreen_rounded,
                                size: 18,
                                color: colorScheme.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Secondary compact toolbar: Uthmanic HAFS font toggle + Hifz Repeat + Recitation Masking
            if (!isFullScreen)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                child: ValueListenableBuilder<AyahPlaybackState>(
                  valueListenable: ayahAudioService.state,
                  builder: (context, ayahState, _) {
                    final rangeActive = ayahState.isRangeActive;
                    return Row(
                      children: [
                        Expanded(
                          child: _CompactModePill(
                            icon: Icons.font_download_outlined,
                            label:
                                useUthmanicFont ? 'حفص (عثماني)' : 'الخط العادي',
                            active: useUthmanicFont,
                            onTap: library.toggleUthmanicFont,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _CompactModePill(
                            icon: Icons.repeat_rounded,
                            label: rangeActive ? 'الحفظ يعمل' : 'تكرار للحفظ',
                            active: rangeActive,
                            onTap: onOpenHifzRange,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _CompactModePill(
                            icon: recitationMode
                                ? Icons.visibility_off_rounded
                                : Icons.visibility_outlined,
                            label: 'وضع التسميع',
                            active: recitationMode,
                            onTap: onToggleRecitationMode,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

            Expanded(
              key: const ValueKey('mushaf_pages_body_expanded'),
              child: _buildBody(
                context,
                theme,
                colorScheme,
                isDark,
                fontSize,
                canDec,
                canInc,
                bookmarkedAyahs,
                useUthmanicFont,
                library,
              ),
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
    bool canDec,
    bool canInc,
    Set<int> bookmarkedAyahs,
    bool useUthmanicFont,
    LibraryProvider library,
  ) {
    if (isLoading || (surahText == null && error == null)) {
      return Stack(
        children: [
          Center(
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
          ),
          if (isFullScreen)
            _FullScreenExitPill(onExit: onToggleFullScreen),
        ],
      );
    }

    if (error != null || surahText == null || surahText!.pages.isEmpty) {
      return Stack(
        children: [
          Center(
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
          ),
          if (isFullScreen)
            _FullScreenExitPill(onExit: onToggleFullScreen),
        ],
      );
    }

    final pages = surahText!.pages;
    final safeVisibleIdx = visiblePageIndex.clamp(0, pages.length - 1);
    final currentGroup = pages[safeVisibleIdx];

    AyahText? selectedAyahObj;
    if (selectedAyahNumber != null) {
      for (final a in surahText!.ayahs) {
        if (a.numberInSurah == selectedAyahNumber) {
          selectedAyahObj = a;
          break;
        }
      }
    }

    return Column(
      children: [
        if (!autoFollowEnabled &&
            isViewingPlayingSurah &&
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

        // Recitation Mode quick reveal/hide bar
        if (recitationMode && !isFullScreen)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: colorScheme.secondary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: colorScheme.secondary.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.visibility_off_outlined,
                    size: 15,
                    color: colorScheme.secondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'المس أي آية لكشفها ومراجعة حفظك',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurface.withValues(alpha: 0.8),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: onRevealAllAyahs,
                    child: const Text('كشف الكل'),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: onHideAllAyahs,
                    child: const Text('إخفاء الكل'),
                  ),
                ],
              ),
            ),
          ),

        // Active Hifz Range Repeat Status Bar + Swipeable Mushaf Pages
        Expanded(
          child: ValueListenableBuilder<AyahPlaybackState>(
            valueListenable: ayahAudioService.state,
            builder: (context, ayahState, _) {
              final rangeConfig = ayahState.rangeConfig;
              final rangeProgress = ayahState.rangeProgress;
              final isHifzPlayingThisSurah = ayahState.isRangeActive &&
                  ayahState.surahNumber == surah.number;
              final effectiveActiveAyah = isHifzPlayingThisSurah
                  ? rangeProgress!.currentAyah
                  : activeAyahNumber;

              if (isHifzPlayingThisSurah && rangeProgress != null) {
                final hifzPageIdx =
                    surahText!.pageIndexForAyah(rangeProgress.currentAyah);
                if (hifzPageIdx != safeVisibleIdx && pageController.hasClients) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    onJumpToPage(hifzPageIdx);
                  });
                }
              }

              return Column(
                children: [
                  if (isHifzPlayingThisSurah &&
                      rangeConfig != null &&
                      rangeProgress != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 5),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: colorScheme.primary.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.repeat_rounded,
                              size: 16,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'حفظ ${SurahText.toArabicDigits(rangeConfig.startAyah)}-${SurahText.toArabicDigits(rangeConfig.endAyah)} • آية ${SurahText.toArabicDigits(rangeProgress.currentAyah)} • دورة ${rangeProgress.currentRangePass}/${rangeConfig.repeatLabel}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                minimumSize: const Size(0, 28),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(9),
                                ),
                              ),
                              onPressed: onStopAyahPlayer,
                              child: const Text('إيقاف'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Expanded(
                    child: Stack(
                      children: [
                        PageView.builder(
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
                              useUthmanicFont: useUthmanicFont,
                              recitationMode: recitationMode,
                              revealedAyahs: revealedAyahs,
                              activeAyahNumber: effectiveActiveAyah,
                              selectedAyahNumber: selectedAyahNumber,
                              bookmarkedAyahs: bookmarkedAyahs,
                              autoFollowEnabled:
                                  autoFollowEnabled || isHifzPlayingThisSurah,
                              isFullScreen: isFullScreen,
                              onChromeAreaTapped: isFullScreen
                                  ? onToggleFullScreenHud
                                  : null,
                              onAyahTapped: onAyahTapped,
                            );
                          },
                        ),

                        if (isFullScreen && showFullScreenHud)
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: _FullScreenTopHud(
                              surah: surah,
                              reciter: reciter,
                              pageGroup: currentGroup,
                              pagePositionLabel:
                                  '${safeVisibleIdx + 1}/${pages.length}',
                              isViewingPlayingSurah: isViewingPlayingSurah,
                              autoFollowEnabled: autoFollowEnabled,
                              canDec: canDec,
                              canInc: canInc,
                              onToggleAutoFollow: onToggleAutoFollow,
                              onDecreaseFont: library.decreaseQuranFontSize,
                              onIncreaseFont: library.increaseQuranFontSize,
                              onStopAyahPlayer: onStopAyahPlayer,
                              onDismissHud: onToggleFullScreenHud,
                              onExitFullScreen: onToggleFullScreen,
                            ),
                          ),

                        if (isFullScreen && !showFullScreenHud)
                          _FullScreenExitPill(onExit: onToggleFullScreen),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),

        // Selected Ayah Pinpoint Action Panel (Listen single ayah 100% accurate + Tafsir + Share Card + Bookmark)
        if (selectedAyahObj != null)
          _AyahActionPanel(
            surah: surah,
            reciter: reciter,
            ayah: selectedAyahObj,
            isBookmarked: bookmarkedAyahs.contains(selectedAyahObj.numberInSurah),
            ayahAudioService: ayahAudioService,
            onPlaySingleAyah: () =>
                onPlaySingleAyah(selectedAyahObj!.numberInSurah),
            onOpenTafsir: () => AyahTafsirSheet.show(
              context,
              surah: surah,
              surahText: surahText!,
              initialAyahNumber: selectedAyahObj!.numberInSurah,
              onAyahChanged: (newAyahNum) {
                final targetPageIdx = surahText!.pageIndexForAyah(newAyahNum);
                if (targetPageIdx != safeVisibleIdx) {
                  onJumpToPage(targetPageIdx);
                }
                onSelectAyah(newAyahNum);
              },
            ),
            onShareAsImage: () => AyahCardShareSheet.show(
              context,
              surah: surah,
              ayah: selectedAyahObj!,
            ),
            onToggleBookmark: () async {
              final added = await library.toggleAyahBookmark(
                surahNumber: surah.number,
                pageNumber: selectedAyahObj!.page,
                ayahNumber: selectedAyahObj.numberInSurah,
                excerpt: selectedAyahObj.text,
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    duration: const Duration(seconds: 2),
                    content: Text(
                      added
                          ? 'تم حفظ علامة مرجعية عند ${surah.fullName} — آية ${selectedAyahObj.numberInSurah}'
                          : 'تمت إزالة العلامة المرجعية',
                    ),
                  ),
                );
              }
            },
            onSeekFullSurah: onSeekFullSurahToAyah != null
                ? () => onSeekFullSurahToAyah!(selectedAyahObj!.numberInSurah)
                : null,
            onDismiss: onDismissAyahPanel,
          ),

        // Compact bottom Mushaf page navigation footer (hidden in full-screen)
        if (!isFullScreen)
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
                              ? 'صفحة ${safeVisibleIdx + 1} من ${pages.length} • اضغط على آية لسماعها منفردة أو حفظ فاصل'
                              : 'اضغط على أي آية لسماعها منفردة بدقة أو لحفظ فاصل',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color:
                                colorScheme.onSurface.withValues(alpha: 0.52),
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

/// شريط تفاعلي للآية المختارة:
/// يتيح تشغيل الآية منفردة بدقة 100% عبر EveryAyah مع التكرار للتعلم والحفظ،
/// ووضع/إزالة علامة مرجعية (فاصل)، أو متابعة السورة الكاملة من الآية عند توفر توقيت دقيق.
class _AyahActionPanel extends StatelessWidget {
  final Surah surah;
  final Reciter reciter;
  final AyahText ayah;
  final bool isBookmarked;
  final AyahAudioService ayahAudioService;
  final VoidCallback onPlaySingleAyah;
  final VoidCallback onOpenTafsir;
  final VoidCallback onShareAsImage;
  final VoidCallback onToggleBookmark;
  final VoidCallback? onSeekFullSurah;
  final VoidCallback onDismiss;

  const _AyahActionPanel({
    required this.surah,
    required this.reciter,
    required this.ayah,
    required this.isBookmarked,
    required this.ayahAudioService,
    required this.onPlaySingleAyah,
    required this.onOpenTafsir,
    required this.onShareAsImage,
    required this.onToggleBookmark,
    required this.onSeekFullSurah,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return ValueListenableBuilder<AyahPlaybackState>(
      valueListenable: ayahAudioService.state,
      builder: (context, playState, _) {
        final isThisAyahActive = playState.surahNumber == surah.number &&
            playState.ayahNumber == ayah.numberInSurah;
        final isLoading = isThisAyahActive && playState.isLoading;
        final isPlaying = isThisAyahActive && playState.isPlaying;

        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              color: isDark
                  ? colorScheme.surfaceContainerHighest
                  : colorScheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: colorScheme.primary.withValues(alpha: 0.45),
              ),
              boxShadow: isDark
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 12,
                        offset: const Offset(0, 3),
                      ),
                    ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'آية ${SurahText.toArabicDigits(ayah.numberInSurah)}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'صوت منفرد دقيق • ${reciter.everyAyahVoiceLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.65),
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'إغلاق',
                      onPressed: onDismiss,
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                  ],
                ),
                if (isThisAyahActive && playState.errorMessage != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    playState.errorMessage!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: const Color(0xFFD9534F),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: isPlaying
                            ? ayahAudioService.stop
                            : onPlaySingleAyah,
                        icon: isLoading
                            ? SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colorScheme.onPrimary,
                                ),
                              )
                            : Icon(
                                isPlaying
                                    ? Icons.stop_rounded
                                    : Icons.volume_up_rounded,
                                size: 17,
                              ),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            isPlaying
                                ? 'إيقاف الآية'
                                : (isLoading ? 'جاري التحميل...' : 'سماع الآية'),
                            maxLines: 1,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton.outlined(
                      tooltip: playState.isLooping
                          ? 'إلغاء تكرار الآية'
                          : 'تكرار الآية للتعلم والحفظ',
                      style: IconButton.styleFrom(
                        minimumSize: const Size(38, 38),
                        foregroundColor: playState.isLooping
                            ? colorScheme.primary
                            : colorScheme.onSurface.withValues(alpha: 0.7),
                        side: BorderSide(
                          color: playState.isLooping
                              ? colorScheme.primary
                              : colorScheme.outlineVariant,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: ayahAudioService.toggleLoop,
                      icon: const Icon(Icons.repeat_one_rounded, size: 19),
                    ),
                    if (onSeekFullSurah != null) ...[
                      const SizedBox(width: 6),
                      IconButton.outlined(
                        tooltip: 'متابعة السورة الكاملة من هذه الآية',
                        style: IconButton.styleFrom(
                          minimumSize: const Size(38, 38),
                          foregroundColor: colorScheme.primary,
                          side: BorderSide(
                            color: colorScheme.primary.withValues(alpha: 0.5),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: onSeekFullSurah,
                        icon: const Icon(
                          Icons.play_circle_outline_rounded,
                          size: 19,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          foregroundColor: colorScheme.primary,
                          side: BorderSide(
                            color: colorScheme.primary.withValues(alpha: 0.45),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: onOpenTafsir,
                        icon: const Icon(Icons.menu_book_rounded, size: 16),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('التفسير', maxLines: 1),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          foregroundColor: colorScheme.secondary,
                          side: BorderSide(
                            color:
                                colorScheme.secondary.withValues(alpha: 0.48),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: onShareAsImage,
                        icon: const Icon(Icons.image_outlined, size: 16),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('كصورة', maxLines: 1),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          foregroundColor: isBookmarked
                              ? colorScheme.secondary
                              : colorScheme.onSurface,
                          side: BorderSide(
                            color: isBookmarked
                                ? colorScheme.secondary
                                : colorScheme.outlineVariant,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: onToggleBookmark,
                        icon: Icon(
                          isBookmarked
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_add_outlined,
                          size: 16,
                        ),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            isBookmarked ? 'محفوظة' : 'فاصل',
                            maxLines: 1,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FullScreenExitPill extends StatelessWidget {
  final VoidCallback onExit;

  const _FullScreenExitPill({required this.onExit});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Positioned(
      bottom: 12,
      left: 14,
      child: SafeArea(
        top: false,
        child: Tooltip(
          message: 'خروج من ملء الشاشة',
          child: Material(
            color: (isDark
                    ? colorScheme.surfaceContainerHighest
                    : colorScheme.surface)
                .withValues(alpha: 0.68),
            shape: const CircleBorder(),
            elevation: isDark ? 0 : 2,
            child: InkWell(
              key: const Key('reader_fullscreen_exit'),
              customBorder: const CircleBorder(),
              onTap: onExit,
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.7),
                  ),
                ),
                child: Icon(
                  Icons.fullscreen_exit_rounded,
                  size: 20,
                  color: colorScheme.primary.withValues(alpha: 0.88),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FullScreenTopHud extends StatelessWidget {
  final Surah surah;
  final Reciter reciter;
  final MushafPageGroup pageGroup;
  final String pagePositionLabel;
  final bool isViewingPlayingSurah;
  final bool autoFollowEnabled;
  final bool canDec;
  final bool canInc;
  final VoidCallback onToggleAutoFollow;
  final VoidCallback onDecreaseFont;
  final VoidCallback onIncreaseFont;
  final Future<void> Function() onStopAyahPlayer;
  final VoidCallback onDismissHud;
  final VoidCallback onExitFullScreen;

  const _FullScreenTopHud({
    required this.surah,
    required this.reciter,
    required this.pageGroup,
    required this.pagePositionLabel,
    required this.isViewingPlayingSurah,
    required this.autoFollowEnabled,
    required this.canDec,
    required this.canInc,
    required this.onToggleAutoFollow,
    required this.onDecreaseFont,
    required this.onIncreaseFont,
    required this.onStopAyahPlayer,
    required this.onDismissHud,
    required this.onExitFullScreen,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: (isDark
                    ? const Color(0xFF0E1612)
                    : colorScheme.surface)
                .withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: colorScheme.primary.withValues(alpha: 0.35),
            ),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
          ),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onDismissHud,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        surah.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'ص ${SurahText.toArabicDigits(pageGroup.pageNumber)} • ج ${SurahText.toArabicDigits(pageGroup.juzNumber)} ($pagePositionLabel)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.62),
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Selector<AudioProvider, bool>(
                selector: (_, a) => a.isPlaying,
                builder: (context, isPlaying, _) {
                  return Tooltip(
                    message: (isViewingPlayingSurah && isPlaying)
                        ? 'إيقاف مؤقت'
                        : 'تشغيل التلاوة',
                    child: Material(
                      color: colorScheme.primaryContainer,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () async {
                          await onStopAyahPlayer();
                          if (!context.mounted) return;
                          final audio = context.read<AudioProvider>();
                          if (isViewingPlayingSurah) {
                            audio.togglePlayPause();
                          } else {
                            audio.playSurah(surah, reciter: reciter);
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(
                            (isViewingPlayingSurah && isPlaying)
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 18,
                            color: colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(width: 5),
              Tooltip(
                message: autoFollowEnabled ? 'تتبع الصوت مفعل' : 'قراءة حرة',
                child: Material(
                  color: autoFollowEnabled
                      ? colorScheme.primaryContainer
                      : colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(9),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(9),
                    onTap: onToggleAutoFollow,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(
                        autoFollowEnabled
                            ? Icons.sync_rounded
                            : Icons.sync_disabled_rounded,
                        size: 16,
                        color: autoFollowEnabled
                            ? colorScheme.primary
                            : colorScheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _FontSizeButton(
                      label: 'A-',
                      enabled: canDec,
                      onTap: onDecreaseFont,
                    ),
                    const SizedBox(width: 4),
                    _FontSizeButton(
                      label: 'A+',
                      enabled: canInc,
                      onTap: onIncreaseFont,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              Tooltip(
                message: 'خروج من ملء الشاشة',
                child: Material(
                  color: colorScheme.primary,
                  borderRadius: BorderRadius.circular(9),
                  child: InkWell(
                    key: const Key('reader_fullscreen_hud_exit'),
                    borderRadius: BorderRadius.circular(9),
                    onTap: onExitFullScreen,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 5,
                      ),
                      child: Icon(
                        Icons.fullscreen_exit_rounded,
                        size: 18,
                        color: colorScheme.onPrimary,
                      ),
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

class _CompactModePill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _CompactModePill({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: active ? colorScheme.primaryContainer : colorScheme.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active
                  ? colorScheme.primary.withValues(alpha: 0.55)
                  : colorScheme.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: active
                    ? colorScheme.primary
                    : colorScheme.onSurface.withValues(alpha: 0.68),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                        color: active
                            ? colorScheme.primary
                            : colorScheme.onSurface.withValues(alpha: 0.78),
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

class _MushafPageCard extends StatefulWidget {
  final Surah surah;
  final SurahText surahText;
  final MushafPageGroup pageGroup;
  final double fontSize;
  final bool useUthmanicFont;
  final bool recitationMode;
  final Set<int> revealedAyahs;
  final int? activeAyahNumber;
  final int? selectedAyahNumber;
  final Set<int> bookmarkedAyahs;
  final bool autoFollowEnabled;
  final bool isFullScreen;
  final VoidCallback? onChromeAreaTapped;
  final ValueChanged<int> onAyahTapped;

  const _MushafPageCard({
    required this.surah,
    required this.surahText,
    required this.pageGroup,
    required this.fontSize,
    this.useUthmanicFont = false,
    this.recitationMode = false,
    this.revealedAyahs = const {},
    required this.activeAyahNumber,
    required this.selectedAyahNumber,
    required this.bookmarkedAyahs,
    required this.autoFollowEnabled,
    this.isFullScreen = false,
    this.onChromeAreaTapped,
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
      _scrollToTargetAyah(
        widget.selectedAyahNumber ?? widget.activeAyahNumber,
        animate: false,
      );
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
        _scrollToTargetAyah(widget.activeAyahNumber, animate: true);
      });
    } else if (widget.selectedAyahNumber != null &&
        widget.selectedAyahNumber != oldWidget.selectedAyahNumber) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToTargetAyah(widget.selectedAyahNumber, animate: true);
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

  void _scrollToTargetAyah(int? targetNum, {required bool animate}) {
    if (!mounted || !_verticalController.hasClients) return;
    if (targetNum == null || !widget.pageGroup.containsAyah(targetNum)) return;
    if (_lastContentWidth <= 0) return;

    final maxScroll = _verticalController.position.maxScrollExtent;
    if (maxScroll <= 0) return;

    var charOffset = 0;
    final buffer = StringBuffer();
    for (final ayah in widget.pageGroup.ayahs) {
      if (ayah.numberInSurah == targetNum) {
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
    final selectedHighlightBg = isDark
        ? colorScheme.secondary.withValues(alpha: 0.24)
        : colorScheme.secondary.withValues(alpha: 0.18);
    final bookmarkedTintBg = isDark
        ? colorScheme.secondary.withValues(alpha: 0.10)
        : colorScheme.secondary.withValues(alpha: 0.08);

    final baseStyle = widget.useUthmanicFont
        ? TextStyle(
            fontFamily: 'UthmanicHafs',
            fontSize: widget.fontSize,
            height: 2.15,
            color: textColor,
          )
        : GoogleFonts.amiri(
            fontSize: widget.fontSize,
            height: 2.1,
            color: textColor,
          );

    final markerStyle = GoogleFonts.amiri(
      fontSize: (widget.fontSize * 0.78).clamp(15.0, 28.0),
      color: colorScheme.secondary,
      fontWeight: FontWeight.w700,
    );

    final maskedBg = colorScheme.onSurface.withValues(
      alpha: isDark ? 0.14 : 0.10,
    );

    final spans = <InlineSpan>[];
    for (final ayah in widget.pageGroup.ayahs) {
      final num = ayah.numberInSurah;
      final isSelected = widget.selectedAyahNumber == num;
      final isActive = widget.activeAyahNumber == num;
      final isBookmarked = widget.bookmarkedAyahs.contains(num);
      final isMasked =
          widget.recitationMode && !widget.revealedAyahs.contains(num);
      final recognizer = _recognizers[num];

      Color? bgColor;
      Color fgColor = textColor;
      if (isMasked) {
        bgColor = maskedBg;
        fgColor = Colors.transparent;
      } else if (isSelected) {
        bgColor = selectedHighlightBg;
        fgColor = isDark ? Colors.white : colorScheme.primary;
      } else if (isActive) {
        bgColor = activeHighlightBg;
        fgColor = isDark ? Colors.white : colorScheme.primary;
      } else if (isBookmarked) {
        bgColor = bookmarkedTintBg;
      }

      spans.add(
        TextSpan(
          text: '${ayah.text} ',
          style: baseStyle.copyWith(backgroundColor: bgColor, color: fgColor),
          recognizer: recognizer,
        ),
      );
      spans.add(
        TextSpan(
          text: '﴿${SurahText.toArabicDigits(num)}﴾',
          style: markerStyle.copyWith(
            backgroundColor: isMasked ? null : bgColor,
          ),
          recognizer: recognizer,
        ),
      );
      if (isBookmarked) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.only(right: 2),
              child: Icon(
                Icons.bookmark_rounded,
                size: (widget.fontSize * 0.65).clamp(13.0, 22.0),
                color: colorScheme.secondary,
              ),
            ),
          ),
        );
      }
      spans.add(const TextSpan(text: '  '));
    }

    final cardContent = Container(
      decoration: BoxDecoration(
        color: paperColor,
        borderRadius: BorderRadius.circular(widget.isFullScreen ? 14 : 20),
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
      padding: EdgeInsets.all(widget.isFullScreen ? 4 : 5),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.isFullScreen ? 10 : 15),
          border: Border.all(color: innerBorderColor, width: 1),
        ),
        child: Column(
          children: [
            // Mushaf Page Header (tap in full-screen to toggle lightweight HUD)
            GestureDetector(
              key: const Key('mushaf_page_header'),
              behavior: HitTestBehavior.opaque,
              onTap: widget.onChromeAreaTapped,
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: widget.isFullScreen ? 5 : 6,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withValues(
                    alpha: isDark ? 0.3 : 0.4,
                  ),
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(widget.isFullScreen ? 9 : 14),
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
            ),

            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  _lastContentWidth =
                      (constraints.maxWidth - 32).clamp(100.0, 2000.0);
                  return SingleChildScrollView(
                    controller: _verticalController,
                    padding: EdgeInsets.fromLTRB(
                      16,
                      10,
                      16,
                      widget.isFullScreen ? 44 : 24,
                    ),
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
                              style: widget.useUthmanicFont
                                  ? TextStyle(
                                      fontFamily: 'UthmanicHafs',
                                      fontSize: (widget.fontSize + 1)
                                          .clamp(20.0, 34.0),
                                      color: colorScheme.primary,
                                    )
                                  : GoogleFonts.amiri(
                                      fontSize: (widget.fontSize + 1)
                                          .clamp(20.0, 34.0),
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

            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onChromeAreaTapped,
              child: Padding(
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
            ),
          ],
        ),
      ),
    );

    return SafeArea(
      top: widget.isFullScreen,
      bottom: widget.isFullScreen,
      left: widget.isFullScreen,
      right: widget.isFullScreen,
      minimum: widget.isFullScreen
          ? const EdgeInsets.symmetric(horizontal: 6, vertical: 4)
          : const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      child: cardContent,
    );
  }
}

/// تبويب الفواصل والعلامات المرجعية (Auto-Saved Position + Manual Bookmarks).
class _BookmarksTab extends StatelessWidget {
  final ScrollController scrollController;
  final void Function(int surahNumber, int? pageIndex, int? ayahNumber)
      onOpenLocation;

  const _BookmarksTab({
    required this.scrollController,
    required this.onOpenLocation,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Consumer<LibraryProvider>(
      builder: (context, library, _) {
        final lastPos = library.lastReadingPosition;
        final bookmarks = library.ayahBookmarks;

        return ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
          children: [
            // Auto-saved reading position card
            if (lastPos != null) ...[
              Text(
                'آخر موضع قراءة (حفظ تلقائي)',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface.withValues(alpha: 0.75),
                ),
              ),
              const SizedBox(height: 8),
              Material(
                color: colorScheme.primaryContainer.withValues(
                  alpha: isDark ? 0.45 : 0.65,
                ),
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => onOpenLocation(
                    lastPos.surahNumber,
                    lastPos.pageIndex,
                    lastPos.ayahNumber,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: colorScheme.primary.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: colorScheme.primary.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(
                            Icons.auto_stories_rounded,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                SurahsData.findByNumber(lastPos.surahNumber)
                                    .fullName,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: colorScheme.primary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'صفحة ${lastPos.pageNumber} • آية ${lastPos.ayahNumber} • ${TimeFormatter.formatRelativeTime(lastPos.updatedAt)}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurface
                                      .withValues(alpha: 0.72),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 16,
                          color: colorScheme.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
            ],

            // Manual Bookmarks Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'العلامات المرجعية (${bookmarks.length})',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            if (bookmarks.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.bookmark_border_rounded,
                      size: 36,
                      color: colorScheme.onSurface.withValues(alpha: 0.4),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'لا توجد علامات مرجعية بعد',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'اضغط على أي آية داخل صفحة المصحف ثم اختر "فاصل" لحفظها هنا والعودة إليها سريعاً.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurface.withValues(alpha: 0.62),
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...bookmarks.map((bm) {
                final s = SurahsData.findByNumber(bm.surahNumber);
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: colorScheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => onOpenLocation(
                        bm.surahNumber,
                        null,
                        bm.ayahNumber,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: colorScheme.secondary
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.bookmark_rounded,
                                color: colorScheme.secondary,
                                size: 21,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${s.fullName} • آية ${bm.ayahNumber}',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (bm.excerpt.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      bm.excerpt,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.amiri(
                                        fontSize: 15,
                                        color: colorScheme.onSurface
                                            .withValues(alpha: 0.78),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 2),
                                  Text(
                                    'صفحة ${bm.pageNumber} • ${TimeFormatter.formatRelativeTime(bm.createdAt)}',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colorScheme.onSurface
                                          .withValues(alpha: 0.55),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'إزالة العلامة',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => library.removeAyahBookmark(
                                bm.surahNumber,
                                bm.ayahNumber,
                              ),
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                                color: colorScheme.onSurface
                                    .withValues(alpha: 0.55),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
          ],
        );
      },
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
                label: 'تتبع السورة الكاملة',
                value: hasPreciseTimings
                    ? 'توقيت دقيق متطابق 100% مع الصوت'
                    : 'تتبع تقريبي (اضغط آية لسماعها منفردة بدقة)',
                highlight: hasPreciseTimings,
              ),
              _DetailRow(
                label: 'صوت الآية المنفردة',
                value: reciter.everyAyahVoiceLabel,
                highlight: true,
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
