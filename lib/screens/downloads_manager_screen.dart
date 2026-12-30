import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/reciters_config.dart';
import '../models/reciter.dart';
import '../providers/download_provider.dart';
import '../services/bulk_download_service.dart';
import '../utils/time_formatter.dart';

/// شاشة إدارة التحميلات الكاملة (Offline Downloads Manager):
/// تعرض جميع القراء مع عدد السور المحمّلة والمساحة المستهلكة،
/// وتتيح تحميل المصحف كاملاً، الإيقاف المؤقت، الاستئناف، الإلغاء، وحذف ملفات القارئ.
class DownloadsManagerScreen extends StatefulWidget {
  const DownloadsManagerScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const DownloadsManagerScreen(),
      ),
    );
  }

  @override
  State<DownloadsManagerScreen> createState() => _DownloadsManagerScreenState();
}

class _DownloadsManagerScreenState extends State<DownloadsManagerScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<DownloadProvider>().refreshAllStats();
      }
    });
  }

  Future<void> _confirmAndStartDownload(
    BuildContext context,
    DownloadProvider downloads,
    Reciter reciter,
    ReciterDownloadStats stats,
  ) async {
    final remaining = 114 - stats.downloadedCount;
    final freeBytes = downloads.availableDeviceBytes;
    final freeText = freeBytes != null
        ? TimeFormatter.formatBytes(freeBytes)
        : 'غير متوفرة';

    // Warn when available storage is tight relative to remaining Surahs (~6.5 MB/surah upper estimate + 250 MB safety)
    final estimatedNeedBytes = remaining * 6500000;
    final isLowStorage = freeBytes != null &&
        freeBytes < (estimatedNeedBytes + 250 * 1024 * 1024);

    final isResume = stats.downloadedCount > 0;
    final estimatedRange = isResume
        ? 'سيتم تخطي ${stats.downloadedCount} سورة محمّلة مسبقاً وتحميل المتبقي فقط ($remaining سورة).'
        : 'حجم المصحف الكامل يتراوح تقريباً بين 350 م.ب و 750 م.ب حسب القارئ.';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final theme = Theme.of(dialogCtx);
        final colorScheme = theme.colorScheme;

        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          icon: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.wifi_rounded,
              color: colorScheme.primary,
              size: 28,
            ),
          ),
          title: Text(
            isResume
                ? 'استكمال تحميل المصحف'
                : 'تحميل المصحف كاملاً (${reciter.shortName})',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'تنبيه: تحميل التلاوات الصوتية يستهلك باقة البيانات، لذا يُفضّل الاتصال بشبكة الواي فاي (Wi-Fi) قبل البدء.',
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
              ),
              const SizedBox(height: 10),
              Text(
                estimatedRange,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.72),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'المساحة المتاحة بالجهاز:',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                    Text(
                      freeText,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: isLowStorage
                            ? const Color(0xFFD9534F)
                            : colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
              if (isLowStorage) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9534F).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFD9534F).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        size: 18,
                        color: Color(0xFFD9534F),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'تنبيه: المساحة المتاحة في هاتفك محدودة نسبياً مقارنة بحجم المصحف الكامل، يُفضّل تفريغ مساحة إضافية قبل البدء.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            height: 1.45,
                            color: const Color(0xFFD9534F),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(dialogCtx, true),
              icon: const Icon(Icons.download_rounded, size: 18),
              label: Text(isResume ? 'استكمال الآن' : 'بدء التحميل'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && context.mounted) {
      downloads.startOrResumeFullDownload(reciter);
    }
  }

  Future<void> _confirmAndDeleteAll(
    BuildContext context,
    DownloadProvider downloads,
    Reciter reciter,
    ReciterDownloadStats stats,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        title: const Text('حذف جميع ملفات القارئ'),
        content: Text(
          'هل أنت متأكد من حذف جميع السور المحمّلة بصوت ${reciter.name} '
          '(${stats.downloadedCount} سورة — ${TimeFormatter.formatBytes(stats.totalBytes)}) لتفريغ المساحة؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text(
              'حذف الكل',
              style: TextStyle(
                color: Color(0xFFD9534F),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final count = await downloads.deleteAllForReciter(reciter);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'تم حذف $count سورة بصوت ${reciter.shortName} وتفريغ المساحة بنجاح',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Consumer<DownloadProvider>(
      builder: (context, downloads, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('إدارة التحميلات'),
            actions: [
              IconButton(
                tooltip: 'تحديث الإحصائيات',
                onPressed:
                    downloads.isRefreshing ? null : downloads.refreshAllStats,
                icon: downloads.isRefreshing
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colorScheme.primary,
                        ),
                      )
                    : const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          body: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            itemCount: RecitersConfig.reciters.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return _StorageSummaryBanner(downloads: downloads);
              }
              final reciter = RecitersConfig.reciters[index - 1];
              final stats = downloads.statsFor(reciter.id);
              final job = downloads.jobFor(reciter.id);

              return _ReciterDownloadCard(
                reciter: reciter,
                stats: stats,
                job: job,
                onStartOrResume: () => _confirmAndStartDownload(
                  context,
                  downloads,
                  reciter,
                  stats,
                ),
                onDirectResume: () =>
                    downloads.startOrResumeFullDownload(reciter),
                onPause: () => downloads.pauseDownload(reciter),
                onCancel: () => downloads.cancelDownload(reciter),
                onDeleteAll: () => _confirmAndDeleteAll(
                  context,
                  downloads,
                  reciter,
                  stats,
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _StorageSummaryBanner extends StatelessWidget {
  final DownloadProvider downloads;

  const _StorageSummaryBanner({required this.downloads});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(
          alpha: isDark ? 0.4 : 0.65,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.cloud_done_rounded,
                color: colorScheme.primary,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'الاستماع بدون إنترنت (أوفلاين)',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.primary,
                  ),
                ),
              ),
              if (downloads.hasAnyActiveDownload)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primary,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'جاري التحميل',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _SummaryStat(
                  label: 'السور المحمّلة',
                  value: '${downloads.totalDownloadedSurahsAcrossAll} سورة',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SummaryStat(
                  label: 'المساحة المستهلكة',
                  value: TimeFormatter.formatBytes(
                    downloads.totalDownloadedBytesAcrossAll,
                  ),
                ),
              ),
              if (downloads.availableDeviceBytes != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: _SummaryStat(
                    label: 'المساحة المتاحة',
                    value: TimeFormatter.formatBytes(
                      downloads.availableDeviceBytes!,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurface.withValues(alpha: 0.65),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _ReciterDownloadCard extends StatelessWidget {
  final Reciter reciter;
  final ReciterDownloadStats stats;
  final BulkDownloadState job;
  final VoidCallback onStartOrResume;
  final VoidCallback onDirectResume;
  final VoidCallback onPause;
  final VoidCallback onCancel;
  final VoidCallback onDeleteAll;

  const _ReciterDownloadCard({
    required this.reciter,
    required this.stats,
    required this.job,
    required this.onStartOrResume,
    required this.onDirectResume,
    required this.onPause,
    required this.onCancel,
    required this.onDeleteAll,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final isComplete = stats.isComplete;
    final isDownloading = job.isDownloading;
    final isPaused = job.isPaused;
    final hasError = job.hasError;

    final displayedCompleted =
        isDownloading ? job.completedCount : stats.downloadedCount;
    final overallFraction =
        isDownloading ? job.overallProgress : stats.fraction;
    final overallPercent = (overallFraction * 100).round();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDownloading
              ? colorScheme.primary.withValues(alpha: 0.75)
              : (isComplete
                  ? colorScheme.primary.withValues(alpha: 0.45)
                  : colorScheme.outlineVariant),
          width: isDownloading ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Reciter Name + Completed Badge
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isComplete
                      ? Icons.offline_pin_rounded
                      : Icons.record_voice_over_rounded,
                  color: colorScheme.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reciter.name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${reciter.style} • ${reciter.riwayah} • ${reciter.country}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurface.withValues(alpha: 0.62),
                      ),
                    ),
                  ],
                ),
              ),
              if (isComplete)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        size: 14,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'محمّل',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),

          const SizedBox(height: 12),

          // Count & Storage Metrics Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$overallPercent% • $displayedCompleted / 114 سورة',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: displayedCompleted > 0
                      ? colorScheme.primary
                      : colorScheme.onSurface.withValues(alpha: 0.65),
                ),
              ),
              Text(
                stats.totalBytes > 0
                    ? TimeFormatter.formatBytes(stats.totalBytes)
                    : '0 م.ب',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.65),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),

          // Primary Progress Bar (Overall Reciter Progress)
          Directionality(
            textDirection: TextDirection.ltr,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: overallFraction,
                minHeight: 7,
                backgroundColor:
                    colorScheme.primaryContainer.withValues(alpha: 0.45),
                valueColor: AlwaysStoppedAnimation(colorScheme.primary),
              ),
            ),
          ),

          // Secondary Progress Bar (Current Active Surah)
          if (isDownloading && job.currentSurahName != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.65,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'جاري تحميل ${job.currentSurahName}...',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${(job.currentSurahProgress * 100).round()}%',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: job.currentSurahProgress > 0
                            ? job.currentSurahProgress
                            : null,
                        minHeight: 4,
                        backgroundColor: colorScheme.outlineVariant,
                        valueColor:
                            AlwaysStoppedAnimation(colorScheme.secondary),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Paused Notice
          if (isPaused) ...[
            const SizedBox(height: 8),
            Text(
              'تم إيقاف التحميل مؤقتاً — تم حفظ السور المكتملة ويمكنك الاستئناف في أي وقت.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.secondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],

          // Friendly Network Error Notice
          if (hasError && job.errorMessage != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFD9534F).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFD9534F).withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.wifi_off_rounded,
                    size: 18,
                    color: Color(0xFFD9534F),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      job.errorMessage!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),

          // Action Buttons Row
          Row(
            children: [
              if (isDownloading) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: onPause,
                    icon: const Icon(Icons.pause_rounded, size: 18),
                    label: const Text('إيقاف مؤقت'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFD9534F),
                    side: const BorderSide(color: Color(0xFFD9534F)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: onCancel,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text('إلغاء'),
                ),
              ] else if (isPaused) ...[
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: onDirectResume,
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('استئناف', maxLines: 1),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: onCancel,
                  child: const Text('إلغاء', maxLines: 1),
                ),
              ] else if (!isComplete) ...[
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: hasError ? onDirectResume : onStartOrResume,
                    icon: Icon(
                      stats.downloadedCount > 0
                          ? Icons.downloading_rounded
                          : Icons.download_rounded,
                      size: 18,
                    ),
                    label: Text(
                      stats.downloadedCount > 0
                          ? 'استكمال التحميل'
                          : 'تحميل المصحف كاملاً',
                    ),
                  ),
                ),
              ],
              if (!isDownloading && stats.downloadedCount > 0) ...[
                if (!isComplete || isPaused) const SizedBox(width: 8),
                if (isComplete)
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFD9534F),
                        side: BorderSide(
                          color: const Color(0xFFD9534F).withValues(alpha: 0.5),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: onDeleteAll,
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('حذف جميع ملفات القارئ'),
                    ),
                  )
                else
                  IconButton.outlined(
                    tooltip: 'حذف جميع ملفات القارئ',
                    style: IconButton.styleFrom(
                      foregroundColor: const Color(0xFFD9534F),
                      side: BorderSide(
                        color: const Color(0xFFD9534F).withValues(alpha: 0.45),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: onDeleteAll,
                    icon: const Icon(Icons.delete_outline_rounded, size: 20),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
