import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../../../services/share_service.dart';
import '../data/kids_data.dart';
import '../models/kids_profile.dart';
import '../services/kids_quran_audio_service.dart';
import '../services/kids_storage_service.dart';
import '../theme/kids_theme.dart';

/// بوابة الأهل (Parental Gate):
/// تتحقق من ولي الأمر عبر مسألة ضرب عشوائية بسيطة (مثل 6 × 7 = ؟)
/// أو بالضغط المطوّل لمدة 3 ثوانٍ متواصلة.
class ParentalGateDialog extends StatefulWidget {
  final String title;
  final ParentalMathChallenge? challenge;

  const ParentalGateDialog({
    super.key,
    this.title = 'تحقّق ولي الأمر',
    this.challenge,
  });

  static Future<bool> verify(
    BuildContext context, {
    String title = 'تحقّق ولي الأمر',
    ParentalMathChallenge? challenge,
    bool isNight = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => Theme(
        data: KidsTheme.themeData(isNight),
        child: ParentalGateDialog(title: title, challenge: challenge),
      ),
    );
    return result == true;
  }

  @override
  State<ParentalGateDialog> createState() => _ParentalGateDialogState();
}

class _ParentalGateDialogState extends State<ParentalGateDialog> {
  late final ParentalMathChallenge _challenge;
  final TextEditingController _answerCtrl = TextEditingController();
  String? _errorText;
  Timer? _holdTimer;
  double _holdProgress = 0.0;

  @override
  void initState() {
    super.initState();
    _challenge = widget.challenge ?? ParentalMathChallenge.generate();
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _answerCtrl.dispose();
    super.dispose();
  }

  void _checkAnswer() {
    if (_challenge.verify(_answerCtrl.text)) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _errorText = 'الإجابة غير صحيحة، حاول مرة أخرى');
    }
  }

  void _startHold() {
    _holdTimer?.cancel();
    const totalMs = 3000;
    const stepMs = 50;
    var elapsed = 0;
    _holdTimer = Timer.periodic(const Duration(milliseconds: stepMs), (t) {
      elapsed += stepMs;
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _holdProgress = (elapsed / totalMs).clamp(0.0, 1.0));
      if (elapsed >= totalMs) {
        t.cancel();
        Navigator.of(context).pop(true);
      }
    });
  }

  void _cancelHold() {
    _holdTimer?.cancel();
    if (mounted && _holdProgress > 0) {
      setState(() => _holdProgress = 0.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Row(
        children: [
          Icon(Icons.lock_outline_rounded, color: cs.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'أجب عن المسألة التالية للدخول إلى إعدادات الأهل:',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: cs.primaryContainer.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  _challenge.questionArabic,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: cs.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('parental_math_input'),
              controller: _answerCtrl,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              onSubmitted: (_) => _checkAnswer(),
              decoration: InputDecoration(
                hintText: 'اكتب الناتج هنا',
                errorText: _errorText,
              ),
            ),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 6),
            GestureDetector(
              onLongPressStart: (_) => _startHold(),
              onLongPressEnd: (_) => _cancelHold(),
              onLongPressCancel: _cancelHold,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: cs.outlineVariant),
                ),
                child: Column(
                  children: [
                    Text(
                      'أو اضغط مطوّلاً هنا لمدة 3 ثوانٍ',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (_holdProgress > 0) ...[
                      const SizedBox(height: 6),
                      LinearProgressIndicator(value: _holdProgress),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          key: const Key('parental_math_submit'),
          onPressed: _checkAnswer,
          child: const Text('تأكيد'),
        ),
      ],
    );
  }
}

/// لوحة إعدادات الأهل المتكاملة:
/// 1. ملخص الأهل الأسبوعي (آخر 7 أيام) + زر سريع «إنشاء شهادة تقدير».
/// 2. قفل الطفل، كتم المؤثرات الصوتية، ومؤقّت النوم الهادئ (إيقاف/10/15/20 د).
/// 3. مدير تنزيلات المصحف المعلّم (جزء عمّ 37 سورة أوفلاين للسفر مع إيقاف مؤقت وتنظيف الكاش).
/// 4. النسخ الاحتياطي المحلي للعائلة (تصدير واستعادة JSON).
/// 5. تعديل مستوى الطفل وقارئ المصحف المعلّم.
class ParentalSettingsSheet extends StatefulWidget {
  final KidsController controller;
  final VoidCallback onExitKidsCorner;
  final VoidCallback? onOpenCertificate;

  const ParentalSettingsSheet({
    super.key,
    required this.controller,
    required this.onExitKidsCorner,
    this.onOpenCertificate,
  });

  static Future<void> show(
    BuildContext context, {
    required KidsController controller,
    required VoidCallback onExitKidsCorner,
    VoidCallback? onOpenCertificate,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Theme(
        data: KidsTheme.themeData(controller.parental.isNightTheme),
        child: ParentalSettingsSheet(
          controller: controller,
          onExitKidsCorner: onExitKidsCorner,
          onOpenCertificate: onOpenCertificate,
        ),
      ),
    );
  }

  @override
  State<ParentalSettingsSheet> createState() => _ParentalSettingsSheetState();
}

class _ParentalSettingsSheetState extends State<ParentalSettingsSheet> {
  int _cachedSurahs = 0;
  int _cachedBytes = 0;
  bool _downloading = false;
  bool _pauseRequested = false;
  int _currentDownloadSurah = 0;

  @override
  void initState() {
    super.initState();
    _refreshCacheStats();
  }

  Future<void> _refreshCacheStats() async {
    final stats = await KidsQuranAudioService.getCacheStats(
      widget.controller.teacherReciter,
    );
    if (!mounted) return;
    setState(() {
      _cachedSurahs = stats.cachedCount;
      _cachedBytes = stats.totalBytes;
    });
  }

  Future<void> _startOrPauseBulkDownload() async {
    if (_downloading) {
      setState(() => _pauseRequested = true);
      return;
    }

    setState(() {
      _downloading = true;
      _pauseRequested = false;
    });

    try {
      await KidsQuranAudioService.downloadAllJuzAmma(
        reciter: widget.controller.teacherReciter,
        shouldContinue: () => mounted && !_pauseRequested,
        onProgress: (done, total, currentSurah) {
          if (!mounted) return;
          setState(() {
            _cachedSurahs = done;
            _currentDownloadSurah = currentSurah;
          });
        },
      );
      await _refreshCacheStats();
      if (mounted && !_pauseRequested && _cachedSurahs >= 37) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم تحميل سور جزء عمّ كاملةً للعمل أوفلاين في السفر ✓'),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('توقّف التحميل مؤقتاً — تحقّق من الاتصال بالإنترنت وأكمل لاحقاً.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _downloading = false;
          _pauseRequested = false;
          _currentDownloadSurah = 0;
        });
      }
    }
  }

  Future<void> _clearReciterCache() async {
    await KidsQuranAudioService.clearCacheForReciter(
      widget.controller.teacherReciter,
    );
    await _refreshCacheStats();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم تنظيف كاش المصحف المعلّم وتفريغ المساحة ✓')),
    );
  }

  Future<void> _exportFamilyBackup() async {
    final jsonText = widget.controller.exportFamilyBackupJson();
    try {
      final dir = await getApplicationDocumentsDirectory();
      final outFile = File(
        '${dir.path}${Platform.pathSeparator}alsakeenah_kids_backup.json',
      );
      await outFile.writeAsString(jsonText, flush: true);
    } catch (_) {}

    if (!mounted) return;
    await ShareService.shareText(
      context,
      text: jsonText,
      subject: 'نسخة احتياطية لإنجاز العائلة — براعم السكينة',
      chooserTitle: 'حفظ أو مشاركة نسخة إنجاز العائلة',
    );
  }

  Future<void> _importFamilyBackup() async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json', 'txt'],
        withData: true,
      );
      if (picked != null && picked.files.isNotEmpty) {
        final file = picked.files.first;
        String? raw;
        if (file.path != null) {
          raw = await File(file.path!).readAsString();
        } else if (file.bytes != null) {
          raw = String.fromCharCodes(file.bytes!);
        }
        if (raw != null && mounted) {
          await _applyBackupJson(raw);
          return;
        }
      }
    } catch (_) {
      // Fall through cleanly to manual paste dialog if file picker fails
    }

    if (!mounted) return;
    final pasteCtrl = TextEditingController();
    final pasted = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('استعادة نسخة العائلة (JSON)'),
        content: TextField(
          controller: pasteCtrl,
          maxLines: 6,
          decoration: const InputDecoration(
            hintText: 'الصق نص النسخة الاحتياطية هنا...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, pasteCtrl.text.trim()),
            child: const Text('استعادة'),
          ),
        ],
      ),
    );
    pasteCtrl.dispose();
    if (pasted != null && pasted.isNotEmpty && mounted) {
      await _applyBackupJson(pasted);
    }
  }

  Future<void> _applyBackupJson(String raw) async {
    final result = await widget.controller.importFamilyBackupJson(raw);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? 'تمت استعادة إنجاز العائلة بنجاح (${result.profilesCount} ملفات أطفال) ✓'
              : (result.errorMessage ?? 'تعذّر استعادة الملف.'),
        ),
      ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 MB';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final theme = Theme.of(context);
        final cs = theme.colorScheme;
        final parental = widget.controller.parental;
        final active = widget.controller.activeProfile;
        final weekly = widget.controller.weeklySummaryFor(active.id);

        return Material(
          color: cs.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          clipBehavior: Clip.antiAlias,
          child: Container(
            decoration: BoxDecoration(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(26)),
              border: Border(top: BorderSide(color: cs.outlineVariant)),
            ),
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
            child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: cs.onSurface.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(Icons.shield_outlined, color: cs.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'بوابة وإعدادات الأهل',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // 1. Weekly Parent Summary Card (last 7 days) + Certificate CTA
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer.withValues(alpha: 0.32),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: cs.primary.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.insights_rounded, color: cs.primary, size: 20),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'ملخص الأهل الأسبوعي — ${active.name} (آخر 7 أيام)',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _WeeklyChip(label: 'سور', value: '${weekly.surahsListened}'),
                            _WeeklyChip(label: 'أذكار', value: '${weekly.adhkarSaid}'),
                            _WeeklyChip(label: 'بازل', value: '${weekly.puzzlesCompleted}'),
                            _WeeklyChip(label: 'مسابقات', value: '${weekly.quizRounds}'),
                            _WeeklyChip(label: 'قصص', value: '${weekly.storiesCompleted}'),
                          ],
                        ),
                        if (widget.onOpenCertificate != null) ...[
                          const SizedBox(height: 10),
                          FilledButton.tonalIcon(
                            onPressed: () {
                              Navigator.pop(context);
                              widget.onOpenCertificate!.call();
                            },
                            icon: const Icon(Icons.workspace_premium_rounded, size: 18),
                            label: const Text(
                              'إنشاء شهادة تقدير للطفل',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 2. Lock & Sound Effects Toggles
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'قفل الطفل داخل «براعم السكينة»',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: const Text(
                      'يمنع الخروج للتطبيق الأساسي إلا بتحقّق ولي الأمر',
                    ),
                    value: parental.isLocked,
                    onChanged: widget.controller.setParentalLocked,
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'مؤثرات اللمس والتشجيع اللطيفة',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: const Text(
                      'أصوات غير موسيقية خفيفة عند اللمس وتثبيت البازل والنجوم',
                    ),
                    value: parental.sfxEnabled,
                    onChanged: widget.controller.setSfxEnabled,
                  ),
                  const Divider(),

                  // 3. Gentle Screen Bedtime Timer (Clean segmented pills — ZERO clipping!)
                  Text(
                    'مؤقّت النوم الهادئ للشاشة',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [0, 10, 15, 20].map((mins) {
                      final selected = parental.bedtimeMinutes == mins;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () =>
                                widget.controller.setBedtimeMinutes(mins),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? cs.primary
                                    : cs.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: selected
                                      ? cs.primary
                                      : cs.outlineVariant,
                                  width: 1.3,
                                ),
                              ),
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    mins == 0 ? 'إيقاف' : '$mins د',
                                    maxLines: 1,
                                    style: TextStyle(
                                      color: selected
                                          ? Colors.white
                                          : cs.onSurface,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 12),
                  const Divider(),

                  // 4. Juz Amma Offline Download Manager for Travel
                  Text(
                    'تنزيلات المصحف المعلّم أوفلاين (جزء عمّ)',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${widget.controller.teacherReciter.name} • $_cachedSurahs / 37 سورة (${_formatBytes(_cachedBytes)})',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurface.withValues(alpha: 0.72),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: (_cachedSurahs / 37.0).clamp(0.0, 1.0),
                        minHeight: 8,
                      ),
                    ),
                  ),
                  if (_downloading && _currentDownloadSurah > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'جارٍ تحميل السورة رقم $_currentDownloadSurah...',
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _startOrPauseBulkDownload,
                          icon: Icon(
                            _downloading
                                ? Icons.pause_rounded
                                : Icons.download_for_offline_rounded,
                            size: 18,
                          ),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _downloading
                                  ? 'إيقاف مؤقت'
                                  : _cachedSurahs >= 37
                                      ? 'جزء عمّ محمّل ✓'
                                      : 'تحميل جزء عمّ (37 سورة)',
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed:
                            _downloading || _cachedSurahs == 0 ? null : _clearReciterCache,
                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        label: const Text('تنظيف'),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),
                  const Divider(),

                  // 5. Local Family JSON Backup (Export / Import)
                  Text(
                    'النسخ الاحتياطي لإنجاز العائلة (JSON)',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'احفظ ملفات أطفالك ونجومهم وأوسمتهم لاستعادتها بسهولة عند تغيير الهاتف',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _exportFamilyBackup,
                          icon: const Icon(Icons.save_alt_rounded, size: 18),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('حفظ نسخة العائلة'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _importFamilyBackup,
                          icon: const Icon(Icons.restore_rounded, size: 18),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('استعادة نسخة سابقة'),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),
                  const Divider(),

                  // 6. Manual Adaptive Level & Reciter
                  Text(
                    'مستوى الطفل الحالي (${active.name})',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  for (final lvl in KidsAdaptiveLevel.values)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        active.level == lvl
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_off_rounded,
                        color: active.level == lvl ? cs.primary : null,
                      ),
                      title: Text(
                        '${lvl.arabicTitle} (${lvl.ageRangeLabel})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      onTap: () =>
                          widget.controller.updateActiveProfileMeta(level: lvl),
                    ),

                  const Divider(),
                  Text(
                    'قارئ المصحف المعلّم',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  for (final rec in KidsData.teacherReciters)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        widget.controller.teacherReciter.id == rec.id
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_off_rounded,
                        color: widget.controller.teacherReciter.id == rec.id
                            ? cs.primary
                            : null,
                      ),
                      title: Text(
                        rec.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(rec.subtitle),
                      onTap: () async {
                        await widget.controller.setTeacherReciter(rec.id);
                        await _refreshCacheStats();
                      },
                    ),

                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () async {
                      await widget.controller.setParentalLocked(false);
                      if (context.mounted) {
                        Navigator.pop(context);
                        widget.onExitKidsCorner();
                      }
                    },
                    icon: const Icon(Icons.exit_to_app_rounded),
                    label: const Text('الخروج إلى تطبيق السكينة الأساسي'),
                  ),
                ],
              ),
            ),
          ),
          ),
        );
      },
    );
  }
}

class _WeeklyChip extends StatelessWidget {
  final String label;
  final String value;

  const _WeeklyChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Text(
        '$label: $value',
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
      ),
    );
  }
}

/// شاشة النوم الهادئة للهلال بقبعة نوم عند انتهاء مؤقّت الشاشة.
class KidsBedtimeLockOverlay extends StatelessWidget {
  final VoidCallback onParentUnlock;

  const KidsBedtimeLockOverlay({
    super.key,
    required this.onParentUnlock,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF071326),
      child: KidsSkyBackground(
        isNight: true,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const KidsCrescentMascot(size: 138, sleeping: true),
                  const SizedBox(height: 22),
                  const Text(
                    'تعب الهلال وحان وقت اللعب بعيداً عن الهاتف، نراك غداً يا بطل!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFFFDE68A),
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'أحسنت اليوم يا بطل السكينة! استرح الآن والعب مع أسرتك.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFFCBD5E1),
                      fontSize: 15,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 28),
                  OutlinedButton.icon(
                    key: const Key('bedtime_parent_unlock_btn'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFFDE68A),
                      side: const BorderSide(color: Color(0xFFFDE68A)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: onParentUnlock,
                    icon: const Icon(Icons.lock_open_rounded),
                    label: const Text('فك القفل لولي الأمر'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
