import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/sleep_timer_mode.dart';
import '../providers/audio_provider.dart';
import '../utils/time_formatter.dart';

/// نافذة اختيار مؤقت النوم لإيقاف التلاوة تلقائياً (15، 30، 60 دقيقة، أو نهاية السورة).
class SleepTimerSheet extends StatelessWidget {
  const SleepTimerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const SleepTimerSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Consumer<AudioProvider>(
      builder: (context, audio, _) {
        const options = [
          SleepTimerMode.minutes15,
          SleepTimerMode.minutes30,
          SleepTimerMode.minutes60,
          SleepTimerMode.endOfSurah,
        ];

        return Container(
          decoration: BoxDecoration(
            color: isDark
                ? colorScheme.surfaceContainerHighest
                : colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(
              top: BorderSide(color: colorScheme.outlineVariant),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colorScheme.onSurface.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.bedtime_rounded,
                        color: colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'مؤقت النوم',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            audio.hasSleepTimer
                                ? (audio.sleepTimeRemaining != null
                                    ? 'سيتوقف التشغيل بعد ${TimeFormatter.formatDuration(audio.sleepTimeRemaining!)}'
                                    : 'سيتوقف التشغيل عند نهاية السورة الحالية')
                                : 'إيقاف التلاوة تلقائياً لراحة نومك',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color:
                                  colorScheme.onSurface.withValues(alpha: 0.65),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                ...options.map((mode) {
                  final selected = audio.sleepTimerMode == mode;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: selected
                          ? colorScheme.primaryContainer
                          : colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          audio.setSleepTimer(mode);
                          Navigator.pop(context);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: selected
                                  ? colorScheme.primary
                                  : colorScheme.outlineVariant,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                mode == SleepTimerMode.endOfSurah
                                    ? Icons.auto_stories_rounded
                                    : Icons.timer_outlined,
                                color: selected
                                    ? colorScheme.primary
                                    : colorScheme.onSurface
                                        .withValues(alpha: 0.65),
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  mode.arabicLabel,
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: selected
                                        ? colorScheme.primary
                                        : colorScheme.onSurface,
                                  ),
                                ),
                              ),
                              if (selected)
                                Icon(
                                  Icons.check_circle_rounded,
                                  color: colorScheme.primary,
                                  size: 20,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
                if (audio.hasSleepTimer) ...[
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        foregroundColor: const Color(0xFFD9534F),
                        side: const BorderSide(color: Color(0xFFD9534F)),
                      ),
                      onPressed: () {
                        audio.setSleepTimer(SleepTimerMode.off);
                        Navigator.pop(context);
                      },
                      icon: const Icon(Icons.timer_off_outlined),
                      label: const Text('إلغاء مؤقت النوم'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
