import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/audio_provider.dart';
import '../utils/time_formatter.dart';

/// شريط التشغيل السفلي العائم (Mini Audio Player):
/// يرافق المستخدم في الشاشة الرئيسية والمصحف، يعرض السورة والقارئ،
/// أزرار تشغيل/إيقاف والتخطي، وزر كبسولة واضح «قائمة السور» لفتح فهرس السور والقراء سريعاً.
class MiniPlayer extends StatelessWidget {
  final VoidCallback onOpenFullPlayer;
  final VoidCallback? onOpenSurahsList;
  final bool showWhenIdle;

  const MiniPlayer({
    super.key,
    required this.onOpenFullPlayer,
    this.onOpenSurahsList,
    this.showWhenIdle = false,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<AudioProvider>(
      builder: (context, audio, _) {
        if (!audio.hasActiveSurah && !showWhenIdle) {
          return const SizedBox.shrink();
        }

        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        final isDark = theme.brightness == Brightness.dark;
        final hasActive = audio.hasActiveSurah;
        final surah = audio.currentSurah;
        final reciter = audio.currentReciter;

        final progress = (hasActive && audio.duration.inMilliseconds > 0)
            ? (audio.position.inMilliseconds / audio.duration.inMilliseconds)
                .clamp(0.0, 1.0)
            : 0.0;

        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0.0, 0.25, 1.0],
              colors: [
                theme.scaffoldBackgroundColor.withValues(alpha: 0.0),
                theme.scaffoldBackgroundColor.withValues(alpha: 0.94),
                theme.scaffoldBackgroundColor,
              ],
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
              child: Material(
                color: isDark
                    ? const Color(0xFF101916)
                    : colorScheme.surface,
                elevation: isDark ? 0 : 8,
                shadowColor: Colors.black.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: hasActive ? onOpenFullPlayer : onOpenSurahsList,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isDark
                            ? colorScheme.primary.withValues(alpha: 0.4)
                            : colorScheme.outlineVariant,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (hasActive)
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: LinearProgressIndicator(
                              value: audio.isLoading ? null : progress,
                              minHeight: 3,
                              backgroundColor: colorScheme.primaryContainer
                                  .withValues(alpha: 0.45),
                              valueColor:
                                  AlwaysStoppedAnimation(colorScheme.primary),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 7,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  hasActive && audio.isPlaying
                                      ? Icons.graphic_eq_rounded
                                      : Icons.headphones_rounded,
                                  color: colorScheme.primary,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            hasActive
                                                ? surah!.fullName
                                                : 'تلاوات قرآنية هادئة',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 12.8,
                                              height: 1.2,
                                            ),
                                          ),
                                        ),
                                        if (hasActive &&
                                            audio.hasSleepTimer) ...[
                                          const SizedBox(width: 4),
                                          Icon(
                                            Icons.bedtime_rounded,
                                            size: 12.5,
                                            color: colorScheme.secondary,
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      hasActive
                                          ? (audio.duration > Duration.zero
                                              ? '${reciter!.shortName} • ${TimeFormatter.formatDuration(audio.position)}'
                                              : reciter!.shortName)
                                          : 'اختر سورة للاستماع الآن',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        fontSize: 10.6,
                                        height: 1.2,
                                        color: colorScheme.onSurface
                                            .withValues(alpha: 0.72),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (hasActive) ...[
                                const SizedBox(width: 3),
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                        width: 33,
                                        height: 33,
                                        child: FilledButton(
                                          style: FilledButton.styleFrom(
                                            padding: EdgeInsets.zero,
                                            shape: const CircleBorder(),
                                          ),
                                          onPressed: audio.togglePlayPause,
                                          child: audio.isLoading
                                              ? SizedBox(
                                                  width: 15,
                                                  height: 15,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color:
                                                        colorScheme.onPrimary,
                                                  ),
                                                )
                                              : Icon(
                                                  audio.isPlaying
                                                      ? Icons.pause_rounded
                                                      : Icons
                                                          .play_arrow_rounded,
                                                  size: 20,
                                                ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'السورة التالية',
                                        visualDensity: VisualDensity.compact,
                                        constraints: const BoxConstraints(
                                          minWidth: 28,
                                          minHeight: 28,
                                        ),
                                        padding: EdgeInsets.zero,
                                        onPressed: audio.canPlayNext
                                            ? audio.playNext
                                            : null,
                                        icon: const Icon(
                                          Icons.skip_next_rounded,
                                          size: 20,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              if (onOpenSurahsList != null) ...[
                                const SizedBox(width: 3),
                                Material(
                                  color: colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(16),
                                  child: InkWell(
                                    key: const Key('mini_player_surahs_btn'),
                                    borderRadius: BorderRadius.circular(16),
                                    onTap: onOpenSurahsList,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: colorScheme.primary
                                              .withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.queue_music_rounded,
                                            size: 13,
                                            color: colorScheme.primary,
                                          ),
                                          const SizedBox(width: 3),
                                          Text(
                                            'قائمة السور',
                                            style: theme.textTheme.labelSmall
                                                ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 10.5,
                                              color: colorScheme.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
