import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/prayer_settings.dart';
import '../providers/library_provider.dart';
import '../services/prayer_times_service.dart';
import '../services/reminder_service.dart';
import '../utils/hijri_date.dart';
import '../widgets/reminders_widget_sheet.dart';

/// شاشة مواقيت الصلاة والأذان (100% أوفلاين بالحساب الفلكي المحلي):
/// - اختيار المدينة من قاعدة بيانات مدمجة + طريقة الحساب + مذهب العصر.
/// - تفعيل/إيقاف تنبيه الأذان لكل صلاة مع اختيار صوت هادئ أو صامت.
class PrayerTimesScreen extends StatefulWidget {
  const PrayerTimesScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const PrayerTimesScreen()),
    );
  }

  @override
  State<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends State<PrayerTimesScreen> {
  Timer? _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _togglePrayerAlert(
    LibraryProvider library,
    PrayerType type,
    bool enable,
  ) async {
    if (enable) {
      final granted = await ReminderService.ensureNotificationPermission();
      if (!mounted) return;
      if (!granted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'يرجى السماح بإذن الإشعارات لتفعيل تنبيهات مواقيت الصلاة.',
            ),
          ),
        );
        return;
      }
    }

    final current = library.prayerSettings;
    final updatedMap = Map<String, bool>.from(current.prayerAlertsEnabled);
    updatedMap[type.id] = enable;
    await library.updatePrayerSettings(
      current.copyWith(prayerAlertsEnabled: updatedMap),
    );
  }

  Future<void> _toggleOngoingNotification(
    LibraryProvider library,
    bool enable,
  ) async {
    if (enable) {
      final granted = await ReminderService.ensureNotificationPermission();
      if (!mounted) return;
      if (!granted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'يرجى السماح بإذن الإشعارات لإظهار شريط العدّ التنازلي للصلاة والتاريخ الهجري.',
            ),
          ),
        );
        return;
      }
    }

    await library.updatePrayerSettings(
      library.prayerSettings.copyWith(
        ongoingPrayerNotificationEnabled: enable,
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Text(
          enable
              ? 'تم تفعيل شريط العدّ التنازلي للصلاة والتاريخ الهجري في الإشعارات'
              : 'تم إيقاف شريط العدّ التنازلي للصلاة من الإشعارات',
        ),
      ),
    );
  }

  Future<void> _showCityPicker(
    BuildContext context,
    LibraryProvider library,
  ) async {
    final selected = await showModalBottomSheet<PrayerCity>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CityPickerSheet(
        currentCityId: library.prayerSettings.city.id,
      ),
    );
    if (selected == null || !mounted) return;
    await library.updatePrayerSettings(
      library.prayerSettings.copyWith(
        city: selected,
        method: selected.recommendedMethod,
      ),
    );
  }

  Future<void> _showMethodPicker(
    BuildContext context,
    LibraryProvider library,
  ) async {
    final current = library.prayerSettings;
    final picked = await showModalBottomSheet<PrayerCalculationMethod>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final cs = theme.colorScheme;
        return Container(
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'طريقة حساب المواقيت',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                for (final m in PrayerCalculationMethod.values)
                  ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    title: Text(
                      m.arabicName,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: m == current.method
                            ? FontWeight.w800
                            : FontWeight.w500,
                        color: m == current.method ? cs.primary : null,
                      ),
                    ),
                    trailing: m == current.method
                        ? Icon(Icons.check_circle_rounded, color: cs.primary)
                        : null,
                    onTap: () => Navigator.pop(ctx, m),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (picked == null || !mounted) return;
    await library.updatePrayerSettings(current.copyWith(method: picked));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final library = context.watch<LibraryProvider>();
    final settings = library.prayerSettings;

    final today = PrayerTimesService.calculateForDate(_now, settings);
    final nextSnap = PrayerTimesService.resolveNextPrayer(settings, now: _now);
    final hijriDate = HijriDate.fromGregorian(
      _now,
      dayOffset: settings.hijriDayOffset,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('مواقيت الصلاة والأذان'),
        actions: [
          IconButton(
            tooltip: 'التذكيرات والويدجت',
            onPressed: () => RemindersWidgetSheet.show(context),
            icon: const Icon(Icons.notifications_active_outlined),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            // Hero Emerald Countdown Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: isDark
                      ? const [Color(0xFF0C2A1C), Color(0xFF071A11)]
                      : const [Color(0xFF0F5132), Color(0xFF0A3923)],
                ),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: const Color(0xFFD9B66B).withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _showCityPicker(context, library),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  color: Color(0xFFD9B66B),
                                  size: 15,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    settings.city.displayLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 3),
                                const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: Color(0xFFD9B66B),
                                  size: 16,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD9B66B).withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFFD9B66B).withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          hijriDate.formattedArabic,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFF3DCA0),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'الصلاة القادمة: ${nextSnap.nextPrayer.fullArabicTitle}',
                    style: const TextStyle(
                      color: Color(0xFFD9B66B),
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        'متبقي ${nextSnap.formattedCountdown}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 24,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        PrayerTimesService.formatTimeArabic(nextSnap.nextTime),
                        style: const TextStyle(
                          color: Color(0xFFD2E5DA),
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Optional Ongoing Prayer Countdown & Hijri Notification Toggle Card
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: settings.ongoingPrayerNotificationEnabled
                    ? colorScheme.primaryContainer.withValues(
                        alpha: isDark ? 0.35 : 0.55,
                      )
                    : colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: settings.ongoingPrayerNotificationEnabled
                      ? colorScheme.primary.withValues(alpha: 0.6)
                      : colorScheme.outlineVariant,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.timer_outlined,
                      size: 20,
                      color: colorScheme.primary,
                    ),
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
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'إشعار ثابت صامت بالعدّاد الحي للصلاة القادمة • صديق للبطارية',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurface.withValues(alpha: 0.65),
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Switch.adaptive(
                    key: const Key('ongoing_prayer_notification_switch'),
                    value: settings.ongoingPrayerNotificationEnabled,
                    onChanged: (val) => _toggleOngoingNotification(library, val),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            // Sound Mode Row for Prayer Alerts
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Row(
                children: [
                  Icon(
                    settings.useSound
                        ? Icons.volume_up_rounded
                        : Icons.notifications_off_outlined,
                    size: 19,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      settings.useSound
                          ? 'تنبيهات الصلاة بصوت هادئ'
                          : 'تنبيهات الصلاة صامتة',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Switch.adaptive(
                    value: settings.useSound,
                    onChanged: (val) => library.updatePrayerSettings(
                      settings.copyWith(useSound: val),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // All 6 Daily Prayer Times
            for (final (type, time) in today.allTimes) ...[
              _PrayerTimeRowCard(
                type: type,
                time: time,
                isNext: type == nextSnap.nextPrayer,
                alertEnabled: settings.isAlertEnabled(type),
                onToggleAlert: type.isObligatory
                    ? (val) => _togglePrayerAlert(library, type, val)
                    : null,
              ),
              const SizedBox(height: 8),
            ],

            const SizedBox(height: 8),

            // Calculation Method & Asr Madhab Settings Card
            Container(
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(
                      Icons.location_city_rounded,
                      color: colorScheme.primary,
                    ),
                    title: const Text(
                      'المدينة',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(settings.city.displayLabel),
                    trailing: const Icon(Icons.chevron_left_rounded),
                    onTap: () => _showCityPicker(context, library),
                  ),
                  Divider(height: 1, color: colorScheme.outlineVariant),
                  ListTile(
                    leading: Icon(
                      Icons.calculate_outlined,
                      color: colorScheme.primary,
                    ),
                    title: const Text(
                      'طريقة الحساب الفلكي',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(settings.method.arabicName),
                    trailing: const Icon(Icons.chevron_left_rounded),
                    onTap: () => _showMethodPicker(context, library),
                  ),
                  Divider(height: 1, color: colorScheme.outlineVariant),
                  SwitchListTile.adaptive(
                    secondary: Icon(
                      Icons.wb_twilight_rounded,
                      color: colorScheme.primary,
                    ),
                    title: const Text(
                      'المذهب الحنفي لصلاة العصر',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(settings.madhab.arabicName),
                    value: settings.madhab == AsrMadhab.hanafi,
                    onChanged: (isHanafi) => library.updatePrayerSettings(
                      settings.copyWith(
                        madhab: isHanafi ? AsrMadhab.hanafi : AsrMadhab.shafii,
                      ),
                    ),
                  ),
                  Divider(height: 1, color: colorScheme.outlineVariant),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    child: Row(
                      children: [
                        Icon(
                          Icons.calendar_month_outlined,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'تعديل التاريخ الهجري',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${hijriDate.formattedArabic} (${settings.hijriDayOffset == 0 ? 'تلقائي' : settings.hijriDayOffset > 0 ? '+${settings.hijriDayOffset} يوم' : '${settings.hijriDayOffset} يوم'})',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurface
                                      .withValues(alpha: 0.68),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'إنقاص يوم',
                              visualDensity: VisualDensity.compact,
                              onPressed: settings.hijriDayOffset > -2
                                  ? () => library.updatePrayerSettings(
                                        settings.copyWith(
                                          hijriDayOffset:
                                              settings.hijriDayOffset - 1,
                                        ),
                                      )
                                  : null,
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                            SizedBox(
                              width: 28,
                              child: Text(
                                settings.hijriDayOffset > 0
                                    ? '+${settings.hijriDayOffset}'
                                    : '${settings.hijriDayOffset}',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: colorScheme.primary,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'زيادة يوم',
                              visualDensity: VisualDensity.compact,
                              onPressed: settings.hijriDayOffset < 2
                                  ? () => library.updatePrayerSettings(
                                        settings.copyWith(
                                          hijriDayOffset:
                                              settings.hijriDayOffset + 1,
                                        ),
                                      )
                                  : null,
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ],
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
  }
}

class _PrayerTimeRowCard extends StatelessWidget {
  final PrayerType type;
  final DateTime time;
  final bool isNext;
  final bool alertEnabled;
  final ValueChanged<bool>? onToggleAlert;

  const _PrayerTimeRowCard({
    required this.type,
    required this.time,
    required this.isNext,
    required this.alertEnabled,
    required this.onToggleAlert,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isNext
            ? colorScheme.primaryContainer.withValues(
                alpha: isDark ? 0.38 : 0.65,
              )
            : colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isNext ? colorScheme.primary : colorScheme.outlineVariant,
          width: isNext ? 1.4 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isNext
                  ? colorScheme.primary
                  : colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _iconFor(type),
              size: 19,
              color: isNext ? colorScheme.onPrimary : colorScheme.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  type.arabicName,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: isNext ? colorScheme.primary : null,
                  ),
                ),
                if (isNext)
                  Text(
                    'الصلاة القادمة',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.secondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            PrayerTimesService.formatTimeArabic(time),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: isNext ? colorScheme.primary : colorScheme.onSurface,
            ),
          ),
          if (onToggleAlert != null) ...[
            const SizedBox(width: 8),
            IconButton(
              tooltip: alertEnabled ? 'إيقاف التنبيه' : 'تفعيل التنبيه',
              visualDensity: VisualDensity.compact,
              onPressed: () => onToggleAlert!(!alertEnabled),
              icon: Icon(
                alertEnabled
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                size: 21,
                color: alertEnabled
                    ? colorScheme.primary
                    : colorScheme.onSurface.withValues(alpha: 0.42),
              ),
            ),
          ],
        ],
      ),
    );
  }

  IconData _iconFor(PrayerType type) {
    switch (type) {
      case PrayerType.fajr:
        return Icons.nights_stay_outlined;
      case PrayerType.sunrise:
        return Icons.wb_twilight_rounded;
      case PrayerType.dhuhr:
        return Icons.wb_sunny_outlined;
      case PrayerType.asr:
        return Icons.light_mode_outlined;
      case PrayerType.maghrib:
        return Icons.wb_sunny_rounded;
      case PrayerType.isha:
        return Icons.dark_mode_outlined;
    }
  }
}

class _CityPickerSheet extends StatefulWidget {
  final String currentCityId;

  const _CityPickerSheet({required this.currentCityId});

  @override
  State<_CityPickerSheet> createState() => _CityPickerSheetState();
}

class _CityPickerSheetState extends State<_CityPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final filtered = PrayerCitiesData.search(_query);

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, controller) {
        return Container(
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: cs.onSurface.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: const InputDecoration(
                      hintText: 'ابحث عن مدينتك (مثلاً: القاهرة، مكة، الرياض...)',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: controller,
                    itemCount: filtered.length,
                    itemBuilder: (context, idx) {
                      final city = filtered[idx];
                      final selected = city.id == widget.currentCityId;
                      return ListTile(
                        title: Text(
                          city.arabicName,
                          style: TextStyle(
                            fontWeight:
                                selected ? FontWeight.w800 : FontWeight.w600,
                            color: selected ? cs.primary : null,
                          ),
                        ),
                        subtitle: Text(city.countryArabic),
                        trailing: selected
                            ? Icon(Icons.check_circle_rounded, color: cs.primary)
                            : null,
                        onTap: () => Navigator.pop(context, city),
                      );
                    },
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
