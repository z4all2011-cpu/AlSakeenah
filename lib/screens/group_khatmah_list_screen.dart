import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/group_khatmah.dart';
import '../services/group_khatmah_service.dart';
import 'group_khatmah_detail_screen.dart';

/// شاشة قائمة «الختمات الجماعية» (ختماتي):
/// - عرض الختمات المحفوظة مع نسبة إنجاز كل ختمة (تعمل أوفلاين من آخر نسخة مخبّأة).
/// - اكتشاف لطيف لكود ختمة في الحافظة للانضمام بضغطة واحدة.
/// - إنشاء ختمة جديدة (30 جزءاً أو 60 حزباً) أو الانضمام بكود/رسالة واتساب بدون تسجيل دخول.
class GroupKhatmahListScreen extends StatefulWidget {
  final GroupKhatmahService? service;

  const GroupKhatmahListScreen({super.key, this.service});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const GroupKhatmahListScreen()),
    );
  }

  @override
  State<GroupKhatmahListScreen> createState() => _GroupKhatmahListScreenState();
}

class _GroupKhatmahListScreenState extends State<GroupKhatmahListScreen> {
  late final GroupKhatmahService _service;
  List<SavedGroupKhatmahEntry> _saved = [];
  bool _isLoading = true;
  String? _clipboardDetectedCode;
  bool _clipboardDismissed = false;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? GroupKhatmahService();
    _loadSavedAndCheckClipboard();
  }

  Future<void> _loadSavedAndCheckClipboard() async {
    final saved = await _service.getSavedKhatmahs();
    if (!mounted) return;
    setState(() {
      _saved = saved;
      _isLoading = false;
    });
    await _checkClipboardForCode(saved);
  }

  Future<void> _checkClipboardForCode(
    List<SavedGroupKhatmahEntry> saved,
  ) async {
    if (_clipboardDismissed) return;
    try {
      final clip = await Clipboard.getData(Clipboard.kTextPlain);
      final code = GroupKhatmahService.extractKhatmahCode(clip?.text);
      if (code == null) return;
      final alreadySaved = saved.any((e) => e.code == code);
      if (!alreadySaved && mounted) {
        setState(() => _clipboardDetectedCode = code);
      }
    } catch (_) {}
  }

  Future<void> _openKhatmahByCode(String code) async {
    await GroupKhatmahDetailScreen.open(context, code: code);
    if (!mounted) return;
    await _loadSavedAndCheckClipboard();
  }

  Future<void> _showCreateKhatmahSheet() async {
    final savedName = await _service.getSavedReaderName();
    if (!mounted) return;

    final titleCtrl = TextEditingController();
    final dedicationCtrl = TextEditingController();
    final nameCtrl = TextEditingController(text: savedName);
    int selectedParts = 30;
    bool isSubmitting = false;

    final created = await showModalBottomSheet<GroupKhatmah>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final theme = Theme.of(ctx);
            final cs = theme.colorScheme;
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: cs.surface,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(26)),
                  border: Border(top: BorderSide(color: cs.outlineVariant)),
                ),
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: cs.onSurface.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'إنشاء ختمة جماعية جديدة',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'بدون تسجيل دخول • سيصدر كود دعوة فوري لمشاركته مع العائلة والأصدقاء',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurface.withValues(alpha: 0.65),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: titleCtrl,
                          maxLength: 70,
                          decoration: const InputDecoration(
                            labelText: 'عنوان الختمة *',
                            hintText: 'مثال: ختمة العائلة في شهر رجب',
                            prefixIcon: Icon(Icons.menu_book_outlined),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: dedicationCtrl,
                          maxLength: 160,
                          decoration: const InputDecoration(
                            labelText: 'إهداء أو نية الختمة (اختياري)',
                            hintText: 'مثال: صدقة جارية عن روح ...',
                            prefixIcon: Icon(Icons.volunteer_activism_outlined),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: nameCtrl,
                          maxLength: 36,
                          decoration: const InputDecoration(
                            labelText: 'اسمك *',
                            hintText: 'مثال: أحمد / أم محمد',
                            prefixIcon: Icon(Icons.person_outline_rounded),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'تقسيم الختمة',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _SplitOptionTile(
                                title: '30 جزءاً',
                                subtitle: 'التقسيم الأشهر',
                                selected: selectedParts == 30,
                                onTap: () =>
                                    setSheetState(() => selectedParts = 30),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _SplitOptionTile(
                                title: '60 حزباً',
                                subtitle: 'للمجموعات الأكبر',
                                selected: selectedParts == 60,
                                onTap: () =>
                                    setSheetState(() => selectedParts = 60),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: isSubmitting
                              ? null
                              : () async {
                                  final title = titleCtrl.text.trim();
                                  final creator = nameCtrl.text.trim();
                                  if (title.length < 2) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'يرجى إدخال عنوان واضح للختمة.',
                                        ),
                                      ),
                                    );
                                    return;
                                  }
                                  if (creator.isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('يرجى إدخال اسمك.'),
                                      ),
                                    );
                                    return;
                                  }
                                  setSheetState(() => isSubmitting = true);
                                  try {
                                    final res = await _service.createKhatmah(
                                      title: title,
                                      dedication: dedicationCtrl.text.trim(),
                                      partsCount: selectedParts,
                                      creatorName: creator,
                                    );
                                    if (ctx.mounted) Navigator.pop(ctx, res);
                                  } on GroupKhatmahException catch (e) {
                                    setSheetState(() => isSubmitting = false);
                                    if (mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(content: Text(e.message)),
                                      );
                                    }
                                  }
                                },
                          icon: isSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.add_rounded, size: 20),
                          label: const Text(
                            'إنشاء الختمة وإصدار كود الدعوة',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    titleCtrl.dispose();
    dedicationCtrl.dispose();
    nameCtrl.dispose();

    if (created != null && mounted) {
      await GroupKhatmahDetailScreen.open(
        context,
        code: created.code,
        initialKhatmah: created,
      );
      if (mounted) await _loadSavedAndCheckClipboard();
    }
  }

  Future<void> _showJoinByCodeDialog() async {
    final ctrl = TextEditingController();
    final extracted = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('الانضمام إلى ختمة جماعية'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'أدخل كود الختمة المكوّن من 6 خانات أو الصق رسالة الدعوة من واتساب مباشرةً:',
              style: TextStyle(fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              autofocus: true,
              maxLines: 2,
              minLines: 1,
              decoration: const InputDecoration(
                hintText: 'مثال: H7K9M2 أو رابط الدعوة',
                prefixIcon: Icon(Icons.vpn_key_outlined),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final code = GroupKhatmahService.extractKhatmahCode(
                ctrl.text,
                allowDirectLettersOnly: true,
              );
              if (code == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'لم يُعثر على كود ختمة صالح (6 أحرف أو أرقام).',
                    ),
                  ),
                );
                return;
              }
              Navigator.pop(ctx, code);
            },
            child: const Text('انضمام'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (extracted != null && mounted) {
      await _openKhatmahByCode(extracted);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الختمة الجماعية'),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
          children: [
            // Gentle Clipboard Detected Banner
            if (_clipboardDetectedCode != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cs.primaryContainer.withValues(
                    alpha: isDark ? 0.38 : 0.72,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: cs.primary.withValues(alpha: 0.55),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.content_paste_go_rounded, color: cs.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'كود ختمة في الحافظة: $_clipboardDetectedCode',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            'انضم بضغطة واحدة لمتابعة الأجزاء',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 11.5,
                              color: cs.onSurface.withValues(alpha: 0.72),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                      ),
                      onPressed: () {
                        final code = _clipboardDetectedCode!;
                        setState(() {
                          _clipboardDetectedCode = null;
                          _clipboardDismissed = true;
                        });
                        _openKhatmahByCode(code);
                      },
                      child: const Text('انضمام'),
                    ),
                    IconButton(
                      tooltip: 'إخفاء',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() {
                        _clipboardDetectedCode = null;
                        _clipboardDismissed = true;
                      }),
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Action Buttons: Create + Join by Code
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _showCreateKhatmahSheet,
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 19),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'إنشاء ختمة جديدة',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _showJoinByCodeDialog,
                    icon: const Icon(Icons.vpn_key_outlined, size: 19),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'الانضمام بكود',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),

            Text(
              'ختماتي',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),

            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_saved.isEmpty)
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF101916) : cs.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: cs.outlineVariant),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.groups_rounded,
                      size: 46,
                      color: cs.primary.withValues(alpha: 0.72),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'لا توجد ختمات جماعية بعد',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'أنشئ ختمة جديدة وشارك كودها عبر واتساب مع عائلتك وأصدقائك، أو انضم بكود دعوة جاهز بدون أي تسجيل دخول.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        height: 1.55,
                        color: cs.onSurface.withValues(alpha: 0.68),
                      ),
                    ),
                  ],
                ),
              )
            else
              for (final entry in _saved) ...[
                _SavedKhatmahCard(
                  entry: entry,
                  onTap: () => _openKhatmahByCode(entry.code),
                  onRemove: () async {
                    await _service.removeSavedKhatmah(entry.code);
                    if (mounted) await _loadSavedAndCheckClipboard();
                  },
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}

class _SavedKhatmahCard extends StatelessWidget {
  final SavedGroupKhatmahEntry entry;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _SavedKhatmahCard({
    required this.entry,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final unit = entry.partsCount == 60 ? 'حزب' : 'جزء';

    return Material(
      color: isDark ? const Color(0xFF101916) : cs.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: cs.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.groups_rounded,
                      color: cs.primary,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (entry.dedication.trim().isNotEmpty)
                          Text(
                            entry.dedication,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 11.5,
                              color: cs.onSurface.withValues(alpha: 0.65),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        entry.code,
                        style: TextStyle(
                          color: cs.primary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'إزالة من قائمتي',
                    visualDensity: VisualDensity.compact,
                    onPressed: onRemove,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 19,
                      color: cs.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${entry.completedCount} / ${entry.partsCount} $unit مكتمل',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface.withValues(alpha: 0.78),
                      ),
                    ),
                  ),
                  Text(
                    '${entry.progressPercent}%',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: cs.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Directionality(
                textDirection: TextDirection.ltr,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: entry.progress,
                    minHeight: 6,
                    backgroundColor: cs.primaryContainer.withValues(alpha: 0.45),
                    valueColor: AlwaysStoppedAnimation(cs.primary),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SplitOptionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _SplitOptionTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: selected ? cs.primaryContainer : cs.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected ? cs.primary : cs.outlineVariant,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: Column(
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: selected ? cs.primary : cs.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: cs.onSurface.withValues(alpha: 0.65),
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
