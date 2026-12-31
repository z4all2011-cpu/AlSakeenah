import 'dart:io';
import 'package:flutter/material.dart';
import '../services/update_service.dart';
import '../utils/time_formatter.dart';

/// نافذة حوار هادئة ومتناسقة مع الوضعين النهاري والليلي (OLED) لعرض التحديث الجديد،
/// تتضمن ملاحظات الإصدار، شريط تقدم التحميل بالميجابايت والنسبة المئوية،
/// والتحقق الأمني من بصمة SHA-256 قبل فتح مثبّت أندرويد.
class UpdateDialog extends StatefulWidget {
  final AppUpdateInfo updateInfo;
  final UpdateService updateService;

  /// Optional callback invoked when the user checks
  /// "عدم الإظهار مرة أخرى لهذا الإصدار" and closes the automatic update prompt.
  /// Left null for manual update checks so they always display cleanly.
  final Future<void> Function(String version)? onDismissVersion;

  const UpdateDialog({
    super.key,
    required this.updateInfo,
    required this.updateService,
    this.onDismissVersion,
  });

  static Future<void> show(
    BuildContext context, {
    required AppUpdateInfo updateInfo,
    UpdateService? updateService,
    Future<void> Function(String version)? onDismissVersion,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => UpdateDialog(
        updateInfo: updateInfo,
        updateService: updateService ?? UpdateService(),
        onDismissVersion: onDismissVersion,
      ),
    );
  }

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

enum _DialogStage {
  prompt,
  downloading,
  verifying,
  permissionNeeded,
  readyToInstall,
  error,
}

class _UpdateDialogState extends State<UpdateDialog> {
  _DialogStage _stage = _DialogStage.prompt;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  String? _errorMessage;
  File? _verifiedApkFile;
  bool _dontShowAgain = false;
  bool _didPersistDismissal = false;

  Future<void> _persistDismissalIfChecked() async {
    if (_didPersistDismissal ||
        !_dontShowAgain ||
        widget.onDismissVersion == null) {
      return;
    }
    _didPersistDismissal = true;
    await widget.onDismissVersion!(widget.updateInfo.tagName);
  }

  Future<void> _handleLaterDismiss() async {
    await _persistDismissalIfChecked();
    if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  void initState() {
    super.initState();
    _totalBytes = widget.updateInfo.apkSizeBytes;
  }

  Future<void> _startDownload() async {
    setState(() {
      _stage = _DialogStage.downloading;
      _receivedBytes = 0;
      _totalBytes = widget.updateInfo.apkSizeBytes;
      _errorMessage = null;
    });

    try {
      final apkFile = await widget.updateService.downloadAndVerifyUpdate(
        widget.updateInfo,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _receivedBytes = received;
            if (total > 0) _totalBytes = total;
          });
        },
        onVerifying: () {
          if (!mounted) return;
          setState(() => _stage = _DialogStage.verifying);
        },
      );

      if (!mounted) return;
      _verifiedApkFile = apkFile;
      await _launchInstaller(apkFile);
    } on UpdateCancelledException {
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = _DialogStage.error;
        _errorMessage = e is UpdateIntegrityException
            ? e.message
            : 'تعذّر تحميل التحديث. تحقق من اتصالك بالإنترنت وحاول مجدداً.';
      });
    }
  }

  Future<void> _launchInstaller(File apkFile) async {
    final result = await widget.updateService.triggerAndroidInstall(apkFile);
    if (!mounted) return;

    switch (result) {
      case ApkInstallResult.launched:
        setState(() => _stage = _DialogStage.readyToInstall);
        break;
      case ApkInstallResult.permissionRequired:
        setState(() => _stage = _DialogStage.permissionNeeded);
        break;
      case ApkInstallResult.failed:
        setState(() {
          _stage = _DialogStage.error;
          _errorMessage =
              'تعذّر فتح مثبّت أندرويد تلقائياً. يرجى المحاولة مرة أخرى.';
        });
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final info = widget.updateInfo;

    final progress = _totalBytes > 0
        ? (_receivedBytes / _totalBytes).clamp(0.0, 1.0)
        : 0.0;
    final percent = (progress * 100).round();

    return PopScope(
      canPop: _stage != _DialogStage.downloading &&
          _stage != _DialogStage.verifying,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _stage == _DialogStage.prompt) {
          _persistDismissalIfChecked();
        }
      },
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        icon: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            _stage == _DialogStage.error
                ? Icons.error_outline_rounded
                : (_stage == _DialogStage.verifying
                    ? Icons.verified_user_rounded
                    : Icons.system_update_rounded),
            color: _stage == _DialogStage.error
                ? const Color(0xFFD9534F)
                : colorScheme.primary,
            size: 28,
          ),
        ),
        title: Text(
          _stage == _DialogStage.downloading
              ? 'جاري تحميل التحديث...'
              : (_stage == _DialogStage.verifying
                  ? 'التحقق الأمني (SHA-256)...'
                  : 'تحديث جديد متاح'),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Version comparison pills
              Center(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    _VersionBadge(
                      label: 'الحالي: ${info.currentVersion}',
                      highlighted: false,
                    ),
                    _VersionBadge(
                      label: 'الجديد: ${info.tagName}',
                      highlighted: true,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              if (info.hasSha256Verification)
                Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        size: 15,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'التحقق التلقائي ببصمة SHA-256 مفعّل',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 12),

              if (_stage == _DialogStage.prompt) ...[
                if (info.releaseNotes.isNotEmpty)
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(maxHeight: 180),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: colorScheme.outlineVariant),
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ما الجديد في هذا الإصدار:',
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colorScheme.primary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            info.releaseNotes,
                            style: theme.textTheme.bodySmall?.copyWith(
                              height: 1.55,
                              color:
                                  colorScheme.onSurface.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Text(
                    'يتوفر إصدار أحدث من تطبيق السكينة يتضمن تحسينات وإصلاحات جديدة.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                  ),
                if (info.apkSizeBytes > 0) ...[
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      'حجم ملف التحديث: ${TimeFormatter.formatBytes(info.apkSizeBytes)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurface.withValues(alpha: 0.62),
                      ),
                    ),
                  ),
                ],
                if (widget.onDismissVersion != null) ...[
                  const SizedBox(height: 10),
                  Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () =>
                          setState(() => _dontShowAgain = !_dontShowAgain),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 2,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 24,
                              height: 24,
                              child: Checkbox(
                                value: _dontShowAgain,
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                onChanged: (val) => setState(
                                  () => _dontShowAgain = val ?? false,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'عدم الإظهار مرة أخرى لهذا الإصدار',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurface
                                      .withValues(alpha: 0.8),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ] else if (_stage == _DialogStage.downloading) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '$percent%',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      _totalBytes > 0
                          ? '${TimeFormatter.formatBytes(_receivedBytes)} / ${TimeFormatter.formatBytes(_totalBytes)}'
                          : TimeFormatter.formatBytes(_receivedBytes),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: _totalBytes > 0 ? progress : null,
                      minHeight: 8,
                      backgroundColor:
                          colorScheme.primaryContainer.withValues(alpha: 0.45),
                      valueColor: AlwaysStoppedAnimation(colorScheme.primary),
                    ),
                  ),
                ),
              ] else if (_stage == _DialogStage.verifying) ...[
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: CircularProgressIndicator(),
                  ),
                ),
                Text(
                  'جاري مطابقة بصمة SHA-256 للتأكد من سلامة ملف التحديث...',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
                ),
              ] else if (_stage == _DialogStage.permissionNeeded) ...[
                Text(
                  'يرجى تفعيل خيار "السماح من هذا المصدر" لتطبيق السكينة في الإعدادات التي فُتحت الآن، ثم العودة والضغط على "تثبيت التحديث".',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.55),
                ),
              ] else if (_stage == _DialogStage.readyToInstall) ...[
                Text(
                  'تم التحقق من سلامة الملف بنجاح وفتح مثبّت أندرويد. إذا لم تظهر نافذة التثبيت اضغط الزر أدناه.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.55),
                ),
              ] else if (_stage == _DialogStage.error) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9534F).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFD9534F).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    _errorMessage ?? 'حدث خطأ أثناء التحديث.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      height: 1.5,
                      color: const Color(0xFFD9534F),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: _buildActions(context),
      ),
    );
  }

  List<Widget> _buildActions(BuildContext context) {
    switch (_stage) {
      case _DialogStage.prompt:
        return [
          TextButton(
            onPressed: _handleLaterDismiss,
            child: const Text('لاحقاً'),
          ),
          FilledButton.icon(
            onPressed: _startDownload,
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text('تحديث الآن'),
          ),
        ];
      case _DialogStage.downloading:
        return [
          TextButton(
            onPressed: () {
              widget.updateService.cancelDownload();
              Navigator.pop(context);
            },
            child: const Text(
              'إلغاء التحميل',
              style: TextStyle(color: Color(0xFFD9534F)),
            ),
          ),
        ];
      case _DialogStage.verifying:
        return const [];
      case _DialogStage.permissionNeeded:
      case _DialogStage.readyToInstall:
        return [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إغلاق'),
          ),
          if (_verifiedApkFile != null)
            FilledButton.icon(
              onPressed: () => _launchInstaller(_verifiedApkFile!),
              icon: const Icon(Icons.install_mobile_rounded, size: 18),
              label: const Text('تثبيت التحديث'),
            ),
        ];
      case _DialogStage.error:
        return [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إغلاق'),
          ),
          FilledButton.icon(
            onPressed: _startDownload,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('إعادة المحاولة'),
          ),
        ];
    }
  }
}

class _VersionBadge extends StatelessWidget {
  final String label;
  final bool highlighted;

  const _VersionBadge({
    required this.label,
    required this.highlighted,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: highlighted
            ? colorScheme.primaryContainer
            : colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: highlighted ? colorScheme.primary : colorScheme.outlineVariant,
        ),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: highlighted
                  ? colorScheme.primary
                  : colorScheme.onSurface.withValues(alpha: 0.72),
            ),
      ),
    );
  }
}
