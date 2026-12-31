import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../models/surah.dart';
import '../models/surah_text.dart';
import '../providers/library_provider.dart';
import '../services/share_service.dart';
import '../services/tafsir_service.dart';
import 'ayah_card_share_sheet.dart';

/// نافذة سفلية هادئة لعرض التفسير للآية المحددة مع:
/// - تبديل فوري بين «التفسير الميسّر» و«تفسير السعدي» مع حفظ اختيار المستخدم.
/// - كاش محلي مستقل لكل تفسير على مستوى السورة (يعمل 100% أوفلاين بعد أول تحميل).
/// - تنقل سلس بين «الآية السابقة» و«الآية التالية» دون إغلاق النافذة.
/// - تكبير/تصغير الخط، ونسخ ومشاركة نصية ومشاركة كبطاقة مصوّرة (PNG).
class AyahTafsirSheet extends StatefulWidget {
  final Surah surah;
  final SurahText surahText;
  final int initialAyahNumber;
  final ValueChanged<int>? onAyahChanged;

  const AyahTafsirSheet({
    super.key,
    required this.surah,
    required this.surahText,
    required this.initialAyahNumber,
    this.onAyahChanged,
  });

  static Future<void> show(
    BuildContext context, {
    required Surah surah,
    required SurahText surahText,
    required int initialAyahNumber,
    ValueChanged<int>? onAyahChanged,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AyahTafsirSheet(
        surah: surah,
        surahText: surahText,
        initialAyahNumber: initialAyahNumber,
        onAyahChanged: onAyahChanged,
      ),
    );
  }

  @override
  State<AyahTafsirSheet> createState() => _AyahTafsirSheetState();
}

class _AyahTafsirSheetState extends State<AyahTafsirSheet> {
  final TafsirService _tafsirService = TafsirService();
  final ScrollController _scrollController = ScrollController();

  late int _currentAyahNumber;
  late String _selectedTafsirId;
  final Map<String, SurahTafsir> _loadedEditions = {};
  bool _isLoading = true;
  String? _errorMessage;
  double _tafsirFontSize = 17.5;
  int _loadToken = 0;

  static const double _minFontSize = 14.0;
  static const double _maxFontSize = 26.0;

  @override
  void initState() {
    super.initState();
    _currentAyahNumber = widget.initialAyahNumber;
    _selectedTafsirId = context.read<LibraryProvider>().preferredTafsirId;
    _loadTafsir(_selectedTafsirId);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  SurahTafsir? get _activeTafsir => _loadedEditions[_selectedTafsirId];

  Future<void> _selectEdition(String tafsirId) async {
    final normalized = TafsirEdition.byId(tafsirId).id;
    if (_selectedTafsirId == normalized) return;
    setState(() {
      _selectedTafsirId = normalized;
      _errorMessage = null;
    });
    context.read<LibraryProvider>().setPreferredTafsirId(normalized);
    if (_loadedEditions.containsKey(normalized)) {
      setState(() => _isLoading = false);
      return;
    }
    await _loadTafsir(normalized);
  }

  Future<void> _loadTafsir(String tafsirId) async {
    final token = ++_loadToken;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final loaded = await _tafsirService.getSurahTafsir(
        widget.surah.number,
        tafsirId: tafsirId,
      );
      if (!mounted || token != _loadToken) return;
      setState(() {
        _loadedEditions[tafsirId] = loaded;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || token != _loadToken) return;
      final edition = TafsirEdition.byId(tafsirId);
      setState(() {
        _errorMessage = e is TafsirFetchException
            ? e.message
            : 'تعذّر تحميل ${edition.name}. تحقق من اتصالك بالإنترنت وحاول مجدداً.';
        _isLoading = false;
      });
    }
  }

  AyahText? get _currentAyahObj {
    for (final a in widget.surahText.ayahs) {
      if (a.numberInSurah == _currentAyahNumber) return a;
    }
    return null;
  }

  int get _totalAyahs => widget.surahText.ayahs.length;
  bool get _hasPrevious => _currentAyahNumber > 1;
  bool get _hasNext => _currentAyahNumber < _totalAyahs;

  void _navigateToAyah(int targetNumber) {
    final clamped = targetNumber.clamp(1, _totalAyahs);
    if (clamped == _currentAyahNumber) return;
    setState(() => _currentAyahNumber = clamped);
    widget.onAyahChanged?.call(clamped);
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  String _buildFormattedShareText(String tafsirText, String sourceName) {
    final ayahText = _currentAyahObj?.text ?? '';
    return '${widget.surah.fullName} — آية ${SurahText.toArabicDigits(_currentAyahNumber)}\n'
        '﴿$ayahText﴾\n\n'
        '$sourceName:\n'
        '$tafsirText\n\n'
        '— من تطبيق السكينة للقرآن الكريم';
  }

  Future<void> _copyAyahAndTafsir(String tafsirText, String sourceName) async {
    await Clipboard.setData(
      ClipboardData(text: _buildFormattedShareText(tafsirText, sourceName)),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          content: Text('تم نسخ الآية وتفسيرها إلى الحافظة'),
        ),
      );
    }
  }

  Future<void> _shareAyahAndTafsir(String tafsirText, String sourceName) {
    return ShareService.shareText(
      context,
      text: _buildFormattedShareText(tafsirText, sourceName),
      subject: '${widget.surah.fullName} — آية $_currentAyahNumber',
      chooserTitle: 'مشاركة الآية و$sourceName',
      fallbackCopiedMessage: 'تم نسخ الآية وتفسيرها إلى الحافظة',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final useUthmanicFont = context.watch<LibraryProvider>().useUthmanicFont;

    final ayahObj = _currentAyahObj;
    final edition = TafsirEdition.byId(_selectedTafsirId);
    final activeTafsir = _activeTafsir;
    final tafsirText = activeTafsir?.textForAyah(_currentAyahNumber);

    return DraggableScrollableSheet(
      initialChildSize: 0.80,
      minChildSize: 0.48,
      maxChildSize: 0.94,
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
                  padding: const EdgeInsets.fromLTRB(14, 10, 10, 6),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          Icons.menu_book_rounded,
                          color: colorScheme.primary,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${widget.surah.fullName} • آية ${SurahText.toArabicDigits(_currentAyahNumber)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              activeTafsir?.fromCache == true
                                  ? '${edition.name} • محفوظ أوفلاين'
                                  : edition.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w600,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _TafsirFontBtn(
                              label: 'A-',
                              enabled: _tafsirFontSize > _minFontSize,
                              onTap: () => setState(() {
                                _tafsirFontSize = (_tafsirFontSize - 1.5)
                                    .clamp(_minFontSize, _maxFontSize);
                              }),
                            ),
                            const SizedBox(width: 4),
                            _TafsirFontBtn(
                              label: 'A+',
                              enabled: _tafsirFontSize < _maxFontSize,
                              onTap: () => setState(() {
                                _tafsirFontSize = (_tafsirFontSize + 1.5)
                                    .clamp(_minFontSize, _maxFontSize);
                              }),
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

                // Tafsir Edition Switcher: التفسير الميسّر | تفسير السعدي
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: colorScheme.outlineVariant),
                    ),
                    child: Row(
                      children: TafsirEdition.all.map((ed) {
                        final selected = ed.id == _selectedTafsirId;
                        return Expanded(
                          child: Material(
                            color: selected
                                ? colorScheme.primary
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(9),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(9),
                              onTap: () => _selectEdition(ed.id),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 7,
                                  horizontal: 6,
                                ),
                                child: Text(
                                  ed.name,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: selected
                                        ? colorScheme.onPrimary
                                        : colorScheme.onSurface
                                            .withValues(alpha: 0.72),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),

                Divider(height: 1, color: colorScheme.outlineVariant),

                // Content Body
                Expanded(
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Highlighted Ayah Card
                        if (ayahObj != null)
                          Container(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF0B1410)
                                  : const Color(0xFFFCF9F2),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: colorScheme.secondary
                                    .withValues(alpha: 0.42),
                              ),
                            ),
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: '${ayahObj.text} ',
                                    style: useUthmanicFont
                                        ? TextStyle(
                                            fontFamily: 'UthmanicHafs',
                                            fontSize: (_tafsirFontSize + 5)
                                                .clamp(20, 32),
                                            height: 2.05,
                                            color: colorScheme.onSurface,
                                          )
                                        : GoogleFonts.amiri(
                                            fontSize: (_tafsirFontSize + 5)
                                                .clamp(20, 32),
                                            height: 2.0,
                                            color: colorScheme.onSurface,
                                          ),
                                  ),
                                  TextSpan(
                                    text:
                                        '﴿${SurahText.toArabicDigits(_currentAyahNumber)}﴾',
                                    style: GoogleFonts.amiri(
                                      fontSize:
                                          (_tafsirFontSize + 2).clamp(17, 26),
                                      fontWeight: FontWeight.w700,
                                      color: colorScheme.secondary,
                                    ),
                                  ),
                                ],
                              ),
                              textAlign: TextAlign.justify,
                              textDirection: TextDirection.rtl,
                            ),
                          ),

                        const SizedBox(height: 14),

                        if (_isLoading)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 34),
                            child: Column(
                              children: [
                                CircularProgressIndicator(
                                  color: colorScheme.primary,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'جاري تحميل ${edition.name} لـ ${widget.surah.fullName}...',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colorScheme.onSurface
                                        .withValues(alpha: 0.65),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (_errorMessage != null)
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: colorScheme.surface,
                              borderRadius: BorderRadius.circular(18),
                              border:
                                  Border.all(color: colorScheme.outlineVariant),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.cloud_off_rounded,
                                  size: 38,
                                  color: colorScheme.onSurface
                                      .withValues(alpha: 0.45),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  _errorMessage!,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    height: 1.55,
                                    color: colorScheme.onSurface
                                        .withValues(alpha: 0.78),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                FilledButton.icon(
                                  onPressed: () =>
                                      _loadTafsir(_selectedTafsirId),
                                  icon: const Icon(
                                    Icons.refresh_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('إعادة المحاولة'),
                                ),
                              ],
                            ),
                          )
                        else if (tafsirText != null && tafsirText.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: colorScheme.surface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: colorScheme.outlineVariant,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.auto_stories_outlined,
                                      size: 16,
                                      color: colorScheme.primary,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      edition.name,
                                      style:
                                          theme.textTheme.labelLarge?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: colorScheme.primary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                SelectableText(
                                  tafsirText,
                                  textAlign: TextAlign.justify,
                                  textDirection: TextDirection.rtl,
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    fontSize: _tafsirFontSize,
                                    height: 1.85,
                                    color: colorScheme.onSurface
                                        .withValues(alpha: 0.9),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                        ),
                                        onPressed: () => _copyAyahAndTafsir(
                                          tafsirText,
                                          edition.name,
                                        ),
                                        icon: const Icon(
                                          Icons.copy_rounded,
                                          size: 15,
                                        ),
                                        label: const FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text('نسخ', maxLines: 1),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                          ),
                                          foregroundColor: colorScheme.primary,
                                          side: BorderSide(
                                            color: colorScheme.primary
                                                .withValues(alpha: 0.45),
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                        ),
                                        onPressed: () => _shareAyahAndTafsir(
                                          tafsirText,
                                          edition.name,
                                        ),
                                        icon: const Icon(
                                          Icons.share_rounded,
                                          size: 15,
                                        ),
                                        label: const FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text('مشاركة', maxLines: 1),
                                        ),
                                      ),
                                    ),
                                    if (ayahObj != null) ...[
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            visualDensity:
                                                VisualDensity.compact,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                            ),
                                            foregroundColor:
                                                colorScheme.secondary,
                                            side: BorderSide(
                                              color: colorScheme.secondary
                                                  .withValues(alpha: 0.5),
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                          ),
                                          onPressed: () =>
                                              AyahCardShareSheet.show(
                                            context,
                                            surah: widget.surah,
                                            ayah: ayahObj,
                                            initialTafsirExcerpt: tafsirText,
                                          ),
                                          icon: const Icon(
                                            Icons.image_outlined,
                                            size: 15,
                                          ),
                                          label: const FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text('كصورة', maxLines: 1),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          )
                        else
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 24),
                              child: Text(
                                'لا يتوفر نص تفسير لهذه الآية حالياً.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colorScheme.onSurface
                                      .withValues(alpha: 0.62),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                // Previous / Next Ayah Footer Navigation
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                  decoration: BoxDecoration(
                    color: colorScheme.surface,
                    border: Border(
                      top: BorderSide(color: colorScheme.outlineVariant),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13),
                            ),
                          ),
                          onPressed: _hasPrevious
                              ? () => _navigateToAyah(_currentAyahNumber - 1)
                              : null,
                          icon: const Icon(Icons.arrow_back_rounded, size: 17),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('الآية السابقة', maxLines: 1),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13),
                            ),
                          ),
                          onPressed: _hasNext
                              ? () => _navigateToAyah(_currentAyahNumber + 1)
                              : null,
                          icon:
                              const Icon(Icons.arrow_forward_rounded, size: 17),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('الآية التالية', maxLines: 1),
                          ),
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

class _TafsirFontBtn extends StatelessWidget {
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  const _TafsirFontBtn({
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
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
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
