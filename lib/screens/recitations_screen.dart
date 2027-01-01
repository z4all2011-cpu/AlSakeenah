import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/reciters_config.dart';
import '../data/surahs_data.dart';
import '../models/recent_play.dart';
import '../models/surah.dart';
import '../providers/audio_provider.dart';
import '../providers/download_provider.dart';
import '../providers/library_provider.dart';
import '../utils/time_formatter.dart';
import '../widgets/mini_player.dart';
import '../widgets/reciter_selector.dart';
import '../widgets/surah_card.dart';
import 'downloads_manager_screen.dart';
import 'full_player_screen.dart';

/// شاشة التلاوات والقراء (فهرس السور الـ 114، القراء الـ 10، البحث، المفضلة، وآخر ما استمعت إليه).
class RecitationsScreen extends StatelessWidget {
  final int initialTabIndex;
  final bool autoFocusSearch;

  const RecitationsScreen({
    super.key,
    this.initialTabIndex = 0,
    this.autoFocusSearch = false,
  });

  static Future<void> open(
    BuildContext context, {
    int initialTabIndex = 0,
    bool autoFocusSearch = false,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecitationsScreen(
          initialTabIndex: initialTabIndex,
          autoFocusSearch: autoFocusSearch,
        ),
      ),
    );
  }

  /// يفتح لوحة فهرس السور والقراء سريعاً من زر «قائمة السور» في شريط التشغيل السفلي.
  static Future<void> showQuickSheet(
    BuildContext context, {
    int initialTabIndex = 0,
    bool autoFocusSearch = false,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.88,
        minChildSize: 0.55,
        maxChildSize: 0.96,
        expand: false,
        builder: (ctx, _) {
          final theme = Theme.of(ctx);
          final cs = theme.colorScheme;
          return Container(
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(26)),
              border: Border(top: BorderSide(color: cs.outlineVariant)),
            ),
            child: Column(
              children: [
                const SizedBox(height: 8),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: cs.onSurface.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
                  child: Row(
                    children: [
                      Icon(Icons.queue_music_rounded,
                          color: cs.primary, size: 21),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'قائمة السور والقراء',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'إدارة التحميلات',
                        onPressed: () => DownloadsManagerScreen.open(ctx),
                        icon: const Icon(Icons.download_for_offline_outlined),
                      ),
                      IconButton(
                        tooltip: 'إغلاق',
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _RecitationsBrowserBody(
                    initialTabIndex: initialTabIndex,
                    autoFocusSearch: autoFocusSearch,
                    showMiniPlayer: false,
                    onAfterPlay: () => Navigator.pop(ctx),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('التلاوات والقراء'),
        actions: [
          IconButton(
            tooltip: 'إدارة التحميلات (أوفلاين)',
            onPressed: () => DownloadsManagerScreen.open(context),
            icon: const Icon(Icons.download_for_offline_outlined),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _RecitationsBrowserBody(
          initialTabIndex: initialTabIndex,
          autoFocusSearch: autoFocusSearch,
          showMiniPlayer: true,
        ),
      ),
    );
  }
}

class _RecitationsBrowserBody extends StatefulWidget {
  final int initialTabIndex;
  final bool autoFocusSearch;
  final bool showMiniPlayer;
  final VoidCallback? onAfterPlay;

  const _RecitationsBrowserBody({
    required this.initialTabIndex,
    required this.autoFocusSearch,
    required this.showMiniPlayer,
    this.onAfterPlay,
  });

  @override
  State<_RecitationsBrowserBody> createState() =>
      _RecitationsBrowserBodyState();
}

class _RecitationsBrowserBodyState extends State<_RecitationsBrowserBody>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );
    _searchController.text = context.read<LibraryProvider>().searchQuery;
  }

  @override
  void dispose() {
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
                    : 'لم تُحذف السورة',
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
    final isKeyboardVisible = MediaQuery.of(context).viewInsets.bottom > 0;

    return Consumer3<LibraryProvider, AudioProvider, DownloadProvider>(
      builder: (context, library, audio, downloads, _) {
        final showMini =
            widget.showMiniPlayer && audio.hasActiveSurah && !isKeyboardVisible;
        final bottomPadding = showMini ? 104.0 : 20.0;

        return Stack(
          children: [
            Column(
              children: [
                const SizedBox(height: 4),
                ReciterSelector(
                  selectedReciter: library.selectedReciter,
                  completedReciterIds: downloads.completedReciterIds,
                  onReciterSelected: library.selectReciter,
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: _searchController,
                    autofocus: widget.autoFocusSearch,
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
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    height: 42,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: colorScheme.outlineVariant),
                    ),
                    child: TabBar(
                      controller: _tabController,
                      dividerColor: Colors.transparent,
                      indicatorSize: TabBarIndicatorSize.tab,
                      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                      indicator: BoxDecoration(
                        color: colorScheme.primary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      labelColor: colorScheme.onPrimary,
                      unselectedLabelColor:
                          colorScheme.onSurface.withValues(alpha: 0.72),
                      labelStyle: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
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
                const SizedBox(height: 8),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _SurahListView(
                        surahs: library.filteredSurahs,
                        library: library,
                        audio: audio,
                        bottomPadding: bottomPadding,
                        emptyIcon: Icons.search_off_rounded,
                        emptyTitle: 'لا توجد سورة مطابقة للبحث',
                        emptySubtitle: 'جرّب البحث باسم السورة مثل "الكهف" أو رقمها مثل "18"',
                        onDownloadOrManage: (s) =>
                            _handleDownloadOrManage(context, library, s),
                        onAfterPlay: widget.onAfterPlay,
                      ),
                      _SurahListView(
                        surahs: library.favoriteSurahs,
                        library: library,
                        audio: audio,
                        bottomPadding: bottomPadding,
                        emptyIcon: Icons.favorite_border_rounded,
                        emptyTitle: 'قائمة المفضلة فارغة',
                        emptySubtitle: 'اضغط على أيقونة القلب بجانب أي سورة لإضافتها للمفضلة',
                        onDownloadOrManage: (s) =>
                            _handleDownloadOrManage(context, library, s),
                        onAfterPlay: widget.onAfterPlay,
                      ),
                      _RecentListView(
                        recents: library.filteredRecentPlays,
                        library: library,
                        audio: audio,
                        bottomPadding: bottomPadding,
                        onAfterPlay: widget.onAfterPlay,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (showMini)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: MiniPlayer(
                  onOpenFullPlayer: () => FullPlayerScreen.open(context),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _SurahListView extends StatelessWidget {
  final List<Surah> surahs;
  final LibraryProvider library;
  final AudioProvider audio;
  final double bottomPadding;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptySubtitle;
  final ValueChanged<Surah> onDownloadOrManage;
  final VoidCallback? onAfterPlay;

  const _SurahListView({
    required this.surahs,
    required this.library,
    required this.audio,
    required this.bottomPadding,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptySubtitle,
    required this.onDownloadOrManage,
    this.onAfterPlay,
  });

  @override
  Widget build(BuildContext context) {
    if (surahs.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                emptyIcon,
                size: 38,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 10),
              Text(
                emptyTitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                emptySubtitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPadding),
      itemCount: surahs.length,
      itemBuilder: (context, index) {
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
            onAfterPlay?.call();
          },
          onToggleFavorite: () => library.toggleFavorite(surah.number),
          onDownloadOrManage: () => onDownloadOrManage(surah),
        );
      },
    );
  }
}

class _RecentListView extends StatelessWidget {
  final List<RecentPlay> recents;
  final LibraryProvider library;
  final AudioProvider audio;
  final double bottomPadding;
  final VoidCallback? onAfterPlay;

  const _RecentListView({
    required this.recents,
    required this.library,
    required this.audio,
    required this.bottomPadding,
    this.onAfterPlay,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    if (recents.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Text(
            'لم تستمع إلى أي سورة بعد؛ ابدأ الاستماع لتظهر هنا تلقائياً.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: cs.onSurface.withValues(alpha: 0.65),
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPadding),
      itemCount: recents.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, idx) {
        final item = recents[idx];
        final surah = SurahsData.findByNumber(item.surahNumber);
        final reciter = RecitersConfig.findById(item.reciterId);

        return Material(
          color: cs.surface,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              library.selectReciter(reciter);
              audio.playSurah(
                surah,
                reciter: reciter,
                startPosition: Duration(milliseconds: item.positionMs),
              );
              onAfterPlay?.call();
            },
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cs.outlineVariant),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: cs.primaryContainer,
                    foregroundColor: cs.primary,
                    child: const Icon(Icons.play_arrow_rounded),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          surah.fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${reciter.displayName} • ${TimeFormatter.formatRelativeTime(item.playedAt)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurface.withValues(alpha: 0.65),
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
                      color: cs.primary,
                      fontWeight: FontWeight.w700,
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
