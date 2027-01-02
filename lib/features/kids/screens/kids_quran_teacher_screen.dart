import 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';
import '../../../data/surahs_data.dart';
import '../../../models/surah.dart';
import '../../../models/surah_text.dart';
import '../../../providers/audio_provider.dart';
import '../../../services/surah_text_service.dart';
import '../data/kids_data.dart';
import '../services/kids_quran_audio_service.dart';
import '../services/kids_storage_service.dart';
import '../services/kids_voice_service.dart';
import '../theme/kids_theme.dart';

/// شاشة «المصحف المعلّم» لجزء عمّ (37 سورة من النبأ 78 إلى الناس 114):
/// - بث مباشر وتحميل أوفلاين عند الطلب بصوت المنشاوي (بترديد الأطفال) أو الحصري المعلّم.
/// - جلسة صوت معزولة تماماً (`isKidsSession = true`) لا تمس سجل استماع الوالد.
/// - عرض السورة بخط UthmanicHafs كبير مع تكرار 1× / 3× / 5× وزر «حفظت هذه السورة ⭐».
class KidsQuranTeacherScreen extends StatefulWidget {
  final KidsController controller;

  const KidsQuranTeacherScreen({super.key, required this.controller});

  static Future<void> open(BuildContext context, KidsController controller) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => KidsQuranTeacherScreen(controller: controller),
      ),
    );
  }

  @override
  State<KidsQuranTeacherScreen> createState() => _KidsQuranTeacherScreenState();
}

class _KidsQuranTeacherScreenState extends State<KidsQuranTeacherScreen> {
  final KidsQuranAudioService _audio = KidsQuranAudioService();
  late final List<Surah> _juzAmmaSurahs;

  @override
  void initState() {
    super.initState();
    _juzAmmaSurahs =
        SurahsData.allSurahs.where((s) => s.number >= 78 && s.number <= 114).toList();
    _audio.onPlaybackChanged = () {
      if (mounted) setState(() {});
    };
  }

  @override
  void dispose() {
    _audio.dispose();
    super.dispose();
  }

  Future<void> _openSurahReader(Surah surah) async {
    // Pause adult AudioProvider gently if playing, without modifying its saved state
    try {
      final adultAudio = context.read<AudioProvider>();
      if (adultAudio.isPlaying) {
        await adultAudio.togglePlayPause();
      }
    } catch (_) {}

    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _KidsSurahPracticeScreen(
          surah: surah,
          controller: widget.controller,
          audio: _audio,
        ),
      ),
    );
    await _audio.stop();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final isNight = widget.controller.parental.isNightTheme;
        final profile = widget.controller.activeProfile;
        final memorizedCount = profile.memorizedSurahs
            .where((n) => n >= 78 && n <= 114)
            .length;
        final progress = (memorizedCount / 37.0).clamp(0.0, 1.0);
        final reciter = widget.controller.teacherReciter;

        return Scaffold(
          body: KidsSkyBackground(
            isNight: isNight,
            child: SafeArea(
              child: Column(
                children: [
                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                    child: Row(
                      children: [
                        IconButton.filledTonal(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.arrow_back_rounded),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'المصحف المعلّم',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: KidsTheme.textPrimary(isNight),
                                ),
                              ),
                              Text(
                                'جزء عمّ • ${reciter.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: KidsTheme.textPrimary(isNight)
                                      .withValues(alpha: 0.8),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Quick Reciter Toggle Pill (isolated bright style)
                        KidsBouncyTap(
                          onTap: () {
                            KidsVoiceService.playPop();
                            final next = reciter.id == 'minshawi_teacher'
                                ? KidsData.teacherReciters[1].id
                                : KidsData.teacherReciters[0].id;
                            widget.controller.setTeacherReciter(next);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: isNight
                                  ? const Color(0xFF1E3A5F)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(0xFF10B981)
                                    .withValues(alpha: 0.5),
                                width: 1.4,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.record_voice_over_rounded,
                                  size: 15,
                                  color: Color(0xFF059669),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  reciter.id == 'minshawi_teacher'
                                      ? 'المنشاوي'
                                      : 'الحصري',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                    color: KidsTheme.textPrimary(isNight),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Memorization Progress Bar (X / 37 سورة)
                  Container(
                    margin: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: KidsTheme.cardSurface(isNight),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 22),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'تقدّم الحفظ: $memorizedCount / 37 سورة',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: KidsTheme.textPrimary(isNight),
                                ),
                              ),
                            ),
                            Text(
                              '${(progress * 100).round()}%',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF059669),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 9,
                              backgroundColor: const Color(0xFF10B981).withValues(alpha: 0.18),
                              valueColor: const AlwaysStoppedAnimation(Color(0xFF10B981)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 37 Surahs Grid (2 columns, spacious and kid-friendly)
                  Expanded(
                    child: GridView.builder(
                      padding: const EdgeInsets.fromLTRB(14, 2, 14, 20),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 1.55,
                      ),
                      itemCount: _juzAmmaSurahs.length,
                      itemBuilder: (context, idx) {
                        final surah = _juzAmmaSurahs[idx];
                        final memorized = profile.memorizedSurahs.contains(surah.number);
                        const cardAccents = [
                          Color(0xFF10B981),
                          Color(0xFF0EA5E9),
                          Color(0xFFF59E0B),
                          Color(0xFF8B5CF6),
                          Color(0xFFEC4899),
                        ];
                        final accent = cardAccents[idx % cardAccents.length];
                        return KidsBouncyTap(
                          onTap: () {
                            KidsVoiceService.playPop();
                            _openSurahReader(surah);
                          },
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: memorized
                                  ? const Color(0xFF059669)
                                  : KidsTheme.cardSurface(isNight),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: memorized
                                    ? const Color(0xFFFDE047)
                                    : accent.withValues(alpha: 0.42),
                                width: memorized ? 2.2 : 1.6,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: (memorized ? const Color(0xFF059669) : accent)
                                      .withValues(alpha: 0.14),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: memorized
                                            ? Colors.white.withValues(alpha: 0.22)
                                            : accent.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(9),
                                      ),
                                      child: Text(
                                        '${surah.number}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: memorized ? Colors.white : accent,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      memorized
                                          ? Icons.star_rounded
                                          : Icons.play_circle_fill_rounded,
                                      color: memorized
                                          ? const Color(0xFFFDE047)
                                          : accent,
                                      size: 23,
                                    ),
                                  ],
                                ),
                                const Spacer(),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    surah.fullName,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: memorized
                                          ? Colors.white
                                          : KidsTheme.textPrimary(isNight),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${surah.ayahCount} آيات',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: memorized
                                        ? Colors.white.withValues(alpha: 0.88)
                                        : accent.withValues(alpha: 0.85),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _KidsSurahPracticeScreen extends StatefulWidget {
  final Surah surah;
  final KidsController controller;
  final KidsQuranAudioService audio;

  const _KidsSurahPracticeScreen({
    required this.surah,
    required this.controller,
    required this.audio,
  });

  @override
  State<_KidsSurahPracticeScreen> createState() =>
      _KidsSurahPracticeScreenState();
}

class _KidsSurahPracticeScreenState extends State<_KidsSurahPracticeScreen> {
  final SurahTextService _textService = SurahTextService();
  SurahText? _surahText;
  bool _loadingText = true;
  bool _isCached = false;
  bool _isDownloading = false;
  bool _isLoadingAudio = false;
  int _repeatCount = 1;
  StreamSubscription<PlayerState>? _playerStateSub;

  @override
  void initState() {
    super.initState();
    _loadSurahText();
    _checkCached();
    _playerStateSub = widget.audio.playerStateStream.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _playerStateSub?.cancel();
    super.dispose();
  }

  Future<void> _loadSurahText() async {
    try {
      final text = await _textService.getSurahText(widget.surah.number);
      if (mounted) {
        setState(() {
          _surahText = text;
          _loadingText = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingText = false);
    }
  }

  Future<void> _checkCached() async {
    final cached = await widget.audio.isCached(
      widget.controller.teacherReciter,
      widget.surah.number,
    );
    if (mounted) setState(() => _isCached = cached);
  }

  Future<void> _playOrToggle() async {
    if (widget.audio.activeSurahNumber == widget.surah.number &&
        widget.audio.isPlaying) {
      await widget.audio.togglePlayPause();
      if (mounted) setState(() {});
      return;
    }

    setState(() => _isLoadingAudio = true);
    try {
      await widget.audio.playSurah(
        reciter: widget.controller.teacherReciter,
        surahNumber: widget.surah.number,
        repeatCount: _repeatCount,
      );
      await widget.controller.recordSurahListened();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذّر تشغيل التلاوة الآن. تحقّق من الاتصال بالإنترنت.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingAudio = false);
    }
  }

  Future<void> _downloadForOffline() async {
    if (_isDownloading || _isCached) return;
    setState(() => _isDownloading = true);
    try {
      await widget.audio.downloadSurah(
        widget.controller.teacherReciter,
        widget.surah.number,
      );
      if (mounted) {
        setState(() => _isCached = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم حفظ ${widget.surah.fullName} للعمل أوفلاين ✓')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر التحميل، تأكد من توفر الإنترنت')),
        );
      }
    } finally {
      if (mounted) setState(() => _isDownloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final isNight = widget.controller.parental.isNightTheme;
        final memorized = widget.controller.activeProfile.memorizedSurahs
            .contains(widget.surah.number);
        final isPlayingThis = widget.audio.activeSurahNumber == widget.surah.number &&
            widget.audio.isPlaying;

        return Scaffold(
          body: KidsSkyBackground(
            isNight: isNight,
            child: SafeArea(
              child: Column(
                children: [
                  // Top Bar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                    child: Row(
                      children: [
                        IconButton.filledTonal(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.arrow_back_rounded),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            widget.surah.fullName,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: KidsTheme.textPrimary(isNight),
                            ),
                          ),
                        ),
                        IconButton.filledTonal(
                          tooltip: _isCached ? 'محفوظة أوفلاين' : 'تحميل أوفلاين',
                          onPressed: _isCached || _isDownloading ? null : _downloadForOffline,
                          icon: _isDownloading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : Icon(
                                  _isCached
                                      ? Icons.offline_pin_rounded
                                      : Icons.download_rounded,
                                  color: _isCached ? const Color(0xFF059669) : null,
                                ),
                        ),
                      ],
                    ),
                  ),

                  // Surah Text in Large Uthmanic HAFS Font
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: KidsTheme.cardSurface(isNight),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: const Color(0xFF10B981).withValues(alpha: 0.35),
                          width: 2,
                        ),
                      ),
                      child: _loadingText
                          ? const Center(child: CircularProgressIndicator())
                          : _surahText == null
                              ? Center(
                                  child: Text(
                                    'استمع للسورة الآن عبر المصحف المعلّم، وسيظهر النص عند توفر الإنترنت لحفظه تلقائياً.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: KidsTheme.textPrimary(isNight),
                                      height: 1.6,
                                    ),
                                  ),
                                )
                              : SingleChildScrollView(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      if (widget.surah.number != 1 &&
                                          widget.surah.number != 9)
                                        const Padding(
                                          padding: EdgeInsets.only(bottom: 12),
                                          child: Text(
                                            'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontFamily: 'UthmanicHafs',
                                              fontSize: 26,
                                              color: Color(0xFF059669),
                                              height: 1.8,
                                            ),
                                          ),
                                        ),
                                      RichText(
                                        textAlign: TextAlign.justify,
                                        textDirection: TextDirection.rtl,
                                        text: TextSpan(
                                          children: [
                                            for (final a in _surahText!.ayahs) ...[
                                              TextSpan(
                                                text: '${a.text} ',
                                                style: TextStyle(
                                                  fontFamily: 'UthmanicHafs',
                                                  fontSize: 28,
                                                  height: 2.0,
                                                  color: KidsTheme.textPrimary(isNight),
                                                ),
                                              ),
                                              TextSpan(
                                                text: '﴿${SurahText.toArabicDigits(a.numberInSurah)}﴾  ',
                                                style: TextStyle(
                                                  fontSize: 20,
                                                  fontWeight: FontWeight.w700,
                                                  height: 2.0,
                                                  color: isNight
                                                      ? const Color(0xFFFDE68A)
                                                      : const Color(0xFF059669),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                    ),
                  ),

                  // Audio Controls + Repeat (1x / 3x / 5x) + Memorized Button
                  Container(
                    margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: KidsTheme.cardSurface(isNight),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (final r in [1, 3, 5])
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: ChoiceChip(
                                  label: Text(
                                    'تكرار $r×',
                                    style: const TextStyle(fontWeight: FontWeight.w800),
                                  ),
                                  selected: _repeatCount == r,
                                  onSelected: (_) {
                                    setState(() => _repeatCount = r);
                                    widget.audio.setRepeatCount(r);
                                  },
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF059669),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 13),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                onPressed: _isLoadingAudio ? null : _playOrToggle,
                                icon: _isLoadingAudio
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Icon(
                                        isPlayingThis
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        size: 24,
                                      ),
                                label: Text(
                                  isPlayingThis ? 'إيقاف مؤقت' : 'استمع وردّد',
                                  style: const TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: memorized
                                      ? const Color(0xFFF59E0B)
                                      : const Color(0xFFEAB308).withValues(alpha: 0.22),
                                  foregroundColor: memorized
                                      ? Colors.white
                                      : const Color(0xFF92400E),
                                  padding: const EdgeInsets.symmetric(vertical: 13),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                onPressed: () async {
                                  await widget.controller
                                      .toggleMemorizedSurah(widget.surah.number);
                                  if (!context.mounted) return;
                                  if (!memorized) {
                                    KidsVoiceService.playSparkle();
                                    KidsConfettiOverlay.show(
                                      context,
                                      praiseMessage:
                                          'ما شاء الله يا بطل! حصلت على 3 نجوم جديدة ⭐',
                                    );
                                  } else {
                                    KidsVoiceService.playPop();
                                  }
                                },
                                icon: Icon(
                                  memorized ? Icons.star_rounded : Icons.star_outline_rounded,
                                  size: 22,
                                ),
                                label: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    memorized ? 'تم الحفظ' : 'حفظت هذه السورة',
                                    style: const TextStyle(fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
