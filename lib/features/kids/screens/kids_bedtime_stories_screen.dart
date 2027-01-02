import 'package:flutter/material.dart';
import '../data/kids_bedtime_stories_data.dart';
import '../services/kids_storage_service.dart';
import '../services/kids_voice_service.dart';
import '../theme/kids_theme.dart';

/// مكتبة «قصص قبل النوم» (20 قصة قصيرة مشكولة وهادفة — أوفلاين 100%):
/// - مصنّفة بين قصص الأنبياء والصحابة والآداب اليومية.
/// - تفتح شاشة القراءة تلقائياً بمظهر ليلي دافئ ومريح للعين مع تبديل النهار وتكبير/تصغير الخط،
///   الاستماع عبر KidsVoiceService، بطاقة «ماذا تعلّمنا؟» (3 نقاط)، وزر «أتممت القصة ⭐».
class KidsBedtimeStoriesScreen extends StatefulWidget {
  final KidsController controller;

  const KidsBedtimeStoriesScreen({super.key, required this.controller});

  static Future<void> open(BuildContext context, KidsController controller) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => KidsBedtimeStoriesScreen(controller: controller),
      ),
    );
  }

  @override
  State<KidsBedtimeStoriesScreen> createState() =>
      _KidsBedtimeStoriesScreenState();
}

class _KidsBedtimeStoriesScreenState extends State<KidsBedtimeStoriesScreen> {
  KidsStoryCategory? _selectedCategory;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final isNight = widget.controller.parental.isNightTheme;
        final completed =
            widget.controller.activeProfile.completedBedtimeStories;
        final stories = _selectedCategory == null
            ? KidsBedtimeStoriesData.stories
            : KidsBedtimeStoriesData.stories
                .where((s) => s.category == _selectedCategory)
                .toList();

        return Scaffold(
          body: KidsSkyBackground(
            isNight: isNight,
            child: SafeArea(
              child: Column(
                children: [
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
                            'قصص قبل النوم',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: KidsTheme.textPrimary(isNight),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF6366F1),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            '${completed.length} / ${KidsBedtimeStoriesData.stories.length} ⭐',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Category Filter Chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: const Text('الكل (20)'),
                          selected: _selectedCategory == null,
                          onSelected: (_) =>
                              setState(() => _selectedCategory = null),
                        ),
                        const SizedBox(width: 8),
                        for (final cat in KidsStoryCategory.values) ...[
                          ChoiceChip(
                            avatar: Image.asset(
                              cat.assetPath,
                              width: 22,
                              height: 22,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const SizedBox.shrink(),
                            ),
                            label: Text(cat.arabicTitle),
                            selected: _selectedCategory == cat,
                            onSelected: (_) =>
                                setState(() => _selectedCategory = cat),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),

                  // Stories List
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 2, 14, 24),
                      itemCount: stories.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, idx) {
                        final story = stories[idx];
                        final isDone = completed.contains(story.id);
                        return Material(
                          color: KidsTheme.cardSurface(isNight),
                          borderRadius: BorderRadius.circular(20),
                          elevation: 2,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () {
                              KidsVoiceService.playPop();
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => _BedtimeStoryReaderScreen(
                                    story: story,
                                    controller: widget.controller,
                                  ),
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  Container(
                                    width: 54,
                                    height: 54,
                                    padding: const EdgeInsets.all(5),
                                    decoration: BoxDecoration(
                                      color: story.accentColor
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Image.asset(
                                      story.category.assetPath,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, _, _) => Icon(
                                        story.icon,
                                        color: story.accentColor,
                                        size: 26,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          story.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w800,
                                            color:
                                                KidsTheme.textPrimary(isNight),
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${story.category.arabicTitle} • ${story.readMinutes} دقائق',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: KidsTheme.textPrimary(isNight)
                                                .withValues(alpha: 0.72),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    isDone
                                        ? Icons.star_rounded
                                        : Icons.menu_book_rounded,
                                    color: isDone
                                        ? const Color(0xFFF59E0B)
                                        : story.accentColor,
                                    size: 26,
                                  ),
                                ],
                              ),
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

class _BedtimeStoryReaderScreen extends StatefulWidget {
  final KidsBedtimeStory story;
  final KidsController controller;

  const _BedtimeStoryReaderScreen({
    required this.story,
    required this.controller,
  });

  @override
  State<_BedtimeStoryReaderScreen> createState() =>
      _BedtimeStoryReaderScreenState();
}

class _BedtimeStoryReaderScreenState extends State<_BedtimeStoryReaderScreen> {
  // Warm calm bedtime night reading mode by default!
  bool _warmNightMode = true;
  double _fontSize = 19.5;
  bool _isListening = false;
  int _activeParagraphIdx = -1;

  @override
  void dispose() {
    _isListening = false;
    KidsVoiceService.stop();
    super.dispose();
  }

  Future<void> _toggleListen() async {
    if (_isListening) {
      setState(() {
        _isListening = false;
        _activeParagraphIdx = -1;
      });
      await KidsVoiceService.stop();
      return;
    }

    setState(() {
      _isListening = true;
      _activeParagraphIdx = 0;
    });
    final allLines = [
      ...widget.story.paragraphs,
      'مَاذَا تَعَلَّمْنَا؟ ${widget.story.lessons.join('، ')}',
    ];
    final voiceKeys = [
      for (var i = 0; i < widget.story.paragraphs.length; i++)
        '${widget.story.voiceKey}_${(i + 1).toString().padLeft(2, '0')}',
      '${widget.story.voiceKey}_lesson',
    ];
    await KidsVoiceService.speakSequence(
      allLines,
      voiceKeys: voiceKeys,
      isActive: () => mounted && _isListening,
      onSentenceStart: (idx) {
        if (mounted) setState(() => _activeParagraphIdx = idx);
      },
      onArabicUnavailable: () {
        if (mounted) KidsVoiceService.showArabicVoiceGuidance(context);
      },
      onFinished: () {
        if (mounted) {
          setState(() {
            _isListening = false;
            _activeParagraphIdx = -1;
          });
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = _warmNightMode
        ? const Color(0xFF0E1729)
        : const Color(0xFFFFFBF2);
    final cardBg = _warmNightMode
        ? const Color(0xFF162238)
        : Colors.white;
    final textColor = _warmNightMode
        ? const Color(0xFFF3EFE6)
        : const Color(0xFF1E293B);
    final accentGold = _warmNightMode
        ? const Color(0xFFFDE68A)
        : const Color(0xFFB45309);
    final isDone = widget.controller.activeProfile.completedBedtimeStories
        .contains(widget.story.id);

    return Theme(
      data: KidsTheme.themeData(_warmNightMode),
      child: Scaffold(
        backgroundColor: bg,
        body: Stack(
          children: [
            if (_warmNightMode)
              Positioned.fill(
                child: CustomPaint(painter: _BedtimeStarsPainter()),
              ),
            SafeArea(
              child: Column(
                children: [
            // Reader Toolbar (Back, Day/Night, A-, A+, Listen)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
              child: Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      widget.story.category.arabicTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: accentGold,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'تصغير الخط',
                          onPressed: () => setState(
                            () => _fontSize = (_fontSize - 2).clamp(15.0, 28.0),
                          ),
                          icon: Text(
                            'A-',
                            style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'تكبير الخط',
                          onPressed: () => setState(
                            () => _fontSize = (_fontSize + 2).clamp(15.0, 28.0),
                          ),
                          icon: Text(
                            'A+',
                            style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: _warmNightMode ? 'وضع القراءة النهاري' : 'وضع ما قبل النوم',
                    onPressed: () =>
                        setState(() => _warmNightMode = !_warmNightMode),
                    icon: Icon(
                      _warmNightMode
                          ? Icons.wb_sunny_rounded
                          : Icons.bedtime_rounded,
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFF6366F1),
                      foregroundColor: Colors.white,
                    ),
                    tooltip: _isListening ? 'إيقاف القراءة' : 'استمع للقصة',
                    onPressed: _toggleListen,
                    icon: Icon(
                      _isListening ? Icons.stop_rounded : Icons.volume_up_rounded,
                    ),
                  ),
                ],
              ),
            ),

            // Warm Story Content
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                children: [
                  Center(
                    child: KidsCrescentMascot(
                      size: 64,
                      sleeping: _warmNightMode,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.story.title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: accentGold,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (var i = 0; i < widget.story.paragraphs.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _activeParagraphIdx == i
                            ? const Color(0xFF6366F1).withValues(alpha: 0.25)
                            : cardBg,
                        borderRadius: BorderRadius.circular(18),
                        border: _activeParagraphIdx == i
                            ? Border.all(
                                color: const Color(0xFF818CF8),
                                width: 1.8,
                              )
                            : null,
                      ),
                      child: Text(
                        widget.story.paragraphs[i],
                        style: TextStyle(
                          color: textColor,
                          fontSize: _fontSize,
                          height: 1.95,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),

                  const SizedBox(height: 8),
                  // «ماذا تعلّمنا؟» Card (3 short bullet points)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _warmNightMode
                          ? const Color(0xFF1E293B)
                          : const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.55),
                        width: 1.6,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.lightbulb_rounded,
                              color: Color(0xFFF59E0B),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'ماذا تعلّمنا؟',
                              style: TextStyle(
                                color: accentGold,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        for (final lesson in widget.story.lessons)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  '⭐ ',
                                  style: TextStyle(fontSize: 14),
                                ),
                                Expanded(
                                  child: Text(
                                    lesson,
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 14.5,
                                      height: 1.5,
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

                  const SizedBox(height: 16),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: isDone
                          ? const Color(0xFF10B981)
                          : const Color(0xFFF59E0B),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    onPressed: () async {
                      KidsVoiceService.playSparkle();
                      await widget.controller
                          .markBedtimeStoryCompleted(widget.story.id);
                      if (!context.mounted) return;
                      KidsConfettiOverlay.show(
                        context,
                        praiseMessage: 'أحسنت يا بطل! نجمة جديدة وتصبح على خير 🌙⭐',
                      );
                      setState(() {});
                    },
                    icon: Icon(
                      isDone ? Icons.check_circle_rounded : Icons.star_rounded,
                    ),
                    label: Text(
                      isDone ? 'أتممت القصة ✓ ⭐' : 'أتممت القصة ⭐',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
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
  }
}

class _BedtimeStarsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0xFFFDE68A).withValues(alpha: 0.40);
    const coords = [
      Offset(0.08, 0.12),
      Offset(0.22, 0.08),
      Offset(0.78, 0.10),
      Offset(0.92, 0.18),
      Offset(0.14, 0.34),
      Offset(0.88, 0.42),
      Offset(0.06, 0.65),
      Offset(0.94, 0.72),
    ];
    for (var i = 0; i < coords.length; i++) {
      canvas.drawCircle(
        Offset(coords[i].dx * size.width, coords[i].dy * size.height),
        i.isEven ? 2.4 : 1.6,
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
