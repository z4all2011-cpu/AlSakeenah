import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/audio_provider.dart';
import '../utils/time_formatter.dart';

/// شريط تشغيل مصغّر عائم أسفل الشاشة عند اختيار أو تشغيل أي سورة.
/// متّسق في اتجاه أزرار التحكم مع المشغل الكامل، مع تدرج سفلي يمنع تداخل البطاقات تحته.
class MiniPlayer extends StatelessWidget {
  final VoidCallback onOpenFullPlayer;

  const MiniPlayer({
    super.key,
    required this.onOpenFullPlayer,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<AudioProvider>(
      builder: (context, audio, _) {
        if (!audio.hasActiveSurah) {
          return const SizedBox.shrink();
        }

        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        final isDark = theme.brightness == Brightness.dark;
        final surah = audio.currentSurah!;
        final reciter = audio.currentReciter!;

        final progress = audio.duration.inMilliseconds > 0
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
                theme.scaffoldBackgroundColor.withValues(alpha: 0.92),
                theme.scaffoldBackgroundColor,
              ],
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Material(
                color: isDark
                    ? colorScheme.surfaceContainerHighest
                    : colorScheme.surface,
                elevation: isDark ? 0 : 8,
                shadowColor: Colors.black.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onOpenFullPlayer,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isDark
                            ? colorScheme.primary.withValues(alpha: 0.35)
                            : colorScheme.outlineVariant,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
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
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Icon(
                                  audio.isPlaying
                                      ? Icons.graphic_eq_rounded
                                      : Icons.menu_book_rounded,
                                  color: colorScheme.primary,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            surah.fullName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        if (audio.hasSleepTimer) ...[
                                          const SizedBox(width: 6),
                                          Icon(
                                            Icons.bedtime_rounded,
                                            size: 14,
                                            color: colorScheme.secondary,
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      audio.duration > Duration.zero
                                          ? '${reciter.shortName} • ${TimeFormatter.formatDuration(audio.position)}'
                                          : reciter.shortName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: colorScheme.onSurface
                                            .withValues(alpha: 0.65),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              // Consistent LTR media controls matching FullPlayerScreen
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: 42,
                                      height: 42,
                                      child: FilledButton(
                                        style: FilledButton.styleFrom(
                                          padding: EdgeInsets.zero,
                                          shape: const CircleBorder(),
                                          backgroundColor: colorScheme.primary,
                                          foregroundColor:
                                              colorScheme.onPrimary,
                                        ),
                                        onPressed: audio.togglePlayPause,
                                        child: audio.isLoading
                                            ? SizedBox(
                                                width: 19,
                                                height: 19,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2.2,
                                                  color: colorScheme.onPrimary,
                                                ),
                                              )
                                            : Icon(
                                                audio.isPlaying
                                                    ? Icons.pause_rounded
                                                    : Icons.play_arrow_rounded,
                                                size: 25,
                                              ),
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    IconButton(
                                      tooltip: 'السورة التالية',
                                      onPressed: audio.canPlayNext
                                          ? audio.playNext
                                          : null,
                                      icon: const Icon(Icons.skip_next_rounded),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ],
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
          ),
        );
      },
    );
  }
}
