import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/surahs_data.dart';
import '../models/khatmah_plan.dart';
import '../providers/library_provider.dart';
import '../screens/group_khatmah_list_screen.dart';
import 'reminders_widget_sheet.dart';
import 'surah_reader_sheet.dart';

/// نافذة إعداد ومتابعة «الختمة اليومية» (604 صفحات):
/// - اختيار المدة (15 / 30 / 60 يوماً أو عدد أيام مخصص).
/// - عرض التقدّم الكلي وورد اليوم والمتبقي، مع انتقال فوري للصفحة التالية في المصحف.
class KhatmahSheet extends StatefulWidget {
  const KhatmahSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const KhatmahSheet(),
    );
  }

  @override
  State<KhatmahSheet> createState() => _KhatmahSheetState();
}

class _KhatmahSheetState extends State<KhatmahSheet> {
  final TextEditingController _customDaysController = TextEditingController();
  int _selectedPresetDays = 30;
  bool _useCustomDays = false;

  @override
  void initState() {
    super.initState();
    final plan = context.read<LibraryProvider>().khatmahPlan;
    if (plan != null) {
      if (const [15, 30, 60].contains(plan.targetDays)) {
        _selectedPresetDays = plan.targetDays;
        _useCustomDays = false;
      } else {
        _useCustomDays = true;
        _customDaysController.text = plan.targetDays.toString();
      }
    }
  }

  @override
  void dispose() {
    _customDaysController.dispose();
    super.dispose();
  }

  int _resolveSelectedDays() {
    if (_useCustomDays) {
      final parsed = int.tryParse(_customDaysController.text.trim());
      if (parsed != null && parsed >= 1 && parsed <= 365) {
        return parsed;
      }
    }
    return _selectedPresetDays;
  }

  Future<void> _savePlan({bool resetToStart = false}) async {
    final days = _resolveSelectedDays();
    final library = context.read<LibraryProvider>();
    await library.startOrUpdateKhatmah(
      targetDays: days,
      initialPage: resetToStart ? 0 : null,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تم حفظ خطة الختمة ($days يوماً • ${(KhatmahPlan.totalMushafPages / days).round().clamp(1, 604)} صفحة يومياً)',
          ),
        ),
      );
    }
  }

  void _openNextReadingPage(BuildContext context, KhatmahPlan plan) {
    final nextPage = plan.nextPageToRead;
    final targetSurahNum = KhatmahPlan.surahNumberForPage(nextPage);
    final surahStartPage = KhatmahPlan.surahStartPages[targetSurahNum - 1];
    final approxPageIndex = (nextPage - surahStartPage).clamp(0, 100);

    Navigator.pop(context);
    SurahReaderSheet.show(
      context,
      initialTabIndex: 0,
      initialSurahNumber: targetSurahNum,
      initialPageIndex: approxPageIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final library = context.watch<LibraryProvider>();
    final plan = library.khatmahPlan;

    final previewDays = _resolveSelectedDays();
    final previewDailyPages =
        (KhatmahPlan.totalMushafPages / previewDays).round().clamp(1, 604);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: isDark
              ? colorScheme.surfaceContainerHighest
              : colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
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
                      color: colorScheme.onSurface.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        Icons.auto_stories_rounded,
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
                            'متابع الختمة اليومية',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'مرتبط تلقائياً بآخر صفحة تقرؤها في المصحف (604 صفحات)',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color:
                                  colorScheme.onSurface.withValues(alpha: 0.62),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'تذكير ورد الختمة',
                      onPressed: () => RemindersWidgetSheet.show(context),
                      icon: const Icon(
                        Icons.notifications_active_outlined,
                        size: 21,
                      ),
                    ),
                    IconButton(
                      tooltip: 'إغلاق',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),

                if (plan != null) ...[
                  const SizedBox(height: 16),
                  _ActiveKhatmahSummaryCard(
                    plan: plan,
                    onContinueReading: () => _openNextReadingPage(context, plan),
                  ),
                ],

                const SizedBox(height: 16),
                Text(
                  plan == null ? 'اختر مدة الختمة' : 'تعديل خطة الختمة',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),

                Row(
                  children: [
                    _DurationChip(
                      days: 15,
                      subtitle: '40 ص/يوم',
                      selected: !_useCustomDays && _selectedPresetDays == 15,
                      onTap: () => setState(() {
                        _useCustomDays = false;
                        _selectedPresetDays = 15;
                      }),
                    ),
                    const SizedBox(width: 6),
                    _DurationChip(
                      days: 30,
                      subtitle: '20 ص/يوم',
                      selected: !_useCustomDays && _selectedPresetDays == 30,
                      onTap: () => setState(() {
                        _useCustomDays = false;
                        _selectedPresetDays = 30;
                      }),
                    ),
                    const SizedBox(width: 6),
                    _DurationChip(
                      days: 60,
                      subtitle: '10 ص/يوم',
                      selected: !_useCustomDays && _selectedPresetDays == 60,
                      onTap: () => setState(() {
                        _useCustomDays = false;
                        _selectedPresetDays = 60;
                      }),
                    ),
                  ],
                ),

                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _customDaysController,
                        keyboardType: TextInputType.number,
                        onChanged: (val) {
                          setState(() {
                            _useCustomDays = val.trim().isNotEmpty;
                          });
                        },
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'أو أدخل عدداً مخصصاً للأيام (مثال: 45)',
                          prefixIcon: Icon(
                            Icons.calendar_today_outlined,
                            size: 18,
                            color: colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'الورد اليومي المقترح: $previewDailyPages صفحة في اليوم ($previewDays يوماً)',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => _savePlan(resetToStart: false),
                        icon: const Icon(Icons.check_rounded, size: 19),
                        label: Text(
                          plan == null ? 'بدء الختمة الآن' : 'تحديث الخطة',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    if (plan != null) ...[
                      const SizedBox(width: 8),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => _savePlan(resetToStart: true),
                        child: const Text('ختمة جديدة'),
                      ),
                    ],
                  ],
                ),

                if (plan != null) ...[
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () async {
                      await library.clearKhatmah();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('تم إيقاف متابعة الختمة الحالية'),
                          ),
                        );
                      }
                    },
                    child: const Text(
                      'إلغاء خطة الختمة الحالية',
                      style: TextStyle(color: Color(0xFFD9534F)),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    GroupKhatmahListScreen.open(context);
                  },
                  icon: const Icon(Icons.groups_rounded, size: 19),
                  label: const Text(
                    'الختمة الجماعية مع العائلة والأصدقاء',
                    style: TextStyle(fontWeight: FontWeight.w800),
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

class _ActiveKhatmahSummaryCard extends StatelessWidget {
  final KhatmahPlan plan;
  final VoidCallback onContinueReading;

  const _ActiveKhatmahSummaryCard({
    required this.plan,
    required this.onContinueReading,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final readToday = plan.pagesReadToday();
    final remainingToday = plan.remainingPagesToday();
    final nextPage = plan.nextPageToRead;
    final nextSurah =
        SurahsData.findByNumber(KhatmahPlan.surahNumberForPage(nextPage));

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(
          alpha: isDark ? 0.32 : 0.55,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.isCompleted
                          ? 'مبارك! أتممت الختمة المباركة'
                          : (remainingToday == 0
                              ? 'أتممت ورد اليوم ما شاء الله ✓'
                              : 'المتبقي لورد اليوم: $remainingToday صفحة'),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'قرأت اليوم: $readToday / ${plan.dailyTargetPages} صفحة • التقدّم الكلي: ${plan.currentPage} / 604 (${plan.overallPercent}%)',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurface.withValues(alpha: 0.78),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Directionality(
            textDirection: TextDirection.ltr,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: plan.overallProgress,
                minHeight: 7,
                backgroundColor: colorScheme.surface.withValues(alpha: 0.7),
                valueColor: AlwaysStoppedAnimation(colorScheme.primary),
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: onContinueReading,
            icon: const Icon(Icons.menu_book_rounded, size: 18),
            label: Text(
              'متابعة القراءة • ${nextSurah.fullName} (ص $nextPage)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _DurationChip extends StatelessWidget {
  final int days;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _DurationChip({
    required this.days,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Expanded(
      child: Material(
        color: selected ? colorScheme.primary : colorScheme.surface,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: selected
                    ? colorScheme.primary
                    : colorScheme.outlineVariant,
              ),
            ),
            child: Column(
              children: [
                Text(
                  '$days يوماً',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: selected
                        ? colorScheme.onPrimary
                        : colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 10.5,
                    color: selected
                        ? colorScheme.onPrimary.withValues(alpha: 0.85)
                        : colorScheme.onSurface.withValues(alpha: 0.6),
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
