import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import '../data/juz_mapping.dart';
import '../data/surahs_data.dart';
import '../models/group_khatmah.dart';
import '../models/khatmah_plan.dart';
import '../services/group_khatmah_service.dart';
import '../services/share_service.dart';
import 'mushaf_screen.dart';

/// شاشة تفاصيل «الختمة الجماعية»:
/// - بطاقة زمردية عليا بالعنوان والإهداء وكود الدعوة وشريط التقدم الحي.
/// - مفتاح الحالات + شبكة 3 أعمدة RTL لبطاقات الأجزاء/الأحزاب.
/// - حجز فوري مع معالجة تضارب 409، لوحة إدارة الجزء، وفتح المصحف أوفلاين على بداية الجزء.
/// - عند الاكتمال 100%: نافذة دعاء ختم القرآن الكريم ومشاركة بطاقة إتمام الختمة كصورة PNG.
class GroupKhatmahDetailScreen extends StatefulWidget {
  final String code;
  final GroupKhatmah? initialKhatmah;
  final GroupKhatmahService? service;

  const GroupKhatmahDetailScreen({
    super.key,
    required this.code,
    this.initialKhatmah,
    this.service,
  });

  static Future<void> open(
    BuildContext context, {
    required String code,
    GroupKhatmah? initialKhatmah,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GroupKhatmahDetailScreen(
          code: code.trim().toUpperCase(),
          initialKhatmah: initialKhatmah,
        ),
      ),
    );
  }

  @override
  State<GroupKhatmahDetailScreen> createState() =>
      _GroupKhatmahDetailScreenState();
}

class _GroupKhatmahDetailScreenState extends State<GroupKhatmahDetailScreen> {
  late final GroupKhatmahService _service;
  GroupKhatmah? _khatmah;
  bool _isLoading = true;
  bool _isRefreshing = false;
  bool _isOfflineSnapshot = false;
  String? _error;
  bool _celebrationShownOnce = false;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? GroupKhatmahService();
    _khatmah = widget.initialKhatmah;
    if (_khatmah != null) {
      _isLoading = false;
      _celebrationShownOnce = _khatmah!.isCompleted;
    }
    _loadData();
  }

  Future<void> _loadData({bool userInitiated = false}) async {
    if (!userInitiated && _khatmah == null) {
      final cached = await _service.getCachedKhatmah(widget.code);
      if (mounted && cached != null) {
        setState(() {
          _khatmah = cached;
          _isLoading = false;
          _isOfflineSnapshot = true;
          _celebrationShownOnce = cached.isCompleted;
        });
      }
    }

    if (mounted) {
      setState(() {
        if (_khatmah == null) _isLoading = true;
        _isRefreshing = true;
        _error = null;
      });
    }

    try {
      final fresh = await _service.fetchKhatmah(widget.code);
      if (!mounted) return;
      final justCompleted = !_celebrationShownOnce && fresh.isCompleted;
      setState(() {
        _khatmah = fresh;
        _isLoading = false;
        _isRefreshing = false;
        _isOfflineSnapshot = false;
        _error = null;
      });
      if (justCompleted) {
        _celebrationShownOnce = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _showCompletionDuaSheet(fresh);
        });
      }
    } on GroupKhatmahException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isRefreshing = false;
        if (_khatmah != null) {
          _isOfflineSnapshot = true;
        } else {
          _error = e.message;
        }
      });
      if (userInitiated && _khatmah != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  void _openPartInMushaf(GroupKhatmah khatmah, int partNumber) {
    final start = JuzMapping.startForPart(
      partNumber: partNumber,
      partsCount: khatmah.partsCount,
    );
    final surahStartPage = KhatmahPlan.surahStartPages[start.surahNumber - 1];
    final approxPageIndex = (start.mushafPage - surahStartPage).clamp(0, 100);
    MushafScreen.open(
      context,
      initialSurahNumber: start.surahNumber,
      initialPageIndex: approxPageIndex,
      initialSelectedAyah: start.ayahNumber,
    );
  }

  Future<String?> _ensureReaderName() async {
    final saved = await _service.getSavedReaderName();
    if (saved.trim().isNotEmpty) return saved.trim();
    if (!mounted) return null;

    final controller = TextEditingController();
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('اسمك للمشاركة في الختمة'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 36,
          textInputAction: TextInputAction.done,
          onSubmitted: (v) {
            if (v.trim().isNotEmpty) Navigator.pop(ctx, v.trim());
          },
          decoration: const InputDecoration(
            hintText: 'مثال: أحمد / أم محمد / فاعل خير',
            prefixIcon: Icon(Icons.person_outline_rounded),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.isNotEmpty) Navigator.pop(ctx, text);
            },
            child: const Text('حجز الجزء'),
          ),
        ],
      ),
    );
    controller.dispose();
    return chosen;
  }

  Future<void> _onTapPart(GroupKhatmah khatmah, GroupKhatmahPart part) async {
    if (part.status == GroupPartStatus.available) {
      final readerName = await _ensureReaderName();
      if (readerName == null || readerName.isEmpty || !mounted) return;
      await _claimPart(khatmah, part.partNumber, readerName);
      return;
    }

    if (part.isMine || khatmah.isCreator) {
      await _showPartActionsSheet(khatmah, part);
      return;
    }

    final unit = JuzMapping.fullUnitLabel(
      partNumber: part.partNumber,
      partsCount: khatmah.partsCount,
    );
    final holder = part.readerName ?? 'أحد المشاركين';
    final msg = part.status == GroupPartStatus.completed
        ? '$unit مكتمل بواسطة $holder • تقبّل الله منه'
        : '$unit قيد القراءة حالياً بواسطة $holder';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _claimPart(
    GroupKhatmah khatmah,
    int partNumber,
    String readerName,
  ) async {
    setState(() => _isRefreshing = true);
    try {
      final updated = await _service.claimPart(
        code: khatmah.code,
        partNumber: partNumber,
        readerName: readerName,
      );
      if (!mounted) return;
      setState(() {
        _khatmah = updated;
        _isRefreshing = false;
        _isOfflineSnapshot = false;
      });
      final unit = JuzMapping.fullUnitLabel(
        partNumber: partNumber,
        partsCount: updated.partsCount,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم حجز $unit لك بنجاح. يمكنك فتحه الآن في المصحف.'),
        ),
      );
    } on GroupKhatmahException catch (e) {
      if (!mounted) return;
      setState(() => _isRefreshing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
      if (e.isConflict) {
        await _loadData(userInitiated: false);
      }
    }
  }

  Future<void> _completePart(GroupKhatmah khatmah, int partNumber) async {
    setState(() => _isRefreshing = true);
    try {
      final updated = await _service.completePart(
        code: khatmah.code,
        partNumber: partNumber,
      );
      if (!mounted) return;
      final justCompleted = !_celebrationShownOnce && updated.isCompleted;
      setState(() {
        _khatmah = updated;
        _isRefreshing = false;
        _isOfflineSnapshot = false;
      });
      final unit = JuzMapping.fullUnitLabel(
        partNumber: partNumber,
        partsCount: updated.partsCount,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تقبّل الله قراءتك! تم إتمام $unit ✓')),
      );
      if (justCompleted) {
        _celebrationShownOnce = true;
        _showCompletionDuaSheet(updated);
      }
    } on GroupKhatmahException catch (e) {
      if (!mounted) return;
      setState(() => _isRefreshing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _releasePart(GroupKhatmah khatmah, int partNumber) async {
    setState(() => _isRefreshing = true);
    try {
      final updated = await _service.releasePart(
        code: khatmah.code,
        partNumber: partNumber,
      );
      if (!mounted) return;
      setState(() {
        _khatmah = updated;
        _isRefreshing = false;
        _isOfflineSnapshot = false;
      });
      final unit = JuzMapping.fullUnitLabel(
        partNumber: partNumber,
        partsCount: updated.partsCount,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم إلغاء حجز $unit وإعادته للمتاح.')),
      );
    } on GroupKhatmahException catch (e) {
      if (!mounted) return;
      setState(() => _isRefreshing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _showPartActionsSheet(
    GroupKhatmah khatmah,
    GroupKhatmahPart part,
  ) async {
    final unit = JuzMapping.fullUnitLabel(
      partNumber: part.partNumber,
      partsCount: khatmah.partsCount,
    );
    final start = JuzMapping.startForPart(
      partNumber: part.partNumber,
      partsCount: khatmah.partsCount,
    );
    final surahName = SurahsData.findByNumber(start.surahNumber).fullName;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final cs = theme.colorScheme;
        return Container(
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: cs.outlineVariant)),
          ),
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
          child: SafeArea(
            top: false,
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
                  unit,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'يبدأ من $surahName • آية ${start.ayahNumber} (ص ${start.mushafPage})'
                  '${part.readerName != null ? ' • القارئ: ${part.readerName}' : ''}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurface.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _openPartInMushaf(khatmah, part.partNumber);
                  },
                  icon: const Icon(Icons.menu_book_rounded, size: 19),
                  label: Text('فتح $unit في المصحف (أوفلاين)'),
                ),
                if (part.status == GroupPartStatus.reading) ...[
                  const SizedBox(height: 8),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _completePart(khatmah, part.partNumber);
                    },
                    icon: const Icon(Icons.check_circle_outline_rounded, size: 19),
                    label: const Text('أتممت القراءة ✓'),
                  ),
                ],
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFD9534F),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _releasePart(khatmah, part.partNumber);
                  },
                  icon: const Icon(Icons.undo_rounded, size: 18),
                  label: Text(
                    part.isMine
                        ? 'إلغاء الحجز وإعادته للمتاح'
                        : 'تحرير الجزء وإعادته للمتاح (صلاحية المنشئ)',
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showCompletionDuaSheet(GroupKhatmah khatmah) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _KhatmahCompletionDuaSheet(khatmah: khatmah),
    );
  }

  void _copyCode(String code) {
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Text('تم نسخ كود الدعوة: $code'),
      ),
    );
  }

  void _shareInvite(GroupKhatmah khatmah) {
    ShareService.shareText(
      context,
      text: GroupKhatmahService.buildWhatsAppInviteMessage(khatmah),
      subject: 'دعوة لختمة جماعية — ${khatmah.title}',
      chooserTitle: 'مشاركة دعوة الختمة الجماعية',
      fallbackCopiedMessage: 'تم نسخ رسالة دعوة الختمة إلى الحافظة',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final khatmah = _khatmah;
    final activePart = khatmah?.activeReadingPartForMe;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الختمة الجماعية'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: _isRefreshing ? null : () => _loadData(userInitiated: true),
            icon: _isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
          if (khatmah != null)
            IconButton(
              tooltip: 'مشاركة الدعوة عبر واتساب',
              onPressed: () => _shareInvite(khatmah),
              icon: const Icon(Icons.share_rounded),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : khatmah == null
                ? _ErrorView(
                    message: _error ?? 'تعذّر تحميل بيانات الختمة.',
                    onRetry: () => _loadData(userInitiated: true),
                  )
                : Stack(
                    children: [
                      RefreshIndicator(
                        onRefresh: () => _loadData(userInitiated: true),
                        child: CustomScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          slivers: [
                            if (_isOfflineSnapshot)
                              SliverToBoxAdapter(
                                child: Container(
                                  margin: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: cs.secondaryContainer.withValues(
                                      alpha: isDark ? 0.25 : 0.45,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.cloud_off_rounded,
                                        size: 16,
                                        color: cs.secondary,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'عرض آخر نسخة محفوظة أوفلاين • اسحب للتحديث عند عودة الإنترنت',
                                          style: theme.textTheme.bodySmall?.copyWith(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                            // Hero Emerald Card
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                                child: _KhatmahHeroCard(
                                  khatmah: khatmah,
                                  onCopyCode: () => _copyCode(khatmah.code),
                                  onShareInvite: () => _shareInvite(khatmah),
                                ),
                              ),
                            ),

                            // Legend Row
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                                child: Wrap(
                                  spacing: 12,
                                  runSpacing: 6,
                                  alignment: WrapAlignment.center,
                                  children: [
                                    _LegendDot(
                                      color: cs.primary,
                                      label: 'مكتمل (${khatmah.completedCount})',
                                    ),
                                    const _LegendDot(
                                      color: Color(0xFFD9B66B),
                                      label: 'قيد القراءة',
                                    ),
                                    _LegendDot(
                                      color: cs.outline,
                                      label: 'متاح (${khatmah.availableCount})',
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            // 3-Column RTL Grid of Parts
                            SliverPadding(
                              padding: EdgeInsets.fromLTRB(
                                14,
                                0,
                                14,
                                (activePart != null || khatmah.isCompleted) ? 92 : 24,
                              ),
                              sliver: SliverGrid(
                                delegate: SliverChildBuilderDelegate(
                                  (context, index) {
                                    final part = khatmah.parts[index];
                                    return _PartGridCard(
                                      part: part,
                                      partsCount: khatmah.partsCount,
                                      onTap: () => _onTapPart(khatmah, part),
                                    );
                                  },
                                  childCount: khatmah.parts.length,
                                ),
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  crossAxisSpacing: 8,
                                  mainAxisSpacing: 8,
                                  childAspectRatio: 0.96,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Sticky Bottom Bar: Active reading part OR 100% Completion Dua
                      if (khatmah.isCompleted)
                        Positioned(
                          left: 14,
                          right: 14,
                          bottom: 12,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFD9B66B),
                              foregroundColor: const Color(0xFF0A2A1B),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: () => _showCompletionDuaSheet(khatmah),
                            icon: const Icon(Icons.auto_awesome_rounded, size: 20),
                            label: const Text(
                              'اكتملت الختمة! دعاء الختم وبطاقة المشاركة',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        )
                      else if (activePart != null)
                        Positioned(
                          left: 14,
                          right: 14,
                          bottom: 12,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF0F5132),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: () =>
                                _openPartInMushaf(khatmah, activePart.partNumber),
                            icon: const Icon(Icons.menu_book_rounded, size: 20),
                            label: Text(
                              'افتح ${JuzMapping.fullUnitLabel(partNumber: activePart.partNumber, partsCount: khatmah.partsCount)} في المصحف',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                    ],
                  ),
      ),
    );
  }
}

class _KhatmahHeroCard extends StatelessWidget {
  final GroupKhatmah khatmah;
  final VoidCallback onCopyCode;
  final VoidCallback onShareInvite;

  const _KhatmahHeroCard({
    required this.khatmah,
    required this.onCopyCode,
    required this.onShareInvite,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: isDark
              ? const [Color(0xFF0C2E1E), Color(0xFF071A11)]
              : const [Color(0xFF115E3A), Color(0xFF0A3923)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFFD9B66B).withValues(alpha: 0.5),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            khatmah.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              height: 1.3,
            ),
          ),
          if (khatmah.dedication.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              khatmah.dedication,
              style: const TextStyle(
                color: Color(0xFFF3DCA0),
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 12),

          // Invite Code Pill + Copy / Share
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: onCopyCode,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFFD9B66B).withValues(alpha: 0.55),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'كود الدعوة: ',
                        style: TextStyle(
                          color: Color(0xFFD2E5DA),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          khatmah.code,
                          style: const TextStyle(
                            color: Color(0xFFF3DCA0),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.copy_rounded,
                        size: 14,
                        color: Color(0xFFD9B66B),
                      ),
                    ],
                  ),
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: onShareInvite,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9B66B),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.share_rounded,
                        size: 14,
                        color: Color(0xFF0A2A1B),
                      ),
                      SizedBox(width: 5),
                      Text(
                        'مشاركة الدعوة',
                        style: TextStyle(
                          color: Color(0xFF0A2A1B),
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Progress Summary & Bar
          Row(
            children: [
              Expanded(
                child: Text(
                  '${khatmah.completedCount} / ${khatmah.partsCount} ${khatmah.unitSingular} مكتمل',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${khatmah.progressPercent}%',
                style: const TextStyle(
                  color: Color(0xFFF3DCA0),
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Directionality(
            textDirection: TextDirection.ltr,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: khatmah.progress,
                minHeight: 7,
                backgroundColor: Colors.white.withValues(alpha: 0.16),
                valueColor: const AlwaysStoppedAnimation(Color(0xFFD9B66B)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
      ],
    );
  }
}

class _PartGridCard extends StatelessWidget {
  final GroupKhatmahPart part;
  final int partsCount;
  final VoidCallback onTap;

  const _PartGridCard({
    required this.part,
    required this.partsCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final Color bgColor;
    final Color borderColor;
    final Color accentColor;
    final IconData statusIcon;
    final String statusLabel;

    switch (part.status) {
      case GroupPartStatus.completed:
        bgColor = cs.primaryContainer.withValues(alpha: isDark ? 0.42 : 0.72);
        borderColor = cs.primary;
        accentColor = cs.primary;
        statusIcon = Icons.check_circle_rounded;
        statusLabel = part.readerName ?? 'مكتمل';
        break;
      case GroupPartStatus.reading:
        bgColor = const Color(0xFFD9B66B).withValues(alpha: isDark ? 0.16 : 0.22);
        borderColor = const Color(0xFFD9B66B);
        accentColor = isDark ? const Color(0xFFF3DCA0) : const Color(0xFF8A6518);
        statusIcon = Icons.menu_book_rounded;
        statusLabel = part.readerName ?? 'قيد القراءة';
        break;
      case GroupPartStatus.available:
        bgColor = isDark ? const Color(0xFF101916) : cs.surface;
        borderColor = cs.outlineVariant;
        accentColor = cs.onSurface.withValues(alpha: 0.62);
        statusIcon = Icons.add_circle_outline_rounded;
        statusLabel = 'متاح للحجز';
        break;
    }

    final title = JuzMapping.shortUnitLabel(
      partNumber: part.partNumber,
      partsCount: partsCount,
    );

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(15),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: borderColor,
              width: part.isMine ? 1.7 : 1.0,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(statusIcon, size: 16, color: accentColor),
                  if (part.isMine) ...[
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: cs.primary,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'لك',
                        style: TextStyle(
                          color: cs.onPrimary,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 5),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                statusLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: accentColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 48, color: cs.outline),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }
}

/// نافذة دعاء ختم القرآن الكريم ومشاركة بطاقة إتمام الختمة كصورة PNG.
class _KhatmahCompletionDuaSheet extends StatefulWidget {
  final GroupKhatmah khatmah;

  const _KhatmahCompletionDuaSheet({required this.khatmah});

  @override
  State<_KhatmahCompletionDuaSheet> createState() =>
      _KhatmahCompletionDuaSheetState();
}

class _KhatmahCompletionDuaSheetState extends State<_KhatmahCompletionDuaSheet> {
  final GlobalKey _cardKey = GlobalKey();
  bool _isSharing = false;

  static const String _khatmahDua =
      'اللَّهُمَّ ارْحَمْنَا بِالقُرْآنِ وَاجْعَلْهُ لَنَا إِمَاماً وَنُوراً وَهُدًى وَرَحْمَةً، '
      'اللَّهُمَّ ذَكِّرْنَا مِنْهُ مَا نُسِّينَا وَعَلِّمْنَا مِنْهُ مَا جَهِلْنَا، '
      'وَارْزُقْنَا تِلَاوَتَهُ آنَاءَ اللَّيْلِ وَأَطْرَافَ النَّهَارِ، '
      'وَاجْعَلْهُ لَنَا حُجَّةً يَا رَبَّ العَالَمِينَ. '
      'اللَّهُمَّ تَقَبَّلْ مِنَّا هَذِهِ الخَتْمَةَ المُبَارَكَةَ وَاجْعَلْ ثَوَابَهَا فِي مِيزَانِ حَسَنَاتِنَا وَمَنْ أُهْدِيَتْ إِلَيْهِ.';

  Future<void> _shareCompletionCard() async {
    if (_isSharing) return;
    setState(() => _isSharing = true);
    try {
      final boundary = _cardKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null || !mounted) return;
      final bytes = byteData.buffer.asUint8List();
      await ShareService.shareImage(
        context,
        bytes: bytes,
        fileName: 'alsakeenah_khatmah_${widget.khatmah.code}.png',
        caption: 'الحمد لله، أتممنا ختمة «${widget.khatmah.title}» عبر تطبيق السكينة 🤍',
        chooserTitle: 'مشاركة بطاقة إتمام الختمة',
      );
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final k = widget.khatmah;

    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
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

              // Capturable Emerald & Gold Completion Card
              RepaintBoundary(
                key: _cardKey,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [
                        Color(0xFF115E3A),
                        Color(0xFF0A3923),
                        Color(0xFF062014),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: const Color(0xFFD9B66B),
                      width: 1.8,
                    ),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.auto_awesome_rounded,
                        color: Color(0xFFD9B66B),
                        size: 32,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'الحمد لله الذي بنعمته تتم الصالحات',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFFF3DCA0),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'تم إتمام ختمة: ${k.title}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (k.dedication.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          k.dedication,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFD2E5DA),
                            fontSize: 13,
                            height: 1.5,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD9B66B).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: const Color(0xFFD9B66B).withValues(alpha: 0.6),
                          ),
                        ),
                        child: Text(
                          '${k.partsCount} / ${k.partsCount} ${k.unitSingular} مكتمل • 100%',
                          style: const TextStyle(
                            color: Color(0xFFF3DCA0),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'تطبيق السكينة • صدقة جارية عن روح المرحوم بإذن الله أمين محمد عمر الفرا',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFFA9C8B8),
                          fontSize: 10.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),
              Text(
                'دعاء ختم القرآن الكريم',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: cs.primary,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cs.primaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  _khatmahDua,
                  textAlign: TextAlign.justify,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    height: 1.8,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _isSharing ? null : _shareCompletionCard,
                icon: _isSharing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.image_outlined, size: 20),
                label: const Text(
                  'مشاركة بطاقة إتمام الختمة كصورة',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
