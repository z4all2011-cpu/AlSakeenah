import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/kids_data.dart';
import '../services/kids_storage_service.dart';
import '../services/kids_voice_service.dart';
import '../theme/kids_theme.dart';

/// منطق نقي وقابل للاختبار لتقطيع وحلّ بازل القصص لجميع المستويات
/// (`2×2`، `3×2`، `3×3`، `4×3`، `4×4`).
class KidsPuzzleBoardLogic {
  final int rows;
  final int cols;
  final List<int?> placedPieces; // طوله rows * cols، القيمة = pieceId أو null
  final List<int> trayPieces; // القطع المتبقية في الشريط
  int movesCount = 0;

  KidsPuzzleBoardLogic._({
    required this.rows,
    required this.cols,
    required this.placedPieces,
    required this.trayPieces,
  });

  int get totalPieces => rows * cols;
  int get placedCount => placedPieces.where((p) => p != null).length;
  bool get isSolved => placedCount == totalPieces;

  /// للبطل الصغير: نجمة إضافية عند إتمام البازل بأقل من 1.5× عدد القطع.
  bool get earnedEfficiencyBonus =>
      isSolved && movesCount <= (totalPieces * 1.5).ceil();

  factory KidsPuzzleBoardLogic.create({
    required int rows,
    required int cols,
    math.Random? random,
  }) {
    final total = rows * cols;
    final tray = List<int>.generate(total, (i) => i);
    tray.shuffle(random ?? math.Random());
    // Ensure non-trivial initial tray order
    if (total > 1 && tray.first == 0) {
      final tmp = tray[0];
      tray[0] = tray[1];
      tray[1] = tmp;
    }
    return KidsPuzzleBoardLogic._(
      rows: rows,
      cols: cols,
      placedPieces: List<int?>.filled(total, null),
      trayPieces: tray,
    );
  }

  /// يحاول وضع القطعة [pieceId] في الخانة [slotIndex].
  /// يُعيد true إذا تطابقت القطعة مع مكانها الصحيح.
  bool tryPlacePiece(int pieceId, int slotIndex) {
    if (slotIndex < 0 || slotIndex >= totalPieces) return false;
    if (placedPieces[slotIndex] != null) return false;
    movesCount += 1;
    if (pieceId == slotIndex) {
      placedPieces[slotIndex] = pieceId;
      trayPieces.remove(pieceId);
      return true;
    }
    return false;
  }

  /// تثبيت مغناطيسي فوري للبرعم الصغير (2–4 سنوات): يثبّت القطعة تلقائياً في مكانها الصحيح.
  bool magneticSnapPiece(int pieceId) {
    if (!trayPieces.contains(pieceId)) return false;
    return tryPlacePiece(pieceId, pieceId);
  }
}

/// شاشة معرض «بازل القصص» (8 قصص قرآنية ونبوية مبهجة).
class KidsStoryPuzzleScreen extends StatelessWidget {
  final KidsController controller;

  const KidsStoryPuzzleScreen({super.key, required this.controller});

  static Future<void> open(BuildContext context, KidsController controller) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => KidsStoryPuzzleScreen(controller: controller),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final isNight = controller.parental.isNightTheme;
        final profile = controller.activeProfile;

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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'بازل القصص',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: KidsTheme.textPrimary(isNight),
                                ),
                              ),
                              Text(
                                'أكمل الصورة لتسمع قصتها • ${profile.level.arabicTitle}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: KidsTheme.textPrimary(isNight)
                                      .withValues(alpha: 0.82),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0EA5E9),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            '${profile.completedPuzzles.length} / ${KidsData.storyPuzzles.length} ⭐',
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
                  Expanded(
                    child: GridView.builder(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 22),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 0.84,
                      ),
                      itemCount: KidsData.storyPuzzles.length,
                      itemBuilder: (context, idx) {
                        final story = KidsData.storyPuzzles[idx];
                        final done = profile.completedPuzzles.contains(story.id);
                        final (rows, cols) = profile.level.puzzleGridForStory(idx);

                        return Material(
                          color: KidsTheme.cardSurface(isNight),
                          borderRadius: BorderRadius.circular(20),
                          clipBehavior: Clip.antiAlias,
                          elevation: 4,
                          child: InkWell(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => _KidsPuzzlePlayScreen(
                                    story: story,
                                    storyIndex: idx,
                                    controller: controller,
                                  ),
                                ),
                              );
                            },
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Image.asset(
                                        story.assetPath,
                                        fit: BoxFit.cover,
                                      ),
                                      Positioned(
                                        top: 8,
                                        left: 8,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withValues(alpha: 0.62),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            '$rows×$cols',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (done)
                                        Positioned(
                                          top: 8,
                                          right: 8,
                                          child: Container(
                                            padding: const EdgeInsets.all(4),
                                            decoration: const BoxDecoration(
                                              color: Color(0xFF10B981),
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                              Icons.star_rounded,
                                              color: Color(0xFFFDE047),
                                              size: 16,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 9),
                                  child: Text(
                                    story.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      height: 1.25,
                                      color: KidsTheme.textPrimary(isNight),
                                    ),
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

class _KidsPuzzlePlayScreen extends StatefulWidget {
  final KidsStoryPuzzle story;
  final int storyIndex;
  final KidsController controller;

  const _KidsPuzzlePlayScreen({
    required this.story,
    required this.storyIndex,
    required this.controller,
  });

  @override
  State<_KidsPuzzlePlayScreen> createState() => _KidsPuzzlePlayScreenState();
}

class _KidsPuzzlePlayScreenState extends State<_KidsPuzzlePlayScreen> {
  late KidsPuzzleBoardLogic _board;
  int? _selectedTrayPiece;
  bool _showHintOverlay = false;

  @override
  void initState() {
    super.initState();
    final (rows, cols) =
        widget.controller.activeProfile.level.puzzleGridForStory(widget.storyIndex);
    _board = KidsPuzzleBoardLogic.create(rows: rows, cols: cols);
  }

  void _onTapTrayPiece(int pieceId) {
    final level = widget.controller.activeProfile.level;
    if (level.hasMagneticSnapAndShadow) {
      // Toddler-friendly magnetic snap on 1 tap!
      final snapped = _board.magneticSnapPiece(pieceId);
      if (snapped) {
        KidsVoiceService.playSnap();
        setState(() => _selectedTrayPiece = null);
        _checkSolved();
      }
      return;
    }
    setState(() {
      _selectedTrayPiece = (_selectedTrayPiece == pieceId) ? null : pieceId;
    });
  }

  void _onPlaceInSlot(int pieceId, int slotIndex) {
    final matched = _board.tryPlacePiece(pieceId, slotIndex);
    setState(() {
      if (matched) _selectedTrayPiece = null;
    });
    if (matched) {
      HapticFeedback.mediumImpact();
      KidsVoiceService.playSnap();
      _checkSolved();
    } else {
      HapticFeedback.lightImpact();
      KidsVoiceService.playPop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(milliseconds: 900),
          content: Text('حاول مكاناً آخر يا بطل!'),
        ),
      );
    }
  }

  Future<void> _checkSolved() async {
    if (!_board.isSolved) return;
    KidsVoiceService.playSparkle();
    if (mounted) {
      KidsConfettiOverlay.show(
        context,
        praiseMessage: 'أبدعت يا بطل! اكتملت القصة ⭐✨',
      );
    }
    final bonus = widget.controller.activeProfile.level.awardsMoveBonusStar &&
        _board.earnedEfficiencyBonus;
    await widget.controller.markPuzzleCompleted(
      widget.story.id,
      bonusMoveStar: bonus,
    );
    if (!mounted) return;
    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;
    await _StoryReaderSheet.show(
      context,
      story: widget.story,
      isNight: widget.controller.parental.isNightTheme,
      earnedBonusStar: bonus,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isNight = widget.controller.parental.isNightTheme;
    final level = widget.controller.activeProfile.level;

    return Scaffold(
      body: KidsSkyBackground(
        isNight: isNight,
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: Row(
                  children: [
                    IconButton.filledTonal(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FittedBox(
                        alignment: AlignmentDirectional.centerStart,
                        fit: BoxFit.scaleDown,
                        child: Text(
                          widget.story.title,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: KidsTheme.textPrimary(isNight),
                          ),
                        ),
                      ),
                    ),
                    if (level.hasOptionalHint)
                      IconButton.filledTonal(
                        tooltip: 'تلميح الصورة',
                        onPressed: () {
                          setState(() => _showHintOverlay = true);
                          Future<void>.delayed(const Duration(seconds: 2), () {
                            if (mounted) setState(() => _showHintOverlay = false);
                          });
                        },
                        icon: const Icon(Icons.lightbulb_outline_rounded),
                      ),
                    if (level.awardsMoveBonusStar)
                      Container(
                        margin: const EdgeInsetsDirectional.only(start: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'حركات: ${_board.movesCount}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Helper Tip inside a clean legible pill (never obscured by sky clouds!)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: KidsTheme.cardSurface(isNight).withValues(alpha: 0.90),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _board.isSolved
                        ? 'رائع يا بطل! اكتملت الصورة ✨'
                        : level.hasMagneticSnapAndShadow
                            ? 'اضغط على أي قطعة لتطير وتثبت في مكانها!'
                            : 'اسحب القطعة إلى رقمها الصحيح أو اضغط عليها ثم اضغط الخانة',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w800,
                      color: KidsTheme.textPrimary(isNight),
                    ),
                  ),
                ),
              ),

              // Square Puzzle Board (warm contrasting surface + visible crisp gridlines & slot numbers!)
              Expanded(
                flex: 3,
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1.0,
                    child: Container(
                      margin: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isNight
                            ? const Color(0xFF172844)
                            : const Color(0xFFFFF8EB),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: _board.isSolved
                              ? const Color(0xFFF59E0B)
                              : widget.story.accentColor,
                          width: _board.isSolved ? 4 : 3,
                        ),
                        boxShadow: [
                          if (_board.isSolved)
                            BoxShadow(
                              color: const Color(0xFFF59E0B).withValues(alpha: 0.55),
                              blurRadius: 24,
                              spreadRadius: 3,
                            ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          // Subtle shadow guide (24% for toddlers, 10% faint guide for older kids, 58% on hint)
                          Opacity(
                            opacity: _showHintOverlay
                                ? 0.58
                                : level.hasMagneticSnapAndShadow
                                    ? 0.25
                                    : 0.11,
                            child: Image.asset(
                              widget.story.assetPath,
                              fit: BoxFit.cover,
                            ),
                          ),
                          // Grid of Slots (LTR so visual image slices align cleanly!)
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Column(
                              children: List.generate(_board.rows, (r) {
                                return Expanded(
                                  child: Row(
                                    children: List.generate(_board.cols, (c) {
                                      final slotIndex = r * _board.cols + c;
                                      final placedId = _board.placedPieces[slotIndex];
                                      return Expanded(
                                        child: DragTarget<int>(
                                          onAcceptWithDetails: (details) =>
                                              _onPlaceInSlot(details.data, slotIndex),
                                          builder: (context, candidate, _) {
                                            final hovering = candidate.isNotEmpty;
                                            return GestureDetector(
                                              onTap: placedId == null &&
                                                      _selectedTrayPiece != null
                                                  ? () => _onPlaceInSlot(
                                                        _selectedTrayPiece!,
                                                        slotIndex,
                                                      )
                                                  : null,
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  color: hovering
                                                      ? const Color(0xFFF59E0B)
                                                          .withValues(alpha: 0.22)
                                                      : Colors.transparent,
                                                  border: _board.isSolved
                                                      ? null
                                                      : Border.all(
                                                          color: hovering
                                                              ? const Color(0xFFF59E0B)
                                                              : widget.story.accentColor
                                                                  .withValues(alpha: 0.45),
                                                          width: hovering ? 2.6 : 1.4,
                                                        ),
                                                ),
                                                child: placedId != null
                                                    ? _PuzzleSliceWidget(
                                                        assetPath:
                                                            widget.story.assetPath,
                                                        rows: _board.rows,
                                                        cols: _board.cols,
                                                        pieceIndex: placedId,
                                                      )
                                                    : Center(
                                                        child: Container(
                                                          padding: const EdgeInsets.symmetric(
                                                            horizontal: 6,
                                                            vertical: 2,
                                                          ),
                                                          decoration: BoxDecoration(
                                                            color: (isNight
                                                                    ? Colors.black
                                                                    : Colors.white)
                                                                .withValues(alpha: 0.65),
                                                            borderRadius:
                                                                BorderRadius.circular(8),
                                                          ),
                                                          child: Text(
                                                            '${slotIndex + 1}',
                                                            style: TextStyle(
                                                              fontSize: 11,
                                                              fontWeight: FontWeight.w800,
                                                              color: widget
                                                                  .story.accentColor,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                              ),
                                            );
                                          },
                                        ),
                                      );
                                    }),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Bottom Pieces Tray OR Re-open Story Button
              if (_board.isSolved)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFF59E0B),
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    onPressed: () => _StoryReaderSheet.show(
                      context,
                      story: widget.story,
                      isNight: isNight,
                      earnedBonusStar: false,
                    ),
                    icon: const Icon(Icons.auto_stories_rounded, size: 22),
                    label: const Text(
                      'اقرأ واستمع للقصة الآن ⭐',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                )
              else
                Container(
                  height: 112,
                  margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: KidsTheme.cardSurface(isNight),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _board.trayPieces.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, idx) {
                      final pieceId = _board.trayPieces[idx];
                      final isSelected = _selectedTrayPiece == pieceId;
                      final pieceWidget = Container(
                        width: 86,
                        height: 86,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFFF59E0B)
                                : widget.story.accentColor,
                            width: isSelected ? 3.5 : 2,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: _PuzzleSliceWidget(
                          assetPath: widget.story.assetPath,
                          rows: _board.rows,
                          cols: _board.cols,
                          pieceIndex: pieceId,
                        ),
                      );

                      return Draggable<int>(
                        data: pieceId,
                        feedback: Material(
                          color: Colors.transparent,
                          child: Transform.scale(scale: 1.08, child: pieceWidget),
                        ),
                        childWhenDragging: Opacity(opacity: 0.3, child: pieceWidget),
                        child: GestureDetector(
                          onTap: () => _onTapTrayPiece(pieceId),
                          child: pieceWidget,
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
  }
}

/// يقصّ قطعة واحدة بدقة من صورة القصة الأصلية بدون إعادة ترميز أو استهلاك ذاكرة إضافي.
class _PuzzleSliceWidget extends StatelessWidget {
  final String assetPath;
  final int rows;
  final int cols;
  final int pieceIndex;

  const _PuzzleSliceWidget({
    required this.assetPath,
    required this.rows,
    required this.cols,
    required this.pieceIndex,
  });

  @override
  Widget build(BuildContext context) {
    final row = pieceIndex ~/ cols;
    final col = pieceIndex % cols;
    final alignX = cols > 1 ? -1.0 + (2.0 * col / (cols - 1)) : 0.0;
    final alignY = rows > 1 ? -1.0 + (2.0 * row / (rows - 1)) : 0.0;

    return ClipRect(
      child: FractionallySizedBox(
        alignment: Alignment(alignX, alignY),
        widthFactor: cols.toDouble(),
        heightFactor: rows.toDouble(),
        child: Image.asset(
          assetPath,
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}

/// نافذة قراءة القصة صوتياً جملةً بجملة مع تظليل الجملة المقروءة + بطاقة «ماذا تعلّمنا؟».
class _StoryReaderSheet extends StatefulWidget {
  final KidsStoryPuzzle story;
  final bool isNight;
  final bool earnedBonusStar;

  const _StoryReaderSheet({
    required this.story,
    required this.isNight,
    required this.earnedBonusStar,
  });

  static Future<void> show(
    BuildContext context, {
    required KidsStoryPuzzle story,
    required bool isNight,
    required bool earnedBonusStar,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Theme(
        data: KidsTheme.themeData(isNight),
        child: _StoryReaderSheet(
          story: story,
          isNight: isNight,
          earnedBonusStar: earnedBonusStar,
        ),
      ),
    );
  }

  @override
  State<_StoryReaderSheet> createState() => _StoryReaderSheetState();
}

class _StoryReaderSheetState extends State<_StoryReaderSheet> {
  int _activeSentenceIdx = -1;
  bool _isReading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startReading());
  }

  @override
  void dispose() {
    _isReading = false;
    KidsVoiceService.stop();
    super.dispose();
  }

  Future<void> _startReading() async {
    if (_isReading) return;
    setState(() {
      _isReading = true;
      _activeSentenceIdx = 0;
    });
    await KidsVoiceService.speakSequence(
      [...widget.story.sentences, 'مَاذَا تَعَلَّمْنَا؟ ${widget.story.lesson}'],
      voiceKeys: [
        for (var i = 0; i < widget.story.sentences.length; i++)
          '${widget.story.voiceKey}_${(i + 1).toString().padLeft(2, '0')}',
        '${widget.story.voiceKey}_lesson',
      ],
      isActive: () => mounted && _isReading,
      onSentenceStart: (idx) {
        if (mounted) setState(() => _activeSentenceIdx = idx);
      },
      onArabicUnavailable: () {
        if (mounted) KidsVoiceService.showArabicVoiceGuidance(context);
      },
      onFinished: () {
        if (mounted) {
          setState(() {
            _isReading = false;
            _activeSentenceIdx = -1;
          });
        }
      },
    );
  }

  Future<void> _stopReading() async {
    setState(() {
      _isReading = false;
      _activeSentenceIdx = -1;
    });
    await KidsVoiceService.stop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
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
                    color: cs.onSurface.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.auto_awesome_rounded, color: Color(0xFFF59E0B), size: 28),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.story.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton.filledTonal(
                    onPressed: _isReading ? _stopReading : _startReading,
                    icon: Icon(
                      _isReading ? Icons.stop_rounded : Icons.volume_up_rounded,
                    ),
                  ),
                ],
              ),
              if (widget.earnedBonusStar)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'مبارك يا بطل! حصلت على نجمة سرعة إضافية ⭐',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: const Color(0xFFD97706),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                  height: 170,
                  child: Image.asset(widget.story.assetPath, fit: BoxFit.cover),
                ),
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < widget.story.sentences.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: _activeSentenceIdx == i
                        ? widget.story.accentColor.withValues(alpha: 0.18)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: _activeSentenceIdx == i
                        ? Border.all(color: widget.story.accentColor)
                        : null,
                  ),
                  child: Text(
                    widget.story.sentences[i],
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontSize: 18,
                      fontWeight:
                          _activeSentenceIdx == i ? FontWeight.w800 : FontWeight.w600,
                      height: 1.7,
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              // Lesson Card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _activeSentenceIdx == widget.story.sentences.length
                        ? const Color(0xFF10B981)
                        : const Color(0xFF10B981).withValues(alpha: 0.45),
                    width: 1.6,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'ماذا تعلّمنا؟ 🌟',
                      style: TextStyle(
                        color: Color(0xFF059669),
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.story.lesson,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'أحسنت! العودة للقصص ⭐',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
