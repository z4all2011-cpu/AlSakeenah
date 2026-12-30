import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../providers/library_provider.dart';
import '../screens/downloads_manager_screen.dart';
import '../services/storage_service.dart';
import '../utils/time_formatter.dart';

/// نافذة إعدادات التشغيل بدون إنترنت:
/// تتيح اختيار مجلد محلي من ذاكرة الهاتف (للقارئ الحالي أو عام)
/// مع دعم التسمية القياسية مثل "001 - سورة الفاتحة.mp3" أو "001.mp3".
class OfflineSettingsSheet extends StatefulWidget {
  const OfflineSettingsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const OfflineSettingsSheet(),
    );
  }

  @override
  State<OfflineSettingsSheet> createState() => _OfflineSettingsSheetState();
}

class _OfflineSettingsSheetState extends State<OfflineSettingsSheet> {
  int _downloadedBytes = 0;

  @override
  void initState() {
    super.initState();
    _loadStorageStats();
  }

  Future<void> _loadStorageStats() async {
    final library = context.read<LibraryProvider>();
    final bytes = await library.getDownloadedBytes(library.selectedReciter);
    if (mounted) {
      setState(() => _downloadedBytes = bytes);
    }
  }

  Future<void> _pickFolder(String key) async {
    if (Platform.isAndroid) {
      await Permission.audio.request();
      await Permission.storage.request();
    }
    final selectedDir = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'اختر مجلد ملفات القرآن الصوتية (MP3)',
    );
    if (selectedDir != null && mounted) {
      await context.read<LibraryProvider>().setLocalFolder(key, selectedDir);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم ربط المجلد المحلي بنجاح للتشغيل بدون إنترنت'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Consumer<LibraryProvider>(
      builder: (context, library, _) {
        final reciter = library.selectedReciter;
        final reciterFolder = library.localFolders[reciter.id];
        final globalFolder =
            library.localFolders[StorageService.globalFolderKey];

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
            child: SingleChildScrollView(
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
                          Icons.folder_copy_rounded,
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'التشغيل المحلي بدون إنترنت',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'متوفر أوفلاين لـ ${reciter.shortName}: ${library.offlineAvailableSurahs.length} سورة (${TimeFormatter.formatBytes(_downloadedBytes)})',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurface
                                    .withValues(alpha: 0.65),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(context);
                        DownloadsManagerScreen.open(context);
                      },
                      icon: const Icon(
                        Icons.download_for_offline_rounded,
                        size: 20,
                      ),
                      label: const Text('إدارة تحميل المصاحف كاملة (أوفلاين)'),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer.withValues(
                        alpha: isDark ? 0.35 : 0.5,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'يدعم التطبيق التشغيل التلقائي من أي مجلد محلي على هاتفك بصيغة التسمية القياسية مثل:\n"001 - سورة الفاتحة.mp3" أو "001.mp3".',
                            style: theme.textTheme.bodySmall?.copyWith(
                              height: 1.5,
                              color: colorScheme.onSurface
                                  .withValues(alpha: 0.85),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _FolderTile(
                    title: 'مجلد خاص بـ ${reciter.shortName}',
                    path: reciterFolder,
                    onPick: () => _pickFolder(reciter.id),
                    onClear: reciterFolder == null
                        ? null
                        : () => library.setLocalFolder(reciter.id, null),
                  ),
                  const SizedBox(height: 10),
                  _FolderTile(
                    title: 'مجلد محلي عام (احتياطي لجميع القراء)',
                    path: globalFolder,
                    onPick: () => _pickFolder(StorageService.globalFolderKey),
                    onClear: globalFolder == null
                        ? null
                        : () => library.setLocalFolder(
                              StorageService.globalFolderKey,
                              null,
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

class _FolderTile extends StatelessWidget {
  final String title;
  final String? path;
  final VoidCallback onPick;
  final VoidCallback? onClear;

  const _FolderTile({
    required this.title,
    required this.path,
    required this.onPick,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (onClear != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'إزالة المجلد',
                  onPressed: onClear,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            path ?? 'لم يتم اختيار مجلد بعد (سيُستخدم البث المباشر أو التحميل)',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: path != null
                  ? colorScheme.primary
                  : colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: onPick,
              icon: const Icon(Icons.folder_open_rounded, size: 18),
              label: Text(path == null ? 'اختيار مجلد من الهاتف' : 'تغيير المجلد'),
            ),
          ),
        ],
      ),
    );
  }
}
