import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config/reciters_config.dart';
import '../models/reciter.dart';

/// شريط أفقي سلس ومتجاوب لاختيار القارئ بلمسة واحدة،
/// يتمرّر تلقائياً إلى القارئ المختار عند فتح التطبيق أو تبديل القارئ،
/// مع شارة لنوع القراءة وشارة "✓ محمّل" للمكتملين أوفلاين.
class ReciterSelector extends StatefulWidget {
  final Reciter selectedReciter;
  final ValueChanged<Reciter> onReciterSelected;
  final Set<String> completedReciterIds;

  const ReciterSelector({
    super.key,
    required this.selectedReciter,
    required this.onReciterSelected,
    this.completedReciterIds = const {},
  });

  @override
  State<ReciterSelector> createState() => _ReciterSelectorState();
}

class _ReciterSelectorState extends State<ReciterSelector> {
  final ScrollController _scrollController = ScrollController();
  late final Map<String, GlobalKey> _itemKeys = {
    for (final reciter in RecitersConfig.reciters) reciter.id: GlobalKey(),
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToSelected(animate: false);
    });
  }

  @override
  void didUpdateWidget(covariant ReciterSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedReciter.id != widget.selectedReciter.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToSelected(animate: true);
      });
    }
  }

  void _scrollToSelected({required bool animate}) {
    if (!mounted) return;
    final key = _itemKeys[widget.selectedReciter.id];
    final targetContext = key?.currentContext;
    if (targetContext == null) return;

    Scrollable.ensureVisible(
      targetContext,
      alignment: 0.25,
      duration: animate
          ? const Duration(milliseconds: 320)
          : Duration.zero,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'اختر القارئ',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface.withValues(alpha: 0.78),
                ),
              ),
              Text(
                '${RecitersConfig.reciters.length} تلاوات متاحة',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.52),
                ),
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          controller: _scrollController,
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (var i = 0; i < RecitersConfig.reciters.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                _buildReciterCard(
                  key: _itemKeys[RecitersConfig.reciters[i].id],
                  theme: theme,
                  colorScheme: colorScheme,
                  isDark: isDark,
                  reciter: RecitersConfig.reciters[i],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildReciterCard({
    required Key? key,
    required ThemeData theme,
    required ColorScheme colorScheme,
    required bool isDark,
    required Reciter reciter,
  }) {
    final isSelected = reciter.id == widget.selectedReciter.id;
    final isCompletedOffline = widget.completedReciterIds.contains(reciter.id);

    final bgColor = isSelected
        ? (isDark ? colorScheme.primaryContainer : colorScheme.primary)
        : colorScheme.surface;

    final borderColor =
        isSelected ? colorScheme.primary : colorScheme.outlineVariant;

    final titleColor = isSelected
        ? (isDark ? colorScheme.primary : colorScheme.onPrimary)
        : colorScheme.onSurface;

    final subtitleColor = isSelected
        ? (isDark
            ? colorScheme.onSurface.withValues(alpha: 0.78)
            : colorScheme.onPrimary.withValues(alpha: 0.86))
        : colorScheme.onSurface.withValues(alpha: 0.6);

    final avatarBg = isSelected
        ? (isDark
            ? colorScheme.primary.withValues(alpha: 0.18)
            : Colors.white.withValues(alpha: 0.18))
        : colorScheme.primaryContainer.withValues(alpha: 0.65);

    final avatarIconColor = isSelected
        ? (isDark ? colorScheme.primary : Colors.white)
        : colorScheme.primary;

    final styleBadgeBg = isSelected
        ? (isDark
            ? colorScheme.primary.withValues(alpha: 0.22)
            : Colors.white.withValues(alpha: 0.2))
        : (reciter.isMujawwad
            ? colorScheme.secondary.withValues(alpha: 0.15)
            : colorScheme.primaryContainer.withValues(alpha: 0.7));

    final styleBadgeFg = isSelected
        ? (isDark ? colorScheme.primary : Colors.white)
        : (reciter.isMujawwad ? colorScheme.secondary : colorScheme.primary);

    return AnimatedContainer(
      key: key,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: borderColor,
          width: isSelected ? 1.5 : 1,
        ),
        boxShadow: isSelected && !isDark
            ? [
                BoxShadow(
                  color: colorScheme.primary.withValues(alpha: 0.18),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            HapticFeedback.selectionClick();
            widget.onReciterSelected(reciter);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: avatarBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isSelected
                        ? Icons.graphic_eq_rounded
                        : Icons.record_voice_over_rounded,
                    color: avatarIconColor,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 11),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          reciter.name,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: titleColor,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                          ),
                        ),
                        if (isCompletedOffline) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: styleBadgeBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.check_rounded,
                                  size: 11,
                                  color: styleBadgeFg,
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  'محمّل',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: styleBadgeFg,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: styleBadgeBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                reciter.isMujawwad
                                    ? Icons.auto_awesome_rounded
                                    : Icons.menu_book_rounded,
                                size: 11,
                                color: styleBadgeFg,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                reciter.style,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: styleBadgeFg,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 10.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          reciter.riwayah,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: subtitleColor,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
