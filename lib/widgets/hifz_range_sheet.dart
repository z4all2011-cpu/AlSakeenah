import 'package:flutter/material.dart';
import '../models/surah.dart';
import '../models/surah_text.dart';
import '../services/ayah_audio_service.dart';

/// لوحة سفلية صغيرة لاختيار نطاق الآيات وعدد مرات التكرار في وضع الحفظ (Hifz Mode).
class HifzRangeSheet extends StatefulWidget {
  final Surah surah;
  final int initialStartAyah;
  final int initialEndAyah;
  final HifzRangeConfig? activeConfig;

  const HifzRangeSheet({
    super.key,
    required this.surah,
    required this.initialStartAyah,
    required this.initialEndAyah,
    this.activeConfig,
  });

  static Future<HifzRangeConfig?> show(
    BuildContext context, {
    required Surah surah,
    required int initialStartAyah,
    required int initialEndAyah,
    HifzRangeConfig? activeConfig,
  }) {
    return showModalBottomSheet<HifzRangeConfig>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => HifzRangeSheet(
        surah: surah,
        initialStartAyah: initialStartAyah,
        initialEndAyah: initialEndAyah,
        activeConfig: activeConfig,
      ),
    );
  }

  @override
  State<HifzRangeSheet> createState() => _HifzRangeSheetState();
}

class _HifzRangeSheetState extends State<HifzRangeSheet> {
  late int _startAyah;
  late int _endAyah;
  late int _rangeRepeats;
  late int _perAyahRepeats;

  int get _maxAyah => widget.surah.ayahCount;

  @override
  void initState() {
    super.initState();
    final active = widget.activeConfig;
    _startAyah =
        (active?.startAyah ?? widget.initialStartAyah).clamp(1, _maxAyah);
    _endAyah =
        (active?.endAyah ?? widget.initialEndAyah).clamp(_startAyah, _maxAyah);
    _rangeRepeats = active?.rangeRepeatCount ?? 3;
    _perAyahRepeats = active?.perAyahRepeatCount ?? 1;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark
            ? colorScheme.surfaceContainerHighest
            : colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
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
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colorScheme.onSurface.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.repeat_rounded,
                    color: colorScheme.primary,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'تكرار مقطع للحفظ — ${widget.surah.fullName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'يُشغَّل كل مقطع بصوت منفرد دقيق مع تحميل مسبق للآية التالية',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color:
                                colorScheme.onSurface.withValues(alpha: 0.62),
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'إغلاق',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // From Ayah -> To Ayah Steppers
              Row(
                children: [
                  Expanded(
                    child: _AyahStepperBox(
                      label: 'من الآية',
                      value: _startAyah,
                      canDecrease: _startAyah > 1,
                      canIncrease: _startAyah < _maxAyah,
                      onDecrease: () => setState(() => _startAyah--),
                      onIncrease: () => setState(() {
                        _startAyah++;
                        if (_endAyah < _startAyah) _endAyah = _startAyah;
                      }),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _AyahStepperBox(
                      label: 'إلى الآية',
                      value: _endAyah,
                      canDecrease: _endAyah > _startAyah,
                      canIncrease: _endAyah < _maxAyah,
                      onDecrease: () => setState(() => _endAyah--),
                      onIncrease: () => setState(() => _endAyah++),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),
              Text(
                'تكرار المقطع كاملاً',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface.withValues(alpha: 0.78),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final count in const [3, 5, 10, 0]) ...[
                    Expanded(
                      child: _CountChoicePill(
                        label: count == 0 ? 'مستمر ∞' : '$count مرات',
                        selected: _rangeRepeats == count,
                        onTap: () => setState(() => _rangeRepeats = count),
                      ),
                    ),
                    if (count != 0) const SizedBox(width: 6),
                  ],
                ],
              ),

              const SizedBox(height: 12),
              Text(
                'تكرار كل آية منفردة قبل الانتقال للتالية',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface.withValues(alpha: 0.78),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final count in const [1, 2, 3, 5]) ...[
                    Expanded(
                      child: _CountChoicePill(
                        label: count == 1 ? 'مرة واحدة' : '$count مرات',
                        selected: _perAyahRepeats == count,
                        onTap: () => setState(() => _perAyahRepeats = count),
                      ),
                    ),
                    if (count != 5) const SizedBox(width: 6),
                  ],
                ],
              ),

              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () {
                  Navigator.pop(
                    context,
                    HifzRangeConfig(
                      startAyah: _startAyah,
                      endAyah: _endAyah,
                      rangeRepeatCount: _rangeRepeats,
                      perAyahRepeatCount: _perAyahRepeats,
                    ),
                  );
                },
                icon: const Icon(Icons.play_arrow_rounded, size: 21),
                label: Text(
                  'بدء الحفظ (آية ${SurahText.toArabicDigits(_startAyah)} ← ${SurahText.toArabicDigits(_endAyah)})',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AyahStepperBox extends StatelessWidget {
  final String label;
  final int value;
  final bool canDecrease;
  final bool canIncrease;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  const _AyahStepperBox({
    required this.label,
    required this.value,
    required this.canDecrease,
    required this.canIncrease,
    required this.onDecrease,
    required this.onIncrease,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurface.withValues(alpha: 0.65),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton.filledTonal(
                  visualDensity: VisualDensity.compact,
                  constraints:
                      const BoxConstraints(minWidth: 32, minHeight: 32),
                  padding: EdgeInsets.zero,
                  onPressed: canDecrease ? onDecrease : null,
                  icon: const Icon(Icons.remove_rounded, size: 17),
                ),
                Text(
                  SurahText.toArabicDigits(value),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.primary,
                  ),
                ),
                IconButton.filledTonal(
                  visualDensity: VisualDensity.compact,
                  constraints:
                      const BoxConstraints(minWidth: 32, minHeight: 32),
                  padding: EdgeInsets.zero,
                  onPressed: canIncrease ? onIncrease : null,
                  icon: const Icon(Icons.add_rounded, size: 17),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CountChoicePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CountChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? colorScheme.primary : colorScheme.surface,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: selected ? colorScheme.primary : colorScheme.outlineVariant,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: selected
                        ? colorScheme.onPrimary
                        : colorScheme.onSurface.withValues(alpha: 0.8),
                  ),
            ),
          ),
        ),
      ),
    );
  }
}
