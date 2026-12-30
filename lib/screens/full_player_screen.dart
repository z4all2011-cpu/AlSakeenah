import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/reciters_config.dart';
import '../providers/audio_provider.dart';
import '../providers/library_provider.dart';
import '../utils/time_formatter.dart';
import '../widgets/sleep_timer_sheet.dart';
import '../widgets/surah_reader_sheet.dart';

/// شاشة المشغل الكامل (Full Player) بتصميم متجاوب بالكامل لجميع أحجام الشاشات:
/// تعرض اسم السورة والقارئ، شريط التقدم مع الوقت المنقضي والمتبقي،
/// أزرار التحكم (تشغيل/إيقاف، السابق/التالي، تكرار السورة، المفضلة)،
/// ومؤقت النوم وزر قراءة المصحف بالتتبع الصوتي.
class FullPlayerScreen extends StatefulWidget {
  const FullPlayerScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => const FullPlayerScreen(),
        transitionsBuilder: (_, animation, _, child) {
          final curve = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(curve),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 320),
      ),
    );
  }

  @override
  State<FullPlayerScreen> createState() => _FullPlayerScreenState();
}

class _FullPlayerScreenState extends State<FullPlayerScreen> {
  double? _draggingValueMs;

  void _showReciterPicker(BuildContext context, AudioProvider audio) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(sheetCtx).size.height * 0.72,
        ),
        decoration: BoxDecoration(
          color: isDark
              ? colorScheme.surfaceContainerHighest
              : colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colorScheme.onSurface.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'تبديل القارئ لهذه السورة',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: RecitersConfig.reciters.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, index) {
                    final reciter = RecitersConfig.reciters[index];
                    final isSelected = audio.currentReciter?.id == reciter.id;
                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: isSelected
                              ? colorScheme.primary
                              : colorScheme.outlineVariant,
                        ),
                      ),
                      tileColor: isSelected
                          ? colorScheme.primaryContainer
                          : colorScheme.surface,
                      leading: CircleAvatar(
                        backgroundColor:
                            colorScheme.primary.withValues(alpha: 0.14),
                        child: Icon(
                          Icons.record_voice_over_rounded,
                          color: colorScheme.primary,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        reciter.name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: isSelected
                              ? colorScheme.primary
                              : colorScheme.onSurface,
                        ),
                      ),
                      subtitle: Text(
                        '${reciter.style} • ${reciter.riwayah} • ${reciter.country}',
                      ),
                      trailing: isSelected
                          ? Icon(
                              Icons.check_circle_rounded,
                              color: colorScheme.primary,
                            )
                          : null,
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        audio.switchReciterForCurrentSurah(reciter);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Consumer2<AudioProvider, LibraryProvider>(
      builder: (context, audio, library, _) {
        final surah = audio.currentSurah;
        final reciter = audio.currentReciter;

        if (surah == null || reciter == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('لم يتم اختيار سورة بعد')),
          );
        }

        final isFavorite = library.isFavorite(surah.number);
        final dlProgress = library.getDownloadProgress(
          surah.number,
          reciter: reciter,
        );
        final isOffline = library.isOfflineAvailable(surah.number) &&
            reciter.id == library.selectedReciter.id;

        final maxMs = math.max(audio.duration.inMilliseconds, 1).toDouble();
        final currentMs =
            (_draggingValueMs ?? audio.position.inMilliseconds.toDouble())
                .clamp(0.0, maxMs);
        final displayedPosition = Duration(milliseconds: currentMs.round());
        final displayedRemaining = audio.duration > displayedPosition
            ? audio.duration - displayedPosition
            : Duration.zero;

        final sleepLabel = audio.hasSleepTimer
            ? (audio.sleepTimeRemaining != null
                ? TimeFormatter.formatDuration(audio.sleepTimeRemaining!)
                : 'نهاية السورة')
            : 'مؤقت النوم';

        final statusLabel = audio.isLoading
            ? 'جاري التحميل...'
            : (audio.isPlaying ? 'يُتلى الآن' : 'متوقف مؤقتاً');

        return Scaffold(
          body: Container(
            width: double.infinity,
            height: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isDark
                    ? [
                        const Color(0xFF071A12),
                        const Color(0xFF020806),
                        const Color(0xFF000000),
                      ]
                    : [
                        colorScheme.primaryContainer.withValues(alpha: 0.55),
                        theme.scaffoldBackgroundColor,
                        theme.scaffoldBackgroundColor,
                      ],
              ),
            ),
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final availableHeight = constraints.maxHeight;
                  final isCompact = availableHeight < 680;
                  final medallionSize =
                      (availableHeight * 0.27).clamp(152.0, 212.0);
                  final playButtonSize = isCompact ? 64.0 : 72.0;

                  return SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: availableHeight),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // 1. Top Bar
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Row(
                              children: [
                                IconButton(
                                  tooltip: 'تصغير المشغل',
                                  onPressed: () => Navigator.pop(context),
                                  icon: const Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 30,
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    children: [
                                      Text(
                                        statusLabel,
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                          color: audio.isPlaying
                                              ? colorScheme.primary
                                              : colorScheme.onSurface
                                                  .withValues(alpha: 0.72),
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      if (audio.currentSourceOrigin != null)
                                        Text(
                                          audio.currentSourceOrigin!.arabicLabel,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: colorScheme.onSurface
                                                .withValues(alpha: 0.58),
                                            fontSize: 11.5,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: dlProgress != null
                                      ? 'إلغاء التحميل'
                                      : (isOffline
                                          ? 'متوفرة أوفلاين'
                                          : 'تحميل السورة أوفلاين'),
                                  onPressed: () async {
                                    if (dlProgress != null) {
                                      library.cancelDownload(
                                        surah,
                                        reciter: reciter,
                                      );
                                      return;
                                    }
                                    if (!isOffline) {
                                      final err = await library.downloadSurah(
                                        surah,
                                        reciter: reciter,
                                      );
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              err ??
                                                  'تم تحميل ${surah.fullName} بنجاح للاستماع بدون إنترنت',
                                            ),
                                          ),
                                        );
                                      }
                                    }
                                  },
                                  icon: dlProgress != null
                                      ? SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                            value: dlProgress > 0
                                                ? dlProgress
                                                : null,
                                            strokeWidth: 2.3,
                                            color: colorScheme.primary,
                                          ),
                                        )
                                      : Icon(
                                          isOffline
                                              ? Icons.download_done_rounded
                                              : Icons
                                                  .download_for_offline_outlined,
                                          color: isOffline
                                              ? colorScheme.primary
                                              : colorScheme.onSurface
                                                  .withValues(alpha: 0.7),
                                        ),
                                ),
                              ],
                            ),
                          ),

                          SizedBox(height: isCompact ? 8 : 14),

                          // 2. Center Medallion + Surah & Reciter Info + Reader Button
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _SurahMedallion(
                                size: medallionSize,
                                surahNumber: surah.number,
                                surahName: surah.fullName,
                                subtitle:
                                    '${surah.revelationType.arabicLabel} • ${surah.ayahCountLabel}',
                                isPlaying: audio.isPlaying,
                              ),
                              SizedBox(height: isCompact ? 14 : 20),
                              Text(
                                surah.fullName,
                                textAlign: TextAlign.center,
                                style: (isCompact
                                        ? theme.textTheme.titleLarge
                                        : theme.textTheme.headlineSmall)
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 6),
                              InkWell(
                                borderRadius: BorderRadius.circular(24),
                                onTap: () => _showReciterPicker(context, audio),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colorScheme.surface.withValues(
                                      alpha: isDark ? 0.7 : 0.9,
                                    ),
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                      color: colorScheme.outlineVariant,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.record_voice_over_rounded,
                                        size: 16,
                                        color: colorScheme.primary,
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          reciter.displayName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                            color: colorScheme.onSurface
                                                .withValues(alpha: 0.85),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.expand_more_rounded,
                                        size: 18,
                                        color: colorScheme.onSurface
                                            .withValues(alpha: 0.55),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              _UtilityPill(
                                icon: Icons.menu_book_rounded,
                                label: 'قراءة المصحف / معلومات السورة',
                                isHighlighted: true,
                                onTap: () => SurahReaderSheet.show(context),
                              ),
                            ],
                          ),

                          SizedBox(height: isCompact ? 12 : 18),

                          // 3. Progress Slider + Primary Controls + Utility Bar
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: Column(
                                  children: [
                                    Slider(
                                      value: currentMs,
                                      min: 0,
                                      max: maxMs,
                                      onChangeStart: (v) {
                                        setState(() => _draggingValueMs = v);
                                      },
                                      onChanged: (v) {
                                        setState(() => _draggingValueMs = v);
                                      },
                                      onChangeEnd: (v) {
                                        audio.seek(
                                          Duration(milliseconds: v.round()),
                                        );
                                        setState(() => _draggingValueMs = null);
                                      },
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            TimeFormatter.formatDuration(
                                              displayedPosition,
                                            ),
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: colorScheme.onSurface
                                                  .withValues(alpha: 0.72),
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                          Text(
                                            '-${TimeFormatter.formatDuration(displayedRemaining)}',
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: colorScheme.onSurface
                                                  .withValues(alpha: 0.62),
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              SizedBox(height: isCompact ? 10 : 14),

                              // Primary Playback Controls Row
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    IconButton(
                                      tooltip: 'تكرار السورة',
                                      onPressed: audio.toggleRepeatOne,
                                      icon: Icon(
                                        Icons.repeat_one_rounded,
                                        size: 25,
                                        color: audio.isRepeatOne
                                            ? colorScheme.primary
                                            : colorScheme.onSurface
                                                .withValues(alpha: 0.45),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'السورة السابقة',
                                      onPressed: audio.canPlayPrevious ||
                                              audio.position.inSeconds > 5
                                          ? audio.playPrevious
                                          : null,
                                      icon: const Icon(
                                        Icons.skip_previous_rounded,
                                        size: 34,
                                      ),
                                    ),
                                    Container(
                                      width: playButtonSize,
                                      height: playButtonSize,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: colorScheme.primary,
                                        boxShadow: [
                                          BoxShadow(
                                            color:
                                                colorScheme.primary.withValues(
                                              alpha: isDark ? 0.28 : 0.32,
                                            ),
                                            blurRadius: 20,
                                            offset: const Offset(0, 7),
                                          ),
                                        ],
                                      ),
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          customBorder: const CircleBorder(),
                                          onTap: audio.togglePlayPause,
                                          child: Center(
                                            child: audio.isLoading
                                                ? SizedBox(
                                                    width: 26,
                                                    height: 26,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 2.6,
                                                      color:
                                                          colorScheme.onPrimary,
                                                    ),
                                                  )
                                                : Icon(
                                                    audio.isPlaying
                                                        ? Icons.pause_rounded
                                                        : Icons
                                                            .play_arrow_rounded,
                                                    size: isCompact ? 34 : 38,
                                                    color:
                                                        colorScheme.onPrimary,
                                                  ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'السورة التالية',
                                      onPressed: audio.canPlayNext
                                          ? audio.playNext
                                          : null,
                                      icon: const Icon(
                                        Icons.skip_next_rounded,
                                        size: 34,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: isFavorite
                                          ? 'إزالة من المفضلة'
                                          : 'إضافة إلى المفضلة',
                                      onPressed: () =>
                                          library.toggleFavorite(surah.number),
                                      icon: Icon(
                                        isFavorite
                                            ? Icons.favorite_rounded
                                            : Icons.favorite_border_rounded,
                                        size: 25,
                                        color: isFavorite
                                            ? const Color(0xFFD9534F)
                                            : colorScheme.onSurface
                                                .withValues(alpha: 0.45),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              SizedBox(height: isCompact ? 12 : 18),

                              // Secondary Utility Bar in LTR to align -15s under Prev and +15s under Next
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: _UtilityPill(
                                        icon: Icons.fast_rewind_rounded,
                                        label: '-15 ث',
                                        expanded: true,
                                        onTap: audio.seekBackward15,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      flex: 5,
                                      child: Directionality(
                                        textDirection: TextDirection.rtl,
                                        child: _UtilityPill(
                                          icon: Icons.bedtime_rounded,
                                          label: sleepLabel,
                                          expanded: true,
                                          isHighlighted: audio.hasSleepTimer,
                                          onTap: () =>
                                              SleepTimerSheet.show(context),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      flex: 3,
                                      child: _UtilityPill(
                                        icon: Icons.fast_forward_rounded,
                                        label: '+15 ث',
                                        expanded: true,
                                        onTap: audio.seekForward15,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(height: isCompact ? 12 : 18),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SurahMedallion extends StatelessWidget {
  final double size;
  final int surahNumber;
  final String surahName;
  final String subtitle;
  final bool isPlaying;

  const _SurahMedallion({
    required this.size,
    required this.surahNumber,
    required this.surahName,
    required this.subtitle,
    required this.isPlaying,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final frameSize = size * 0.69;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 500),
            width: isPlaying ? size : size * 0.93,
            height: isPlaying ? size : size * 0.93,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colorScheme.primary.withValues(
                alpha: isDark ? 0.08 : 0.07,
              ),
            ),
          ),
          Transform.rotate(
            angle: math.pi / 4,
            child: Container(
              width: frameSize,
              height: frameSize,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(frameSize * 0.17),
                border: Border.all(
                  color: colorScheme.secondary.withValues(alpha: 0.35),
                  width: 1.4,
                ),
                color: colorScheme.surface.withValues(
                  alpha: isDark ? 0.65 : 0.85,
                ),
              ),
            ),
          ),
          Container(
            width: frameSize,
            height: frameSize,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(frameSize * 0.17),
              border: Border.all(
                color: colorScheme.primary.withValues(alpha: 0.5),
                width: 1.5,
              ),
              color: isDark
                  ? const Color(0xFF0A1410)
                  : colorScheme.surface.withValues(alpha: 0.96),
              boxShadow: isDark
                  ? null
                  : [
                      BoxShadow(
                        color: colorScheme.primary.withValues(alpha: 0.1),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
            ),
            padding: const EdgeInsets.all(12),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'رقم $surahNumber',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    surahName,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UtilityPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isHighlighted;
  final bool expanded;
  final VoidCallback onTap;

  const _UtilityPill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isHighlighted = false,
    this.expanded = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Material(
      color: isHighlighted ? colorScheme.primaryContainer : colorScheme.surface,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isHighlighted
                  ? colorScheme.primary
                  : colorScheme.outlineVariant,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 17,
                  color: isHighlighted
                      ? colorScheme.primary
                      : colorScheme.onSurface.withValues(alpha: 0.72),
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  maxLines: 1,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isHighlighted
                        ? colorScheme.primary
                        : colorScheme.onSurface.withValues(alpha: 0.8),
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
