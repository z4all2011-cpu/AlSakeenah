import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../data/adhkar_data.dart';
import '../providers/library_provider.dart';
import '../services/storage_service.dart';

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
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _AdhkarFontButton(
                  label: 'A-',
                  enabled: library.canDecreaseAdhkarFontSize,
                  onTap: () => library.setAdhkarFontSize(
                    (fontSize - 1.5).clamp(
                      StorageService.minAdhkarFontSize,
                      StorageService.maxAdhkarFontSize,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                _AdhkarFontButton(
                  label: 'A+',
                  enabled: library.canIncreaseAdhkarFontSize,
                  onTap: () => library.setAdhkarFontSize(
                    (fontSize + 1.5).clamp(
                      StorageService.minAdhkarFontSize,
                      StorageService.maxAdhkarFontSize,
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'إعادة ضبط العدّادات',
            onPressed: _confirmResetCurrentTab,
            icon: const Icon(Icons.refresh_rounded, size: 21),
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
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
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
                      colorScheme.onSurface.withValues(alpha: 0.72),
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

            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildAdhkarListTab(
                    AdhkarCategory.morning,
                    AdhkarData.morningAdhkar,
                    fontSize,
                  ),
                  _buildAdhkarListTab(
                    AdhkarCategory.evening,
                    AdhkarData.eveningAdhkar,
                    fontSize,
                  ),
                  _buildAdhkarListTab(
                    AdhkarCategory.afterPrayer,
                    AdhkarData.afterPrayerAdhkar,
                    fontSize,
                  ),
                  _buildTasbihTab(fontSize),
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
                onTap: () => _incrementDhikr(item),
                onReset: () => _resetSingleDhikr(item),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTasbihTab(double fontSize) {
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
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF0A110E)
                  : colorScheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: colorScheme.primary.withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              children: [
                Text(
                  preset.text,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.amiri(
                    fontSize: (fontSize + 4).clamp(20.0, 34.0),
                    fontWeight: FontWeight.w700,
                    height: 1.75,
                    color: colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  preset.virtue,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurface.withValues(alpha: 0.65),
                    height: 1.45,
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
  final VoidCallback onTap;
  final VoidCallback onReset;

  const _DhikrCard({
    required this.item,
    required this.doneCount,
    required this.fontSize,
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

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        color: isCompleted
            ? colorScheme.primaryContainer.withValues(
                alpha: isDark ? 0.28 : 0.45,
              )
            : colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isCompleted
              ? colorScheme.primary.withValues(alpha: 0.5)
              : colorScheme.outlineVariant,
          width: isCompleted ? 1.3 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: isCompleted ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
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
                            size: 16,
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
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: isCompleted
                                    ? colorScheme.primary
                                    : colorScheme.onSurface,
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
                          size: 17,
                          color: colorScheme.onSurface.withValues(alpha: 0.58),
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

                const SizedBox(height: 10),

                // Dhikr Arabic Text
                Text(
                  item.text,
                  textAlign: TextAlign.justify,
                  textDirection: TextDirection.rtl,
                  style: GoogleFonts.amiri(
                    fontSize: fontSize,
                    height: 1.9,
                    color: isCompleted
                        ? colorScheme.onSurface.withValues(alpha: 0.65)
                        : colorScheme.onSurface,
                  ),
                ),

                const SizedBox(height: 10),

                // Virtue & Source Note
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest.withValues(
                      alpha: isDark ? 0.5 : 0.65,
                    ),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text(
                    item.virtue,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurface.withValues(alpha: 0.72),
                      height: 1.45,
                      fontSize: 11.5,
                    ),
                  ),
                ),

                if (item.targetCount > 1) ...[
                  const SizedBox(height: 8),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 4,
                        backgroundColor: colorScheme.primaryContainer
                            .withValues(alpha: 0.45),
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
