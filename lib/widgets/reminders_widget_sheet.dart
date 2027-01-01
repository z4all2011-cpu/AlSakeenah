import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/reminder_settings.dart';
import '../providers/library_provider.dart';
import '../services/reminder_service.dart';

/// نافذة هادئة لإدارة التذكيرات اللطيفة الأوفلاين (بصوت هادئ أو صامت)
/// وإضافة ويدجت «السكينة» إلى الشاشة الرئيسية للهاتف.
class RemindersWidgetSheet extends StatefulWidget {
  const RemindersWidgetSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const RemindersWidgetSheet(),
    );
  }

  @override
  State<RemindersWidgetSheet> createState() => _RemindersWidgetSheetState();
}

class _RemindersWidgetSheetState extends State<RemindersWidgetSheet> {
  bool _isTesting = false;
  bool _isPinningWidget = false;

  Future<void> _toggleReminder(
    LibraryProvider library,
    ReminderItemConfig item,
    bool enable,
  ) async {
    if (enable) {
      final granted = await ReminderService.ensureNotificationPermission();
      if (!mounted) return;
      if (!granted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'يرجى السماح بالإشعارات لتطبيق السكينة من إعدادات الهاتف لتفعيل التذكير.',
            ),
          ),
        );
        return;
      }
    }

    await library.updateReminderItem(item.copyWith(enabled: enable));
    if (!mounted) return;
    if (enable) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(
            'تم تفعيل تذكير «${item.title}» الساعة ${item.formattedTimeArabic}',
          ),
        ),
      );
    }
  }

  Future<void> _pickReminderTime(
    LibraryProvider library,
    ReminderItemConfig item,
  ) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: item.hour, minute: item.minute),
      helpText: 'اختر وقت ${item.title}',
      confirmText: 'حفظ',
      cancelText: 'إلغاء',
    );
    if (picked == null || !mounted) return;

    await library.updateReminderItem(
      item.copyWith(hour: picked.hour, minute: picked.minute),
    );
  }

  Future<void> _testNotification(bool useSound) async {
    if (_isTesting) return;
    setState(() => _isTesting = true);
    try {
      final granted = await ReminderService.ensureNotificationPermission();
      if (!mounted) return;
      if (!granted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'يرجى تفعيل إذن الإشعارات أولاً لتجربة الإشعار.',
            ),
          ),
        );
        return;
      }
      await ReminderService.sendTestNotification(useSound: useSound);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(
              useSound
                  ? 'تم إرسال إشعار تجريبي بصوت هادئ'
                  : 'تم إرسال إشعار تجريبي صامت',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isTesting = false);
    }
  }

  Future<void> _pinHomeWidget() async {
    if (_isPinningWidget) return;
    setState(() => _isPinningWidget = true);
    try {
      final result = await ReminderService.requestPinWidget();
      if (!mounted) return;
      if (result == WidgetPinResult.requested) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('أكّد إضافة ويدجت السكينة من نافذة النظام الآن'),
          ),
        );
      } else {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Text('إضافة ويدجت السكينة يدوياً'),
            content: const Text(
              'لإضافة الويدجت على جهازك:\n'
              '1. اضغط مطوّلاً على مساحة فارغة في الشاشة الرئيسية للهاتف.\n'
              '2. اختر «الويدجت» (Widgets).\n'
              '3. ابحث عن «السكينة — آية وذكر» واسحبه إلى الشاشة الرئيسية.',
              style: TextStyle(height: 1.6),
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('حسناً'),
              ),
            ],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isPinningWidget = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final library = context.watch<LibraryProvider>();
    final settings = library.reminderSettings;
    final prayerSettings = library.prayerSettings;

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.56,
      maxChildSize: 0.96,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF070C0A)
                : theme.scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                const SizedBox(height: 8),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colorScheme.onSurface.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),

                // Sheet Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 10, 8),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.notifications_active_outlined,
                          color: colorScheme.primary,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'التذكيرات اللطيفة وويدجت الشاشة',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'تعمل 100% أوفلاين بدون إنترنت واختيارية بالكامل',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurface
                                    .withValues(alpha: 0.62),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'إغلاق',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded, size: 21),
                      ),
                    ],
                  ),
                ),

                Divider(height: 1, color: colorScheme.outlineVariant),

                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                    children: [
                      // Ongoing Prayer Countdown & Hijri Notification Quick Toggle
                      Container(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                        decoration: BoxDecoration(
                          color: prayerSettings.ongoingPrayerNotificationEnabled
                              ? colorScheme.primaryContainer.withValues(
                                  alpha: isDark ? 0.32 : 0.52,
                                )
                              : colorScheme.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: prayerSettings.ongoingPrayerNotificationEnabled
                                ? colorScheme.primary.withValues(alpha: 0.55)
                                : colorScheme.outlineVariant,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.timer_outlined,
                              size: 20,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'شريط العدّ التنازلي للصلاة والتاريخ الهجري في الإشعارات',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  Text(
                                    'إشعار ثابت صامت بالصلاة القادمة بدون استهلاك بطارية',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurface
                                          .withValues(alpha: 0.65),
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch.adaptive(
                              value: prayerSettings
                                  .ongoingPrayerNotificationEnabled,
                              onChanged: (enable) async {
                                if (enable) {
                                  final granted = await ReminderService
                                      .ensureNotificationPermission();
                                  if (!mounted) return;
                                  if (!granted) {
                                    ScaffoldMessenger.of(this.context)
                                        .showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'يرجى السماح بإذن الإشعارات لإظهار شريط العدّ التنازلي للصلاة.',
                                        ),
                                      ),
                                    );
                                    return;
                                  }
                                }
                                await library.updatePrayerSettings(
                                  prayerSettings.copyWith(
                                    ongoingPrayerNotificationEnabled: enable,
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Sound vs Silent Mode Switcher + Test Button
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colorScheme.surface,
                          borderRadius: BorderRadius.circular(16),
                          border:
                              Border.all(color: colorScheme.outlineVariant),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'نمط تنبيه التذكيرات',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: _isTesting
                                      ? null
                                      : () =>
                                          _testNotification(settings.useSound),
                                  icon: const Icon(
                                    Icons.notifications_none_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('تجربة الإشعار'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: _SoundModeTile(
                                    icon: Icons.volume_up_rounded,
                                    label: 'صوت تنبيه هادئ',
                                    selected: settings.useSound,
                                    onTap: () =>
                                        library.setReminderSoundMode(true),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _SoundModeTile(
                                    icon: Icons.notifications_off_outlined,
                                    label: 'إشعار صامت',
                                    selected: !settings.useSound,
                                    onTap: () =>
                                        library.setReminderSoundMode(false),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),
                      Text(
                        'مواعيد التذكيرات اللطيفة',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),

                      // 5 Gentle Reminders
                      for (final item in settings.orderedItems) ...[
                        _ReminderCard(
                          item: item,
                          onToggle: (val) =>
                              _toggleReminder(library, item, val),
                          onEditTime: () => _pickReminderTime(library, item),
                        ),
                        const SizedBox(height: 8),
                      ],

                      const SizedBox(height: 10),

                      // Home Screen Widget Section
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                            colors: isDark
                                ? const [Color(0xFF0C2318), Color(0xFF081710)]
                                : const [Color(0xFF0F5132), Color(0xFF0A3822)],
                          ),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: const Color(0xFFD9B66B)
                                .withValues(alpha: 0.55),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.widgets_outlined,
                                  color: Color(0xFFD9B66B),
                                  size: 20,
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'ويدجت الشاشة الرئيسية (أوفلاين)',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Color(0xFFD9B66B),
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              '﴿ أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ ﴾',
                              style: TextStyle(
                                color: Color(0xFFF7FBF8),
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'يعرض آية قصيرة وتفسيرها المختصر أو ذكراً متجدداً على شاشة هاتفك مع زر تحديث فوري بدون استهلاك بطارية.',
                              style: TextStyle(
                                color: Color(0xFFD2E5DA),
                                fontSize: 12,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFD9B66B),
                                foregroundColor: const Color(0xFF0A2A1B),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 11),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed:
                                  _isPinningWidget ? null : _pinHomeWidget,
                              icon: const Icon(
                                Icons.add_to_home_screen_rounded,
                                size: 19,
                              ),
                              label: const Text(
                                'إضافة الويدجت للشاشة الرئيسية',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SoundModeTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SoundModeTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? colorScheme.primaryContainer
          : colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? colorScheme.primary
                  : colorScheme.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected
                    ? colorScheme.primary
                    : colorScheme.onSurface.withValues(alpha: 0.68),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? colorScheme.primary
                            : colorScheme.onSurface.withValues(alpha: 0.8),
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

class _ReminderCard extends StatelessWidget {
  final ReminderItemConfig item;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEditTime;

  const _ReminderCard({
    required this.item,
    required this.onToggle,
    required this.onEditTime,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: item.enabled
              ? colorScheme.primary.withValues(alpha: 0.45)
              : colorScheme.outlineVariant,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurface.withValues(alpha: 0.65),
                    fontSize: 11.5,
                  ),
                ),
                const SizedBox(height: 6),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onEditTime,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer.withValues(
                        alpha: 0.65,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 14,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          item.isFridayOnly
                              ? 'الجمعة • ${item.formattedTimeArabic}'
                              : item.formattedTimeArabic,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch.adaptive(
            value: item.enabled,
            onChanged: onToggle,
          ),
        ],
      ),
    );
  }
}
