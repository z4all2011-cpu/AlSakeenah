import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../data/surahs_data.dart';
import '../models/reading_position.dart';
import '../models/reciter.dart';
import '../models/surah.dart';
import '../models/surah_text.dart';
import '../providers/audio_provider.dart';
import '../providers/download_provider.dart';
import '../providers/library_provider.dart';
import '../services/ayah_audio_service.dart';
import '../services/surah_text_service.dart';
import '../widgets/ayah_card_share_sheet.dart';
import '../widgets/ayah_tafsir_sheet.dart';
import '../widgets/hifz_range_sheet.dart';
import '../widgets/mini_player.dart';
import '../widgets/surah_reader_sheet.dart';
import 'full_player_screen.dart';
import 'recitations_screen.dart';

/// شاشة المصحف الشريف المستقلة (قراءة وحفظ وتلاوة):
/// - تعرض النص القرآني بالرسم العثماني (خط UthmanicHafs المدمج) وإطار سورة مزخرف والبسملة.
/// - شريط أدوات علوي خفيف: اسم السورة (مبدّل سريع للـ 114 سورة)، الجزء، الفاصل، وتكبير/تصغير الخط.
/// - تكامل كامل مع الصوت (سماع الآية، التفسير الميسّر والسعدي، مشاركة كصورة، الفاصل، تكرار الحفظ، ووضع التسميع).
/// - شريط التشغيل السفلي العائم مع زر «قائمة السور».
class MushafScreen extends StatefulWidget {
  final int? initialSurahNumber;
  final int? initialPageIndex;
  final int? initialSelectedAyah;

  const MushafScreen({
    super.key,
    this.initialSurahNumber,
    this.initialPageIndex,
    this.initialSelectedAyah,
  });

  static Future<void> open(
    BuildContext context, {
    int? initialSurahNumber,
    int? initialPageIndex,
    int? initialSelectedAyah,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MushafScreen(
          initialSurahNumber: initialSurahNumber,
          initialPageIndex: initialPageIndex,
          initialSelectedAyah: initialSelectedAyah,
        ),
      ),
    );
  }

  @override
  State<MushafScreen> createState() => _MushafScreenState();
}

class _MushafScreenState extends State<MushafScreen> {
  final SurahTextService _textService = SurahTextService();
  final AyahAudioService _ayahAudioService = AyahAudioService();
  final PageController _pageController = PageController();

  late int _surahNumber;
  SurahText? _surahText;
  bool _isLoading = true;
  String? _error;

  int _visiblePageIndex = 0;
  int? _selectedAyahNumber;
  int? _pendingInitialPageIndex;
  int? _pendingTargetAyah;

  bool _recitationMode = false;
  final Set<int> _revealedAyahs = {};
  bool _isFullScreen = false;
  bool _wakelockAcquired = false;

  late final LibraryProvider _libraryRef;
  DownloadProvider? _downloadRef;

  @override
  void initState() {
    super.initState();
    _libraryRef = context.read<LibraryProvider>();
    try {
      _downloadRef = context.read<DownloadProvider>();
    } catch (_) {}

    final lastPos = _libraryRef.lastReadingPosition;
    _surahNumber = widget.initialSurahNumber ??
        lastPos?.surahNumber ??
        context.read<AudioProvider>().currentSurah?.number ??
        1;
    _pendingInitialPageIndex = widget.initialPageIndex ??
        (widget.initialSurahNumber == null ? lastPos?.pageIndex : null);
    _pendingTargetAyah = widget.initialSelectedAyah;
    _selectedAyahNumber = widget.initialSelectedAyah;

    // Default MushafScreen to Uthmanic HAFS smoothly unless user explicitly changed it
    _loadSurah(_surahNumber);
  }

  @override
  void dispose() {
    _restoreFullScreen();
    _persistPosition();
    _ayahAudioService.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _restoreFullScreen() {
    if (_isFullScreen) {
      _isFullScreen = false;
      try {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      } catch (_) {}
    }
    if (_wakelockAcquired) {
      _wakelockAcquired = false;
      if (!(_downloadRef?.hasAnyActiveDownload ?? false)) {
        try {
          WakelockPlus.disable();
        } catch (_) {}
      }
    }
  }

  Future<void> _toggleFullScreen() async {
    if (_isFullScreen) {
      setState(() => _isFullScreen = false);
      try {
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      } catch (_) {}
      if (_wakelockAcquired) {
        _wakelockAcquired = false;
        if (!(_downloadRef?.hasAnyActiveDownload ?? false)) {
          try {
            await WakelockPlus.disable();
          } catch (_) {}
        }
      }
    } else {
      setState(() => _isFullScreen = true);
      try {
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      } catch (_) {}
      _wakelockAcquired = true;
      try {
        await WakelockPlus.enable();
      } catch (_) {}
    }
  }

  void _persistPosition() {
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

  Future<void> _loadSurah(int surahNum) async {
    _ayahAudioService.stop();
    setState(() {
      _surahNumber = surahNum;
      _isLoading = true;
      _error = null;
      _surahText = null;
      _revealedAyahs.clear();
    });

    try {
      final loaded = await _textService.getSurahText(surahNum);
      if (!mounted || _surahNumber != surahNum) return;

      var targetIdx = 0;
      if (_pendingTargetAyah != null) {
        targetIdx = loaded.pageIndexForAyah(_pendingTargetAyah!);
      } else if (_pendingInitialPageIndex != null) {
        targetIdx = _pendingInitialPageIndex!.clamp(0, loaded.pages.length - 1);
      } else {
        final saved = _libraryRef.getSavedPositionForSurah(surahNum);
        if (saved != null && loaded.pages.isNotEmpty) {
          targetIdx = saved.pageIndex.clamp(0, loaded.pages.length - 1);
        }
      }

      _pendingInitialPageIndex = null;
      _pendingTargetAyah = null;

      setState(() {
        _surahText = loaded;
        _visiblePageIndex = targetIdx;
        _isLoading = false;
      });

      if (targetIdx > 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _pageController.hasClients) {
            _pageController.jumpToPage(targetIdx);
          }
        });
      }
      _persistPosition();
    } catch (e) {
      if (!mounted || _surahNumber != surahNum) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _pickSurah() async {
    final picked = await showModalBottomSheet<Surah>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MushafSurahPickerSheet(currentSurahNumber: _surahNumber),
    );
    if (picked == null || picked.number == _surahNumber || !mounted) return;
    setState(() => _selectedAyahNumber = null);
    await _loadSurah(picked.number);
  }

  Future<void> _playSingleAyah(int ayahNumber, Reciter reciter) async {
    final audio = context.read<AudioProvider>();
    if (audio.isPlaying) await audio.togglePlayPause();
    await _ayahAudioService.playAyah(
      reciter: reciter,
      surahNumber: _surahNumber,
      ayahNumber: ayahNumber,
    );
  }

  Future<void> _openHifzRange(Surah surah, Reciter reciter) async {
    final st = _surahText;
    var start = _selectedAyahNumber ?? 1;
    if (_selectedAyahNumber == null && st != null && st.pages.isNotEmpty) {
      start = st
          .pages[_visiblePageIndex.clamp(0, st.pages.length - 1)]
          .ayahs
          .first
          .numberInSurah;
    }
    final end = (start + 4).clamp(start, surah.ayahCount);
    final config = await HifzRangeSheet.show(
      context,
      surah: surah,
      initialStartAyah: start,
      initialEndAyah: end,
      activeConfig: _ayahAudioService.state.value.rangeConfig,
    );
    if (config == null || !mounted) return;
    final audio = context.read<AudioProvider>();
    if (audio.isPlaying) await audio.togglePlayPause();
    setState(() => _selectedAyahNumber = null);
    if (st != null) {
      final idx = st.pageIndexForAyah(config.startAyah);
      if (idx != _visiblePageIndex && _pageController.hasClients) {
        _pageController.animateToPage(
          idx,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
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
    final library = context.watch<LibraryProvider>();
    final surah = SurahsData.findByNumber(_surahNumber);
    final reciter =
        context.select<AudioProvider, Reciter?>((a) => a.currentReciter) ??
            library.selectedReciter;

    final st = _surahText;
    final currentGroup = (st != null && st.pages.isNotEmpty)
        ? st.pages[_visiblePageIndex.clamp(0, st.pages.length - 1)]
        : null;
    final bookmarkedAyahs = library.bookmarkedAyahsInSurah(surah.number);

    AyahText? selectedAyahObj;
    if (_selectedAyahNumber != null && st != null) {
      for (final a in st.ayahs) {
        if (a.numberInSurah == _selectedAyahNumber) {
          selectedAyahObj = a;
          break;
        }
      }
    }

    return PopScope(
      canPop: !_isFullScreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isFullScreen) _toggleFullScreen();
      },
      child: Scaffold(
        appBar: _isFullScreen
            ? null
            : AppBar(
                titleSpacing: 0,
                title: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: _pickSurah,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                surah.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 19,
                            ),
                          ],
                        ),
                        if (currentGroup != null)
                          Text(
                            'الجزء ${SurahText.toArabicDigits(currentGroup.juzNumber)} • صفحة ${SurahText.toArabicDigits(currentGroup.pageNumber)}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  IconButton(
                    tooltip: 'الفواصل والعلامات المرجعية',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => SurahReaderSheet.show(
                      context,
                      initialTabIndex: 1,
                      initialSurahNumber: surah.number,
                    ),
                    icon: const Icon(Icons.bookmarks_outlined, size: 20),
                  ),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _MiniToolBtn(
                          label: 'A-',
                          enabled: library.canDecreaseFontSize,
                          onTap: library.decreaseQuranFontSize,
                        ),
                        const SizedBox(width: 4),
                        _MiniToolBtn(
                          label: 'A+',
                          enabled: library.canIncreaseFontSize,
                          onTap: library.increaseQuranFontSize,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'ملء الشاشة',
                    visualDensity: VisualDensity.compact,
                    onPressed: _toggleFullScreen,
                    icon: const Icon(Icons.fullscreen_rounded, size: 21),
                  ),
                ],
              ),
        body: SafeArea(
          top: _isFullScreen,
          bottom: false,
          child: Column(
            children: [
              // Compact Hifz + Font Toolbar
              if (!_isFullScreen)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
                  child: ValueListenableBuilder<AyahPlaybackState>(
                    valueListenable: _ayahAudioService.state,
                    builder: (context, ayahState, _) {
                      return Row(
                        children: [
                          Expanded(
                            child: _MushafChipBtn(
                              icon: Icons.font_download_outlined,
                              label: library.useUthmanicFont
                                  ? 'حفص (عثماني)'
                                  : 'الخط العادي',
                              active: library.useUthmanicFont,
                              onTap: library.toggleUthmanicFont,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _MushafChipBtn(
                              icon: Icons.repeat_rounded,
                              label: ayahState.isRangeActive
                                  ? 'الحفظ يعمل'
                                  : 'تكرار للحفظ',
                              active: ayahState.isRangeActive,
                              onTap: () => _openHifzRange(surah, reciter),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _MushafChipBtn(
                              icon: _recitationMode
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_outlined,
                              label: 'وضع التسميع',
                              active: _recitationMode,
                              onTap: () => setState(() {
                                _recitationMode = !_recitationMode;
                                _revealedAyahs.clear();
                              }),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),

              if (_recitationMode && !_isFullScreen)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'المس أي آية لكشفها ومراجعة حفظك',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.secondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          if (st == null) return;
                          setState(() {
                            _revealedAyahs.addAll(
                              st.ayahs.map((a) => a.numberInSurah),
                            );
                          });
                        },
                        child: const Text('كشف الكل'),
                      ),
                      TextButton(
                        onPressed: () => setState(() => _revealedAyahs.clear()),
                        child: const Text('إخفاء الكل'),
                      ),
                    ],
                  ),
                ),

              // Main Mushaf Pages Area
              Expanded(
                child: Stack(
                  children: [
                    if (_isLoading)
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(
                                color: colorScheme.primary),
                            const SizedBox(height: 12),
                            Text('جاري فتح ${surah.fullName}...'),
                          ],
                        ),
                      )
                    else if (_error != null || st == null || st.pages.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.cloud_off_rounded, size: 42),
                              const SizedBox(height: 10),
                              Text(
                                'تعذّر تحميل ${surah.fullName} لأول مرة.\nتأكد من الإنترنت وبعدها تُحفظ للعمل أوفلاين.',
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 14),
                              FilledButton.icon(
                                onPressed: () => _loadSurah(surah.number),
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('إعادة المحاولة'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      ValueListenableBuilder<AyahPlaybackState>(
                        valueListenable: _ayahAudioService.state,
                        builder: (context, ayahState, _) {
                          final hifzAyah = (ayahState.isRangeActive &&
                                  ayahState.surahNumber == surah.number)
                              ? ayahState.rangeProgress?.currentAyah
                              : null;
                          return PageView.builder(
                            controller: _pageController,
                            physics: const BouncingScrollPhysics(),
                            itemCount: st.pages.length,
                            onPageChanged: (idx) {
                              setState(() => _visiblePageIndex = idx);
                              _persistPosition();
                            },
                            itemBuilder: (context, pageIdx) {
                              return _MushafStandalonePage(
                                surah: surah,
                                surahText: st,
                                pageGroup: st.pages[pageIdx],
                                fontSize: library.quranFontSize,
                                useUthmanicFont: library.useUthmanicFont,
                                recitationMode: _recitationMode,
                                revealedAyahs: _revealedAyahs,
                                activeAyahNumber: hifzAyah,
                                selectedAyahNumber: _selectedAyahNumber,
                                bookmarkedAyahs: bookmarkedAyahs,
                                onAyahTapped: (ayahNum) {
                                  if (_recitationMode &&
                                      !_revealedAyahs.contains(ayahNum)) {
                                    setState(() => _revealedAyahs.add(ayahNum));
                                    return;
                                  }
                                  setState(() {
                                    _selectedAyahNumber =
                                        _selectedAyahNumber == ayahNum
                                            ? null
                                            : ayahNum;
                                  });
                                  _persistPosition();
                                },
                              );
                            },
                          );
                        },
                      ),

                    if (_isFullScreen)
                      Positioned(
                        bottom: 14,
                        left: 14,
                        child: Material(
                          color: (isDark
                                  ? colorScheme.surfaceContainerHighest
                                  : colorScheme.surface)
                              .withValues(alpha: 0.72),
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: _toggleFullScreen,
                            child: SizedBox(
                              width: 40,
                              height: 40,
                              child: Icon(
                                Icons.fullscreen_exit_rounded,
                                color: colorScheme.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Pinpoint Selected Ayah Bar
              if (selectedAyahObj != null && st != null)
                _StandaloneAyahBar(
                  surah: surah,
                  ayah: selectedAyahObj,
                  isBookmarked:
                      bookmarkedAyahs.contains(selectedAyahObj.numberInSurah),
                  ayahAudioService: _ayahAudioService,
                  onPlay: () =>
                      _playSingleAyah(selectedAyahObj!.numberInSurah, reciter),
                  onTafsir: () => AyahTafsirSheet.show(
                    context,
                    surah: surah,
                    surahText: st,
                    initialAyahNumber: selectedAyahObj!.numberInSurah,
                    onAyahChanged: (newNum) {
                      setState(() => _selectedAyahNumber = newNum);
                      final idx = st.pageIndexForAyah(newNum);
                      if (idx != _visiblePageIndex &&
                          _pageController.hasClients) {
                        _pageController.animateToPage(
                          idx,
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                        );
                      }
                    },
                  ),
                  onShareImage: () => AyahCardShareSheet.show(
                    context,
                    surah: surah,
                    ayah: selectedAyahObj!,
                  ),
                  onBookmark: () => library.toggleAyahBookmark(
                    surahNumber: surah.number,
                    pageNumber: selectedAyahObj!.page,
                    ayahNumber: selectedAyahObj.numberInSurah,
                    excerpt: selectedAyahObj.text,
                  ),
                  onClose: () {
                    _ayahAudioService.stop();
                    setState(() => _selectedAyahNumber = null);
                  },
                ),

              // Floating Mini Audio Player with "قائمة السور" pill
              if (!_isFullScreen)
                MiniPlayer(
                  showWhenIdle: true,
                  onOpenFullPlayer: () => FullPlayerScreen.open(context),
                  onOpenSurahsList: () =>
                      RecitationsScreen.showQuickSheet(context),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MushafStandalonePage extends StatefulWidget {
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
  final ValueChanged<int> onAyahTapped;

  const _MushafStandalonePage({
    required this.surah,
    required this.surahText,
    required this.pageGroup,
    required this.fontSize,
    required this.useUthmanicFont,
    required this.recitationMode,
    required this.revealedAyahs,
    required this.activeAyahNumber,
    required this.selectedAyahNumber,
    required this.bookmarkedAyahs,
    required this.onAyahTapped,
  });

  @override
  State<_MushafStandalonePage> createState() => _MushafStandalonePageState();
}

class _MushafStandalonePageState extends State<_MushafStandalonePage> {
  final Map<int, TapGestureRecognizer> _recognizers = {};

  @override
  void initState() {
    super.initState();
    _rebuildRecognizers();
  }

  @override
  void didUpdateWidget(covariant _MushafStandalonePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageGroup.pageNumber != widget.pageGroup.pageNumber ||
        oldWidget.pageGroup.ayahs.length != widget.pageGroup.ayahs.length) {
      _rebuildRecognizers();
    }
  }

  void _rebuildRecognizers() {
    for (final r in _recognizers.values) {
      r.dispose();
    }
    _recognizers.clear();
    for (final a in widget.pageGroup.ayahs) {
      final n = a.numberInSurah;
      _recognizers[n] = TapGestureRecognizer()
        ..onTap = () => widget.onAyahTapped(n);
    }
  }

  @override
  void dispose() {
    for (final r in _recognizers.values) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final paperColor =
        isDark ? const Color(0xFF0A100D) : const Color(0xFFFCF9F2);
    final textColor =
        isDark ? const Color(0xFFF3F7F4) : const Color(0xFF15211B);
    final maskedBg = colorScheme.onSurface.withValues(alpha: isDark ? 0.14 : 0.1);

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

    final spans = <InlineSpan>[];
    for (final ayah in widget.pageGroup.ayahs) {
      final n = ayah.numberInSurah;
      final isSelected = widget.selectedAyahNumber == n;
      final isActive = widget.activeAyahNumber == n;
      final isBookmarked = widget.bookmarkedAyahs.contains(n);
      final isMasked =
          widget.recitationMode && !widget.revealedAyahs.contains(n);
      final recognizer = _recognizers[n];

      Color? bg;
      Color fg = textColor;
      if (isMasked) {
        bg = maskedBg;
        fg = Colors.transparent;
      } else if (isSelected) {
        bg = colorScheme.secondary.withValues(alpha: isDark ? 0.25 : 0.18);
        fg = isDark ? Colors.white : colorScheme.primary;
      } else if (isActive) {
        bg = colorScheme.primary.withValues(alpha: isDark ? 0.25 : 0.14);
        fg = isDark ? Colors.white : colorScheme.primary;
      } else if (isBookmarked) {
        bg = colorScheme.secondary.withValues(alpha: 0.1);
      }

      spans.add(
        TextSpan(
          text: '${ayah.text} ',
          style: baseStyle.copyWith(backgroundColor: bg, color: fg),
          recognizer: recognizer,
        ),
      );
      spans.add(
        TextSpan(
          text: '﴿${SurahText.toArabicDigits(n)}﴾',
          style: markerStyle.copyWith(backgroundColor: isMasked ? null : bg),
          recognizer: recognizer,
        ),
      );
      if (isBookmarked) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Icon(
              Icons.bookmark_rounded,
              size: (widget.fontSize * 0.65).clamp(13.0, 22.0),
              color: colorScheme.secondary,
            ),
          ),
        );
      }
      spans.add(const TextSpan(text: '  '));
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
      child: Container(
        decoration: BoxDecoration(
          color: paperColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: colorScheme.secondary.withValues(alpha: 0.45),
            width: 1.4,
          ),
        ),
        padding: const EdgeInsets.all(5),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: colorScheme.primary.withValues(alpha: 0.22),
            ),
          ),
          child: Column(
            children: [
              // Ornate Surah Header Frame
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withValues(
                    alpha: isDark ? 0.35 : 0.5,
                  ),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(14)),
                ),
                child: Text(
                  '${widget.surah.fullName} • ${widget.surah.revelationType.arabicLabel} • ${SurahText.toArabicDigits(widget.surah.ayahCount)} آية',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.amiri(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.primary,
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  child: Column(
                    children: [
                      if (widget.pageGroup.isFirstPageOfSurah &&
                          widget.surahText.showBismillahHeader)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            vertical: 8,
                            horizontal: 12,
                          ),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer.withValues(
                              alpha: isDark ? 0.24 : 0.35,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color:
                                  colorScheme.secondary.withValues(alpha: 0.35),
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
                      Text.rich(
                        TextSpan(children: spans),
                        textAlign: TextAlign.justify,
                        textDirection: TextDirection.rtl,
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  decoration: BoxDecoration(
                    color: colorScheme.secondary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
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

class _StandaloneAyahBar extends StatelessWidget {
  final Surah surah;
  final AyahText ayah;
  final bool isBookmarked;
  final AyahAudioService ayahAudioService;
  final VoidCallback onPlay;
  final VoidCallback onTafsir;
  final VoidCallback onShareImage;
  final VoidCallback onBookmark;
  final VoidCallback onClose;

  const _StandaloneAyahBar({
    required this.surah,
    required this.ayah,
    required this.isBookmarked,
    required this.ayahAudioService,
    required this.onPlay,
    required this.onTafsir,
    required this.onShareImage,
    required this.onBookmark,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ValueListenableBuilder<AyahPlaybackState>(
      valueListenable: ayahAudioService.state,
      builder: (context, st, _) {
        final active =
            st.surahNumber == surah.number && st.ayahNumber == ayah.numberInSurah;
        final playing = active && st.isPlaying;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 2),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cs.primary.withValues(alpha: 0.45)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      'آية ${SurahText.toArabicDigits(ayah.numberInSurah)}',
                      style: TextStyle(
                        color: cs.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: ayahAudioService.toggleLoop,
                      icon: Icon(
                        Icons.repeat_one_rounded,
                        size: 19,
                        color: st.isLooping ? cs.primary : null,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: onClose,
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          minimumSize: const Size(0, 36),
                        ),
                        onPressed: playing ? ayahAudioService.stop : onPlay,
                        icon: Icon(
                          playing ? Icons.stop_rounded : Icons.volume_up_rounded,
                          size: 16,
                        ),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(playing ? 'إيقاف' : 'سماع'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          minimumSize: const Size(0, 36),
                        ),
                        onPressed: onTafsir,
                        icon: const Icon(Icons.menu_book_rounded, size: 15),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('التفسير'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          minimumSize: const Size(0, 36),
                        ),
                        onPressed: onShareImage,
                        icon: const Icon(Icons.image_outlined, size: 15),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('كصورة'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton.outlined(
                      tooltip: 'حفظ فاصل',
                      visualDensity: VisualDensity.compact,
                      onPressed: onBookmark,
                      icon: Icon(
                        isBookmarked
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_add_outlined,
                        size: 18,
                        color: isBookmarked ? cs.secondary : null,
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

class _MushafSurahPickerSheet extends StatefulWidget {
  final int currentSurahNumber;
  const _MushafSurahPickerSheet({required this.currentSurahNumber});

  @override
  State<_MushafSurahPickerSheet> createState() =>
      _MushafSurahPickerSheetState();
}

class _MushafSurahPickerSheetState extends State<_MushafSurahPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final list = SurahsData.search(_query);
    return DraggableScrollableSheet(
      initialChildSize: 0.8,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, controller) {
        return Container(
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: const InputDecoration(
                      hintText: 'اختر السورة (اسم أو رقم)...',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.builder(
                    controller: controller,
                    itemCount: list.length,
                    itemBuilder: (context, idx) {
                      final s = list[idx];
                      final selected = s.number == widget.currentSurahNumber;
                      return ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          radius: 16,
                          backgroundColor: selected
                              ? cs.primary
                              : cs.primaryContainer,
                          foregroundColor:
                              selected ? cs.onPrimary : cs.primary,
                          child: Text(
                            '${s.number}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        title: Text(
                          s.fullName,
                          style: TextStyle(
                            fontWeight:
                                selected ? FontWeight.w800 : FontWeight.w600,
                            color: selected ? cs.primary : null,
                          ),
                        ),
                        subtitle: Text(
                          '${s.revelationType.arabicLabel} • ${s.ayahCountLabel}',
                        ),
                        onTap: () => Navigator.pop(context, s),
                      );
                    },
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

class _MiniToolBtn extends StatelessWidget {
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  const _MiniToolBtn({
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: enabled ? cs.primaryContainer : cs.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: enabled
                  ? cs.primary
                  : cs.onSurface.withValues(alpha: 0.35),
            ),
          ),
        ),
      ),
    );
  }
}

class _MushafChipBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _MushafChipBtn({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: active ? cs.primaryContainer : cs.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active ? cs.primary : cs.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: active ? cs.primary : null),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: active ? cs.primary : null,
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
