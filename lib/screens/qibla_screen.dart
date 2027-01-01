import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/library_provider.dart';
import '../services/prayer_times_service.dart';
import 'prayer_times_screen.dart';

/// شاشة اتجاه القبلة (100% أوفلاين):
/// - تحسب زاوية الكعبة المشرفة فلكياً من إحداثيات المدينة المحفوظة.
/// - تستخدم مستشعر البوصلة الأصلي في أندرويد (EventChannel) بدون اعتماديات خارجية،
///   مع عرض الزاوية الدقيقة والمسافة إلى الكعبة حتى على الأجهزة التي لا تحتوي مستشعر مغناطيسي.
class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const QiblaScreen()),
    );
  }

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  static const EventChannel _compassChannel =
      EventChannel('com.alsakeenah.al_sakeenah/compass');

  StreamSubscription<dynamic>? _sensorSub;
  double? _headingDegrees;
  bool _sensorUnavailable = false;
  bool _wasAligned = false;

  @override
  void initState() {
    super.initState();
    _sensorSub = _compassChannel.receiveBroadcastStream().listen(
      (event) {
        if (!mounted) return;
        final val = (event as num?)?.toDouble();
        if (val == null || val < 0) {
          setState(() => _sensorUnavailable = true);
        } else {
          setState(() {
            _sensorUnavailable = false;
            _headingDegrees = val;
          });
        }
      },
      onError: (_) {
        if (mounted) setState(() => _sensorUnavailable = true);
      },
    );
  }

  @override
  void dispose() {
    _sensorSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final city = context.watch<LibraryProvider>().prayerSettings.city;
    final qiblaBearing = PrayerTimesService.computeQiblaBearing(
      city.latitude,
      city.longitude,
    );
    final distanceKm = PrayerTimesService.computeDistanceToKaabaKm(
      city.latitude,
      city.longitude,
    );
    final cardinal = PrayerTimesService.cardinalDirectionArabic(qiblaBearing);

    final heading = _headingDegrees;
    final relativeAngleDeg =
        heading != null ? ((qiblaBearing - heading + 360.0) % 360.0) : qiblaBearing;
    final diffFromZero =
        relativeAngleDeg > 180 ? 360 - relativeAngleDeg : relativeAngleDeg;
    final isAligned = heading != null && diffFromZero <= 6.0;

    if (isAligned && !_wasAligned) {
      HapticFeedback.mediumImpact();
    }
    _wasAligned = isAligned;

    return Scaffold(
      appBar: AppBar(
        title: const Text('اتجاه القبلة'),
        actions: [
          TextButton.icon(
            onPressed: () => PrayerTimesScreen.open(context),
            icon: const Icon(Icons.location_on_outlined, size: 17),
            label: Text(
              city.arabicName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            children: [
              // Status Pill
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: isAligned
                      ? colorScheme.primary
                      : colorScheme.primaryContainer.withValues(
                          alpha: isDark ? 0.35 : 0.65,
                        ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: isAligned
                        ? colorScheme.primary
                        : colorScheme.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isAligned
                          ? Icons.check_circle_rounded
                          : Icons.explore_outlined,
                      size: 18,
                      color: isAligned
                          ? colorScheme.onPrimary
                          : colorScheme.primary,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      isAligned
                          ? 'أنت متجه نحو القبلة المشرفة ✓'
                          : (_sensorUnavailable
                              ? 'زاوية القبلة: ${qiblaBearing.round()}° ($cardinal)'
                              : 'أدر الهاتف حتى يستقر السهم للأعلى'),
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: isAligned
                            ? colorScheme.onPrimary
                            : colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 26),

              // Compass Dial
              Center(
                child: SizedBox(
                  width: 264,
                  height: 264,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Outer Emerald/Gold Ring
                      Container(
                        width: 264,
                        height: 264,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDark
                              ? const Color(0xFF0E1713)
                              : colorScheme.surface,
                          border: Border.all(
                            color: isAligned
                                ? colorScheme.primary
                                : colorScheme.secondary.withValues(alpha: 0.55),
                            width: isAligned ? 3 : 2,
                          ),
                          boxShadow: isDark
                              ? null
                              : [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.06),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                        ),
                      ),

                      // Cardinal Letters rotating with phone north (if live sensor)
                      Transform.rotate(
                        angle: heading != null ? (-heading * math.pi / 180) : 0,
                        child: SizedBox(
                          width: 238,
                          height: 238,
                          child: Stack(
                            children: [
                              Align(
                                alignment: Alignment.topCenter,
                                child: Text(
                                  'ش',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFFD9534F),
                                  ),
                                ),
                              ),
                              Align(
                                alignment: Alignment.bottomCenter,
                                child: Text(
                                  'ج',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: colorScheme.onSurface
                                        .withValues(alpha: 0.6),
                                  ),
                                ),
                              ),
                              Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  'شرق',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: colorScheme.onSurface
                                        .withValues(alpha: 0.6),
                                  ),
                                ),
                              ),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'غرب',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: colorScheme.onSurface
                                        .withValues(alpha: 0.6),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Qibla Arrow Pointer
                      Transform.rotate(
                        angle: relativeAngleDeg * math.pi / 180,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: isAligned
                                    ? colorScheme.primary
                                    : colorScheme.secondary,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.mosque_rounded,
                                size: 18,
                                color: Colors.white,
                              ),
                            ),
                            Container(
                              width: 4,
                              height: 68,
                              decoration: BoxDecoration(
                                color: isAligned
                                    ? colorScheme.primary
                                    : colorScheme.secondary,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(height: 64),
                          ],
                        ),
                      ),

                      // Center Pivot Dot
                      Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colorScheme.primary,
                          border: Border.all(
                            color: colorScheme.surface,
                            width: 2.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Astronomical Details Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Column(
                  children: [
                    _QiblaMetricRow(
                      label: 'المدينة الحالية',
                      value: city.displayLabel,
                    ),
                    const Divider(height: 18),
                    _QiblaMetricRow(
                      label: 'زاوية القبلة من الشمال',
                      value: '${qiblaBearing.toStringAsFixed(1)}° ($cardinal)',
                      highlight: true,
                    ),
                    const Divider(height: 18),
                    _QiblaMetricRow(
                      label: 'المسافة إلى الكعبة المشرفة',
                      value: '${distanceKm.round()} كم تقريباً',
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),
              Text(
                _sensorUnavailable
                    ? 'لم يُعثر على مستشعر بوصلة مغناطيسية في هذا الجهاز؛ يمكنك الاستعانة بالزاوية الفلكية الموضحة أعلاه (${qiblaBearing.round()}° باتجاه $cardinal).'
                    : 'لأفضل دقة: أبعد الهاتف عن المعادن وحرّكه حركة رقم 8 في الهواء لمعايرة البوصلة.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.65),
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QiblaMetricRow extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _QiblaMetricRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: cs.onSurface.withValues(alpha: 0.68),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: highlight ? cs.primary : cs.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}
