import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../data/adhkar_data.dart';
import '../providers/library_provider.dart';
import '../services/storage_service.dart';
import '../widgets/reminders_widget_sheet.dart';

/// شاشة أذكار الصباح والمساء وبعد الصلاة والمسبحة الإلكترونية (100% أوفلاين):
/// - بطاقات تفاعلية هادئة مع اهتزاز خفيف وتقدّم بصري واضح.
/// - حفظ يومي تلقائي للتقدّم مربوط بتاريخ اليوم (YYYY-MM-DD) وتصفير تلقائي في اليوم التالي.
/// - تحكم في حجم الخط (A+ / A-) مع دعم كامل للوضع النهاري والليلي (OLED).
class AdhkarScreen extends StatefulWidget {
  final AdhkarCategory? initialCategory;

  const AdhkarScreen({super.key, this.initialCategory});

  static Future<void> open(
    BuildContext context, {
    AdhkarCategory? initialCategory,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdhkarScreen(initialCategory: initialCategory),
      ),
    );
  }

  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late Map<String, int> _progress;
  late int _tasbihTotal;
  int _selectedTasbihIdx = 0;
  bool _tasbihPressed = false;

  @override
  void initState() {
    super.initState();
    final initialCat = widget.initialCategory ??
        (DateTime.now().hour < 15
            ? AdhkarCategory.morning
            : AdhkarCategory.evening);

    _tabController = TabController(
      length: AdhkarCategory.values.length,
      vsync: this,
      initialIndex: initialCat.index,
    )..addListener(() {
        if (!_tabController.indexIsChanging && mounted) {
          setState(() {});
        }
      });

    final library = context.read<LibraryProvider>();
    _progress = Map<String, int>.from(library.getAdhkarProgressToday());
    _tasbihTotal = library.tasbihTotalCount;
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  AdhkarCategory get _currentCategory =>
      AdhkarCategory.values[_tabController.index];

  int _doneCount(String id) => _progress[id] ?? 0;

  void _incrementDhikr(DhikrItem item) {
    final current = _doneCount(item.id);
    if (current >= item.targetCount) return;

    final next = current + 1;
    if (next >= item.targetCount) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }

    setState(() {
      _progress[item.id] = next;
    });
    context.read<LibraryProvider>().saveAdhkarProgressToday(_progress);
  }

  void _resetSingleDhikr(DhikrItem item) {
    if (_doneCount(item.id) == 0) return;
    HapticFeedback.selectionClick();
    setState(() {
      _progress.remove(item.id);
    });
    context.read<LibraryProvider>().saveAdhkarProgressToday(_progress);
  }

  void _incrementTasbih(DhikrItem preset) {
    final current = _doneCount(preset.id);
    final next = current + 1;
    if (next % preset.targetCount == 0) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }

    setState(() {
      _progress[preset.id] = next;
      _tasbihTotal += 1;
    });

    final library = context.read<LibraryProvider>();
    library.saveAdhkarProgressToday(_progress);
    library.setTasbihTotalCount(_tasbihTotal);
  }

  void _resetCurrentTasbih(DhikrItem preset) {
    if (_doneCount(preset.id) == 0) return;
    HapticFeedback.selectionClick();
    setState(() {
      _progress.remove(preset.id);
    });
    context.read<LibraryProvider>().saveAdhkarProgressToday(_progress);
  }

  Future<void> _confirmResetCurrentTab() async {
    final category = _currentCategory;
    final items = AdhkarData.itemsForCategory(category);
    final hasAnyProgress = items.any((i) => _doneCount(i.id) > 0) ||
        (category == AdhkarCategory.tasbih && _tasbihTotal > 0);

    if (!hasAnyProgress) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('العدّادات مُصفّرة بالفعل في هذا القسم')),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('إعادة ضبط ${category.fullTitle}'),
        content: Text(
          category == AdhkarCategory.tasbih
              ? 'هل تريد تصفير عدّادات المسبحة لليوم والعدّاد التراكمي؟'
              : 'هل تريد تصفير جميع عدّادات ${category.fullTitle} للبدء من جديد؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('إعادة الضبط'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() {
      for (final item in items) {
        _progress.remove(item.id);
      }
      if (category == AdhkarCategory.tasbih) {
        _tasbihTotal = 0;
      }
    });

    final library = context.read<LibraryProvider>();
    await library.saveAdhkarProgressToday(_progress);
    if (category == AdhkarCategory.tasbih) {
      await library.setTasbihTotalCount(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final library = context.watch<LibraryProvider>();
    final fontSize = library.adhkarFontSize;
    final showDiacritics = library.showAdhkarDiacritics;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        title: Text(
          'الأذكار والمسبحة',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'تذكيرات الأذكار',
            onPressed: () => RemindersWidgetSheet.show(context),
            icon: const Icon(Icons.notifications_active_outlined, size: 21),
          ),
          IconButton(
            tooltip: 'إعادة ضبط العدّادات',
            onPressed: _confirmResetCurrentTab,
            icon: const Icon(Icons.refresh_rounded, size: 22),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // 4-Tab Pill Switcher
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
              child: Container(
                height: 42,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: TabBar(
                  controller: _tabController,
                  dividerColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.tab,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                  indicator: BoxDecoration(
                    color: colorScheme.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  labelColor: colorScheme.onPrimary,
                  unselectedLabelColor:
                      colorScheme.onSurface.withValues(alpha: 0.78),
                  labelStyle: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                  unselectedLabelStyle: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                  tabs: AdhkarCategory.values
                      .map(
                        (cat) => Tab(
                          child: Text(
                            cat.shortLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ),

            // Compact Readability Toolbar: Diacritics toggle + LTR A- / size / A+
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Row(
                  children: [
                    Material(
                      color: showDiacritics
                          ? colorScheme.primaryContainer
                          : colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(9),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(9),
                        onTap: library.toggleAdhkarDiacritics,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                showDiacritics
                                    ? Icons.text_fields_rounded
                                    : Icons.format_clear_rounded,
                                size: 15,
                                color: showDiacritics
                                    ? colorScheme.primary
                                    : colorScheme.onSurface
                                        .withValues(alpha: 0.75),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                showDiacritics ? 'التشكيل: ظاهر' : 'بدون تشكيل',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: showDiacritics
                                      ? colorScheme.primary
                                      : colorScheme.onSurface
                                          .withValues(alpha: 0.8),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _AdhkarFontButton(
                            label: 'A-',
                            enabled: library.canDecreaseAdhkarFontSize,
                            onTap: () => library.setAdhkarFontSize(
                              (fontSize - 2.0).clamp(
                                StorageService.minAdhkarFontSize,
                                StorageService.maxAdhkarFontSize,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text(
                              '${fontSize.round()}',
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colorScheme.primary,
                              ),
                            ),
                          ),
                          _AdhkarFontButton(
                            label: 'A+',
                            enabled: library.canIncreaseAdhkarFontSize,
                            onTap: () => library.setAdhkarFontSize(
                              (fontSize + 2.0).clamp(
                                StorageService.minAdhkarFontSize,
                                StorageService.maxAdhkarFontSize,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildAdhkarListTab(
                    AdhkarCategory.morning,
                    AdhkarData.morningAdhkar,
                    fontSize,
                    showDiacritics,
                  ),
                  _buildAdhkarListTab(
                    AdhkarCategory.evening,
                    AdhkarData.eveningAdhkar,
                    fontSize,
                    showDiacritics,
                  ),
                  _buildAdhkarListTab(
                    AdhkarCategory.afterPrayer,
                    AdhkarData.afterPrayerAdhkar,
                    fontSize,
                    showDiacritics,
                  ),
                  _buildTasbihTab(fontSize, showDiacritics),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdhkarListTab(
    AdhkarCategory category,
    List<DhikrItem> items,
    double fontSize,
    bool showDiacritics,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    var completedItems = 0;
    for (final item in items) {
      if (_doneCount(item.id) >= item.targetCount) {
        completedItems++;
      }
    }
    final fraction = items.isEmpty ? 0.0 : completedItems / items.length;
    final percent = (fraction * 100).round();
    final isAllDone = completedItems == items.length && items.isNotEmpty;

    return Column(
      children: [
        // Top Category Progress Summary Card
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
            decoration: BoxDecoration(
              color: isAllDone
                  ? colorScheme.primaryContainer.withValues(
                      alpha: isDark ? 0.45 : 0.75,
                    )
                  : colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isAllDone
                    ? colorScheme.primary.withValues(alpha: 0.5)
                    : colorScheme.outlineVariant,
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(
                      isAllDone ? Icons.check_circle_rounded : category.icon,
                      size: 19,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isAllDone
                            ? 'تقبّل الله منك! أتممت ${category.fullTitle}'
                            : category.fullTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: isAllDone
                              ? colorScheme.primary
                              : colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$completedItems / ${items.length} ($percent%)',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colorScheme.primary,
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
                      value: fraction,
                      minHeight: 6,
                      backgroundColor:
                          colorScheme.primaryContainer.withValues(alpha: 0.5),
                      valueColor: AlwaysStoppedAnimation(colorScheme.primary),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final item = items[index];
              final done = _doneCount(item.id);
              return _DhikrCard(
                item: item,
                doneCount: done,
                fontSize: fontSize,
                showDiacritics: showDiacritics,
                onTap: () => _incrementDhikr(item),
                onReset: () => _resetSingleDhikr(item),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTasbihTab(double fontSize, bool showDiacritics) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    const presets = AdhkarData.tasbihPresets;
    final preset = presets[_selectedTasbihIdx.clamp(0, presets.length - 1)];
    final currentCount = _doneCount(preset.id);
    final cycleTarget = preset.targetCount;
    final inCycleCount = currentCount % cycleTarget;
    final completedRounds = currentCount ~/ cycleTarget;
    final cycleProgress = (currentCount > 0 && inCycleCount == 0)
        ? 1.0
        : inCycleCount / cycleTarget;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
      child: Column(
        children: [
          // Horizontal Preset Selector Chips
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: presets.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final item = presets[idx];
                final isSelected = idx == _selectedTasbihIdx;
                return ChoiceChip(
                  label: Text(
                    item.title,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? colorScheme.onPrimary
                          : colorScheme.onSurface.withValues(alpha: 0.8),
                    ),
                  ),
                  selected: isSelected,
                  showCheckmark: false,
                  selectedColor: colorScheme.primary,
                  backgroundColor: colorScheme.surface,
                  side: BorderSide(
                    color: isSelected
                        ? colorScheme.primary
                        : colorScheme.outlineVariant,
                  ),
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedTasbihIdx = idx);
                  },
                );
              },
            ),
          ),

          const SizedBox(height: 14),

          // Active Tasbih Phrase Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF121B18)
                  : const Color(0xFFFFFFFF),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: colorScheme.primary.withValues(alpha: 0.38),
              ),
            ),
            child: Column(
              children: [
                Text(
                  showDiacritics
                      ? preset.text
                      : AdhkarData.stripDiacritics(preset.text),
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: GoogleFonts.tajawal(
                    fontSize: (fontSize + 3).clamp(20.0, 36.0),
                    fontWeight: FontWeight.w700,
                    height: 1.85,
                    color: isDark
                        ? const Color(0xFFF7F9F8)
                        : const Color(0xFF0F5132),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  preset.virtue,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontSize: 14,
                    color: isDark
                        ? const Color(0xFFD4E1DA)
                        : const Color(0xFF2B3D34),
                    height: 1.55,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          // Serene Circular Tap Counter
          GestureDetector(
            onTapDown: (_) => setState(() => _tasbihPressed = true),
            onTapCancel: () => setState(() => _tasbihPressed = false),
            onTapUp: (_) {
              setState(() => _tasbihPressed = false);
              _incrementTasbih(preset);
            },
            child: AnimatedScale(
              scale: _tasbihPressed ? 0.95 : 1.0,
              duration: const Duration(milliseconds: 90),
              child: SizedBox(
                width: 196,
                height: 196,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 196,
                      height: 196,
                      child: CircularProgressIndicator(
                        value: cycleProgress,
                        strokeWidth: 7,
                        backgroundColor: colorScheme.primaryContainer
                            .withValues(alpha: isDark ? 0.4 : 0.65),
                        valueColor: AlwaysStoppedAnimation(colorScheme.primary),
                      ),
                    ),
                    Container(
                      width: 170,
                      height: 170,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colorScheme.primaryContainer.withValues(
                          alpha: isDark ? 0.35 : 0.55,
                        ),
                        border: Border.all(
                          color: colorScheme.primary.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$currentCount',
                            style: theme.textTheme.displaySmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: colorScheme.primary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'اضغط للتسبيح',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colorScheme.onSurface
                                  .withValues(alpha: 0.65),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.surface.withValues(alpha: 0.8),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'الدورة: $cycleTarget',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.secondary,
                                fontWeight: FontWeight.w700,
                              ),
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

          const SizedBox(height: 20),

          // Stats & Reset Row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'الإجمالي التراكمي: $_tasbihTotal تسبيحة',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'الدورات المكتملة لهذا الذكر اليوم: $completedRounds',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.62),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: currentCount > 0
                      ? () => _resetCurrentTasbih(preset)
                      : null,
                  icon: const Icon(Icons.replay_rounded, size: 16),
                  label: const Text('تصفير'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DhikrCard extends StatelessWidget {
  final DhikrItem item;
  final int doneCount;
  final double fontSize;
  final bool showDiacritics;
  final VoidCallback onTap;
  final VoidCallback onReset;

  const _DhikrCard({
    required this.item,
    required this.doneCount,
    required this.fontSize,
    required this.showDiacritics,
    required this.onTap,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final remaining = (item.targetCount - doneCount).clamp(0, item.targetCount);
    final isCompleted = remaining == 0;
    final progress = (doneCount / item.targetCount).clamp(0.0, 1.0);

    // High-contrast, eye-friendly surfaces and crisp text in both Day & OLED Dark modes
    final Color cardBg = isDark
        ? (isCompleted ? const Color(0xFF10221A) : const Color(0xFF121B18))
        : (isCompleted ? const Color(0xFFF1F8F4) : const Color(0xFFFFFFFF));
    final Color bodyTextColor =
        isDark ? const Color(0xFFF7F9F8) : const Color(0xFF101916);
    final Color virtueBg =
        isDark ? const Color(0xFF182420) : const Color(0xFFF2F6F4);
    final Color virtueTextColor =
        isDark ? const Color(0xFFD6E3DC) : const Color(0xFF283A31);

    final displayText =
        showDiacritics ? item.text : AdhkarData.stripDiacritics(item.text);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isCompleted
              ? colorScheme.primary.withValues(alpha: isDark ? 0.72 : 0.6)
              : (isDark
                  ? const Color(0xFF263830)
                  : colorScheme.outlineVariant),
          width: isCompleted ? 1.5 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: isCompleted ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Row: Title + Remaining Counter Pill + Optional Reset
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Icon(
                            isCompleted
                                ? Icons.check_circle_rounded
                                : Icons.auto_awesome_rounded,
                            size: 17,
                            color: isCompleted
                                ? colorScheme.primary
                                : colorScheme.secondary,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: isCompleted
                                    ? colorScheme.primary
                                    : bodyTextColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (doneCount > 0) ...[
                      IconButton(
                        tooltip: 'تصفير الذكر',
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: onReset,
                        icon: Icon(
                          Icons.replay_rounded,
                          size: 18,
                          color: bodyTextColor.withValues(alpha: 0.7),
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isCompleted
                            ? colorScheme.primary
                            : colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        isCompleted
                            ? 'مكتمل ✓'
                            : 'المتبقي: $remaining / ${item.targetCount}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: isCompleted
                              ? colorScheme.onPrimary
                              : colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Dhikr Arabic Text (Crisp Tajawal w500, zero opacity fade, generous line height)
                Text(
                  displayText,
                  textAlign: TextAlign.start,
                  textDirection: TextDirection.rtl,
                  style: GoogleFonts.tajawal(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w500,
                    height: 1.95,
                    color: bodyTextColor,
                  ),
                ),

                const SizedBox(height: 12),

                // Virtue & Source Note (Readable 14sp + high contrast)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: virtueBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    item.virtue,
                    textAlign: TextAlign.start,
                    textDirection: TextDirection.rtl,
                    style: GoogleFonts.tajawal(
                      fontSize: 14.0,
                      fontWeight: FontWeight.w500,
                      height: 1.55,
                      color: virtueTextColor,
                    ),
                  ),
                ),

                if (item.targetCount > 1) ...[
                  const SizedBox(height: 10),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 5,
                        backgroundColor: colorScheme.primaryContainer
                            .withValues(alpha: 0.5),
                        valueColor: AlwaysStoppedAnimation(colorScheme.primary),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AdhkarFontButton extends StatelessWidget {
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  const _AdhkarFontButton({
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: enabled
          ? colorScheme.primaryContainer
          : colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Text(
            label,
            textDirection: TextDirection.ltr,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: enabled
                      ? colorScheme.primary
                      : colorScheme.onSurface.withValues(alpha: 0.3),
                ),
          ),
        ),
      ),
    );
  }
}
