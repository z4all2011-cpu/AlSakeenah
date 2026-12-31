import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../models/surah.dart';
import '../models/surah_text.dart';
import '../providers/library_provider.dart';
import '../services/share_service.dart';
import '../services/tafsir_service.dart';

enum _CardAspect {
  square, // 1:1 WhatsApp
  story, // 9:16 Stories
}

enum _CardPalette {
  emerald,
  oledDark,
  cream,
}

/// نافذة معاينة ومشاركة الآية كبطاقة مصوّرة عالية الدقة (PNG) عبر RepaintBoundary:
/// - تدعم المقاس المربع (1:1 للواتساب) والطولي (9:16 للستوري).
/// - تدعم 3 أنماط لونية (زمردي / داكن OLED / كريمي) وخيار إظهار التفسير المختصر.
class AyahCardShareSheet extends StatefulWidget {
  final Surah surah;
  final AyahText ayah;
  final String? initialTafsirExcerpt;

  const AyahCardShareSheet({
    super.key,
    required this.surah,
    required this.ayah,
    this.initialTafsirExcerpt,
  });

  static Future<void> show(
    BuildContext context, {
    required Surah surah,
    required AyahText ayah,
    String? initialTafsirExcerpt,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AyahCardShareSheet(
        surah: surah,
        ayah: ayah,
        initialTafsirExcerpt: initialTafsirExcerpt,
      ),
    );
  }

  @override
  State<AyahCardShareSheet> createState() => _AyahCardShareSheetState();
}

class _AyahCardShareSheetState extends State<AyahCardShareSheet> {
  final GlobalKey _boundaryKey = GlobalKey();
  final TafsirService _tafsirService = TafsirService();

  _CardAspect _aspect = _CardAspect.square;
  _CardPalette _palette = _CardPalette.emerald;
  bool _showTafsir = false;
  bool _isLoadingTafsir = false;
  bool _isExporting = false;
  String? _tafsirText;

  @override
  void initState() {
    super.initState();
    if (widget.initialTafsirExcerpt != null &&
        widget.initialTafsirExcerpt!.trim().isNotEmpty) {
      _tafsirText = widget.initialTafsirExcerpt!.trim();
    }
  }

  Future<void> _toggleShowTafsir(bool value) async {
    if (!value) {
      setState(() => _showTafsir = false);
      return;
    }

    setState(() => _showTafsir = true);
    if (_tafsirText != null) return;

    setState(() => _isLoadingTafsir = true);
    try {
      final preferredId = context.read<LibraryProvider>().preferredTafsirId;
      final surahTafsir = await _tafsirService.getSurahTafsir(
        widget.surah.number,
        tafsirId: preferredId,
      );
      if (!mounted) return;
      final text = surahTafsir.textForAyah(widget.ayah.numberInSurah);
      setState(() {
        _tafsirText = text;
        _isLoadingTafsir = false;
        if (text == null || text.isEmpty) {
          _showTafsir = false;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingTafsir = false;
        _showTafsir = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذّر جلب التفسير المختصر حالياً؛ تحقق من الإنترنت.'),
        ),
      );
    }
  }

  Future<void> _captureAndShare() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);

    try {
      // Allow any recent toggle state to finish painting before capture
      await Future<void>.delayed(const Duration(milliseconds: 60));
      if (!mounted) return;

      final boundary = _boundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        throw StateError('تعذّر تجهيز صورة البطاقة');
      }

      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();

      if (byteData == null) {
        throw StateError('فشل تحويل البطاقة إلى PNG');
      }

      final pngBytes = byteData.buffer.asUint8List();
      final fileName =
          'alsakeenah_s${widget.surah.number}_a${widget.ayah.numberInSurah}_${_aspect.name}.png';
      final caption =
          '${widget.surah.fullName} — آية ${SurahText.toArabicDigits(widget.ayah.numberInSurah)}\n'
          'من تطبيق السكينة للقرآن الكريم (صدقة جارية عن روح المرحوم أمين محمد عمر الفرا)';

      if (!mounted) return;
      await ShareService.shareImage(
        context,
        bytes: pngBytes,
        fileName: fileName,
        caption: caption,
        chooserTitle: 'مشاركة بطاقة الآية',
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('حدث خطأ أثناء تجهيز الصورة للمشاركة.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  String _shortTafsir(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.length <= 210) return cleaned;
    return '${cleaned.substring(0, 207)}...';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final useUthmanicFont = context.watch<LibraryProvider>().useUthmanicFont;

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.56,
      maxChildSize: 0.96,
      expand: false,
      builder: (context, _) {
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

                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 10, 6),
                  child: Row(
                    children: [
                      Icon(
                        Icons.image_outlined,
                        color: colorScheme.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'مشاركة الآية كبطاقة مصوّرة',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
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

                // Preview & Options Scrollable Area
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                    child: Column(
                      children: [
                        // Card Live Preview inside RepaintBoundary
                        Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth:
                                  _aspect == _CardAspect.square ? 340 : 260,
                            ),
                            child: RepaintBoundary(
                              key: _boundaryKey,
                              child: _RenderedAyahCard(
                                surah: widget.surah,
                                ayah: widget.ayah,
                                aspect: _aspect,
                                palette: _palette,
                                useUthmanicFont: useUthmanicFont,
                                tafsirExcerpt: (_showTafsir &&
                                        _tafsirText != null &&
                                        _tafsirText!.isNotEmpty)
                                    ? _shortTafsir(_tafsirText!)
                                    : null,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Aspect Ratio Selector
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colorScheme.surface,
                            borderRadius: BorderRadius.circular(16),
                            border:
                                Border.all(color: colorScheme.outlineVariant),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'مقاس البطاقة',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: colorScheme.onSurface
                                      .withValues(alpha: 0.72),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: _OptionPill(
                                      label: 'مربع 1:1 (واتساب)',
                                      icon: Icons.crop_square_rounded,
                                      selected: _aspect == _CardAspect.square,
                                      onTap: () => setState(
                                        () => _aspect = _CardAspect.square,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _OptionPill(
                                      label: 'طولي 9:16 (ستوري)',
                                      icon: Icons.crop_portrait_rounded,
                                      selected: _aspect == _CardAspect.story,
                                      onTap: () => setState(
                                        () => _aspect = _CardAspect.story,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'النمط اللوني',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: colorScheme.onSurface
                                      .withValues(alpha: 0.72),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: _ColorDotOption(
                                      label: 'زمردي',
                                      swatch: const Color(0xFF0F5132),
                                      selected:
                                          _palette == _CardPalette.emerald,
                                      onTap: () => setState(
                                        () => _palette = _CardPalette.emerald,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: _ColorDotOption(
                                      label: 'داكن',
                                      swatch: const Color(0xFF090D0B),
                                      selected:
                                          _palette == _CardPalette.oledDark,
                                      onTap: () => setState(
                                        () => _palette = _CardPalette.oledDark,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: _ColorDotOption(
                                      label: 'كريمي',
                                      swatch: const Color(0xFFF8F2E4),
                                      selected: _palette == _CardPalette.cream,
                                      onTap: () => setState(
                                        () => _palette = _CardPalette.cream,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              SwitchListTile.adaptive(
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                title: Text(
                                  'إظهار التفسير المختصر',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: _isLoadingTafsir
                                    ? const Text('جاري تحميل التفسير...')
                                    : null,
                                value: _showTafsir,
                                onChanged: _isLoadingTafsir
                                    ? null
                                    : _toggleShowTafsir,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Primary Share Action
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _isExporting ? null : _captureAndShare,
                      icon: _isExporting
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colorScheme.onPrimary,
                              ),
                            )
                          : const Icon(Icons.share_rounded, size: 20),
                      label: Text(
                        _isExporting
                            ? 'جاري تجهيز البطاقة...'
                            : 'مشاركة البطاقة الآن',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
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

class _RenderedAyahCard extends StatelessWidget {
  final Surah surah;
  final AyahText ayah;
  final _CardAspect aspect;
  final _CardPalette palette;
  final bool useUthmanicFont;
  final String? tafsirExcerpt;

  const _RenderedAyahCard({
    required this.surah,
    required this.ayah,
    required this.aspect,
    required this.palette,
    required this.useUthmanicFont,
    required this.tafsirExcerpt,
  });

  @override
  Widget build(BuildContext context) {
    final bool isCream = palette == _CardPalette.cream;
    final List<Color> gradientColors;
    final Color primaryText;
    final Color accentGold;
    final Color subtleText;

    switch (palette) {
      case _CardPalette.emerald:
        gradientColors = const [
          Color(0xFF0A3A24),
          Color(0xFF0F5132),
          Color(0xFF082E1C),
        ];
        primaryText = const Color(0xFFF7FBF8);
        accentGold = const Color(0xFFD9B66B);
        subtleText = const Color(0xFFD2E5DA);
        break;
      case _CardPalette.oledDark:
        gradientColors = const [
          Color(0xFF050807),
          Color(0xFF0B1410),
          Color(0xFF030504),
        ];
        primaryText = const Color(0xFFEEF5F1);
        accentGold = const Color(0xFFCFA95E);
        subtleText = const Color(0xFF9FB4A8);
        break;
      case _CardPalette.cream:
        gradientColors = const [
          Color(0xFFFCF8EE),
          Color(0xFFF6EFE0),
          Color(0xFFFAF5E8),
        ];
        primaryText = const Color(0xFF17271F);
        accentGold = const Color(0xFF9E7428);
        subtleText = const Color(0xFF4C6357);
        break;
    }

    final textLength = ayah.text.length;
    final double ayahFontSize;
    if (textLength > 260) {
      ayahFontSize = aspect == _CardAspect.story ? 16.5 : 15.0;
    } else if (textLength > 150) {
      ayahFontSize = aspect == _CardAspect.story ? 19.0 : 17.5;
    } else {
      ayahFontSize = aspect == _CardAspect.story ? 23.0 : 21.5;
    }

    final ayahStyle = useUthmanicFont
        ? TextStyle(
            fontFamily: 'UthmanicHafs',
            fontSize: ayahFontSize,
            height: 2.0,
            color: primaryText,
          )
        : GoogleFonts.amiri(
            fontSize: ayahFontSize,
            height: 1.95,
            color: primaryText,
          );

    return AspectRatio(
      aspectRatio: aspect == _CardAspect.square ? 1.0 : 9 / 16,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: gradientColors,
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        padding: const EdgeInsets.all(12),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: accentGold.withValues(alpha: isCream ? 0.55 : 0.48),
              width: 1.5,
            ),
          ),
          padding: const EdgeInsets.all(4),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: accentGold.withValues(alpha: isCream ? 0.25 : 0.22),
                width: 0.9,
              ),
            ),
            padding: EdgeInsets.symmetric(
              horizontal: 16,
              vertical: aspect == _CardAspect.story ? 20 : 14,
            ),
            child: Column(
              children: [
                // Top Ornamental Header Badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: accentGold.withValues(alpha: isCream ? 0.14 : 0.16),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: accentGold.withValues(alpha: 0.42),
                    ),
                  ),
                  child: Text(
                    '${surah.fullName} • آية ${SurahText.toArabicDigits(ayah.numberInSurah)}',
                    textDirection: TextDirection.rtl,
                    style: GoogleFonts.tajawal(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: accentGold,
                    ),
                  ),
                ),

                const Spacer(),

                // Main Ayah Text (auto-scales smoothly for long ayahs)
                Flexible(
                  flex: 8,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: aspect == _CardAspect.square ? 275 : 205,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '﴿ ${ayah.text} ﴾',
                              textAlign: TextAlign.center,
                              textDirection: TextDirection.rtl,
                              style: ayahStyle,
                            ),
                            if (tafsirExcerpt != null) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: (isCream
                                          ? Colors.black
                                          : Colors.white)
                                      .withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  tafsirExcerpt!,
                                  textAlign: TextAlign.center,
                                  textDirection: TextDirection.rtl,
                                  style: GoogleFonts.tajawal(
                                    fontSize: 10.5,
                                    height: 1.5,
                                    color: subtleText,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                const Spacer(),

                // Subtle Gold Divider
                Container(
                  width: 56,
                  height: 1.2,
                  color: accentGold.withValues(alpha: 0.45),
                ),
                const SizedBox(height: 8),

                // Dedication Footer
                Text(
                  'تطبيق السكينة • صدقة جارية عن روح المرحوم بإذن الله أمين محمد عمر الفرا',
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: GoogleFonts.tajawal(
                    fontSize: 9.2,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                    color: subtleText.withValues(alpha: 0.9),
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

class _OptionPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _OptionPill({
    required this.label,
    required this.icon,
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
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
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
                    : colorScheme.onSurface.withValues(alpha: 0.7),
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

class _ColorDotOption extends StatelessWidget {
  final String label;
  final Color swatch;
  final bool selected;
  final VoidCallback onTap;

  const _ColorDotOption({
    required this.label,
    required this.swatch,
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
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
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
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: swatch,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: colorScheme.onSurface.withValues(alpha: 0.3),
                  ),
                ),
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
