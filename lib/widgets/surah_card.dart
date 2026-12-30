import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/surah.dart';

/// بطاقة أنيقة لعرض بيانات السورة:
/// الرقم داخل زخرفة ثمانية، الاسم، نوعها (مكية/مدنية)، عدد الآيات،
/// وحالة التشغيل والتحميل والمفضلة.
class SurahCard extends StatelessWidget {
  final Surah surah;
  final bool isCurrentSurah;
  final bool isPlaying;
  final bool isFavorite;
  final bool isOfflineAvailable;
  final double? downloadProgress;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;
  final VoidCallback onDownloadOrManage;

  const SurahCard({
    super.key,
    required this.surah,
    required this.isCurrentSurah,
    required this.isPlaying,
    required this.isFavorite,
    required this.isOfflineAvailable,
    required this.downloadProgress,
    required this.onTap,
    required this.onToggleFavorite,
    required this.onDownloadOrManage,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final cardBg = isCurrentSurah
        ? colorScheme.primaryContainer.withValues(alpha: isDark ? 0.55 : 0.45)
        : colorScheme.surface;

    final borderColor = isCurrentSurah
        ? colorScheme.primary.withValues(alpha: 0.7)
        : colorScheme.outlineVariant;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: borderColor,
          width: isCurrentSurah ? 1.4 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                _SurahNumberBadge(
                  number: surah.number,
                  isActive: isCurrentSurah,
                  isPlaying: isPlaying,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              surah.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: isCurrentSurah
                                    ? colorScheme.primary
                                    : colorScheme.onSurface,
                              ),
                            ),
                          ),
                          if (isCurrentSurah && isPlaying) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.primary,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'يُتلى الآن',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          _MetaTag(
                            label: surah.revelationType.arabicLabel,
                            isHighlighted:
                                surah.revelationType == RevelationType.madani,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            surah.ayahCountLabel,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color:
                                  colorScheme.onSurface.withValues(alpha: 0.62),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if (isOfflineAvailable) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.primary
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.check_rounded,
                                    size: 12,
                                    color: colorScheme.primary,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    'محمّل',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colorScheme.primary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 10.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                _DownloadActionButton(
                  isOfflineAvailable: isOfflineAvailable,
                  downloadProgress: downloadProgress,
                  onTap: onDownloadOrManage,
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip:
                      isFavorite ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
                  onPressed: onToggleFavorite,
                  icon: Icon(
                    isFavorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 21,
                    color: isFavorite
                        ? const Color(0xFFD9534F)
                        : colorScheme.onSurface.withValues(alpha: 0.45),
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

class _SurahNumberBadge extends StatelessWidget {
  final int number;
  final bool isActive;
  final bool isPlaying;

  const _SurahNumberBadge({
    required this.number,
    required this.isActive,
    required this.isPlaying,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final accent = isActive ? colorScheme.primary : colorScheme.secondary;

    return SizedBox(
      width: 44,
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.rotate(
            angle: math.pi / 4,
            child: Container(
              width: 31,
              height: 31,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: isActive ? 0.16 : 0.08),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: accent.withValues(alpha: isActive ? 0.8 : 0.42),
                  width: 1.2,
                ),
              ),
            ),
          ),
          Container(
            width: 31,
            height: 31,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color: accent.withValues(alpha: isActive ? 0.65 : 0.35),
                width: 1.1,
              ),
            ),
          ),
          if (isActive && isPlaying)
            Icon(
              Icons.pause_rounded,
              size: 19,
              color: colorScheme.primary,
            )
          else
            Text(
              '$number',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isActive
                        ? colorScheme.primary
                        : colorScheme.onSurface.withValues(alpha: 0.85),
                  ),
            ),
        ],
      ),
    );
  }
}

class _MetaTag extends StatelessWidget {
  final String label;
  final bool isHighlighted;

  const _MetaTag({
    required this.label,
    required this.isHighlighted,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = isHighlighted ? colorScheme.secondary : colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
              fontSize: 11,
            ),
      ),
    );
  }
}

class _DownloadActionButton extends StatelessWidget {
  final bool isOfflineAvailable;
  final double? downloadProgress;
  final VoidCallback onTap;

  const _DownloadActionButton({
    required this.isOfflineAvailable,
    required this.downloadProgress,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    if (downloadProgress != null) {
      return IconButton(
        visualDensity: VisualDensity.compact,
        tooltip: 'إلغاء التحميل',
        onPressed: onTap,
        icon: SizedBox(
          width: 22,
          height: 22,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CircularProgressIndicator(
                value: downloadProgress! > 0 ? downloadProgress : null,
                strokeWidth: 2.3,
                color: colorScheme.primary,
              ),
              Icon(
                Icons.close_rounded,
                size: 12,
                color: colorScheme.primary,
              ),
            ],
          ),
        ),
      );
    }

    return IconButton(
      visualDensity: VisualDensity.compact,
      tooltip: isOfflineAvailable ? 'متوفرة بدون إنترنت' : 'تحميل للاستماع أوفلاين',
      onPressed: onTap,
      icon: Icon(
        isOfflineAvailable
            ? Icons.download_done_rounded
            : Icons.download_for_offline_outlined,
        size: 21,
        color: isOfflineAvailable
            ? colorScheme.primary
            : colorScheme.onSurface.withValues(alpha: 0.45),
      ),
    );
  }
}
