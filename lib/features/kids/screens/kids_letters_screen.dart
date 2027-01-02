import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/kids_data.dart';
import '../services/kids_storage_service.dart';
import '../services/kids_voice_service.dart';
import '../theme/kids_theme.dart';

/// لوحة «الحروف المضيئة» (28 حرفاً عربياً بأزرار ملونة كبيرة، مخصّصة لعمر 2–4+):
/// - ارتداد لطيف للزر (AnimatedScale) + لمعان نجوم + نطق فوري للحرف والكلمة.
class KidsLettersScreen extends StatefulWidget {
  final KidsController controller;

  const KidsLettersScreen({super.key, required this.controller});

  static Future<void> open(BuildContext context, KidsController controller) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => KidsLettersScreen(controller: controller),
      ),
    );
  }

  @override
  State<KidsLettersScreen> createState() => _KidsLettersScreenState();
}

class _KidsLettersScreenState extends State<KidsLettersScreen> {
  KidsLetterItem _selected = KidsData.arabicLetters.first;
  String? _bouncingLetter;

  @override
  void dispose() {
    KidsVoiceService.stop();
    super.dispose();
  }

  Future<void> _onTapLetter(KidsLetterItem item) async {
    setState(() {
      _selected = item;
      _bouncingLetter = item.letter;
    });
    Future<void>.delayed(const Duration(milliseconds: 220), () {
      if (mounted && _bouncingLetter == item.letter) {
        setState(() => _bouncingLetter = null);
      }
    });

    HapticFeedback.selectionClick();
    KidsVoiceService.playPop();
    final newlyExplored = await widget.controller.markLetterExplored(item.letter);
    if (newlyExplored && mounted) {
      KidsVoiceService.playSparkle();
      KidsConfettiOverlay.show(context);
    }
    await KidsVoiceService.speak(
      item.sentence,
      voiceKey: item.voiceKey,
      onArabicUnavailable: () {
        if (mounted) KidsVoiceService.showArabicVoiceGuidance(context);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final isNight = widget.controller.parental.isNightTheme;
        final explored = widget.controller.activeProfile.exploredLetters;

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
                            'الحروف المضيئة',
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
                            color: const Color(0xFF8B5CF6),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            '${explored.length} / 28 ⭐',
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

                  // Spotlight Card for currently tapped letter
                  GestureDetector(
                    onTap: () => _onTapLetter(_selected),
                    child: Container(
                      margin: const EdgeInsets.fromLTRB(14, 2, 14, 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            _selected.color,
                            _selected.color.withValues(alpha: 0.78),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: _selected.color.withValues(alpha: 0.35),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 78,
                            height: 78,
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Image.asset(
                              _selected.assetPath,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => Center(
                                child: Text(
                                  _selected.emoji,
                                  style: const TextStyle(fontSize: 34),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.24),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        _selected.letter,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 22,
                                          fontWeight: FontWeight.w900,
                                          height: 1.1,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _selected.word,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 21,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _selected.sentence,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.92),
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.volume_up_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 28 Arabic Letters Grid (4 columns)
                  Expanded(
                    child: GridView.builder(
                      padding: const EdgeInsets.fromLTRB(14, 2, 14, 20),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 4,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                        childAspectRatio: 0.80,
                      ),
                      itemCount: KidsData.arabicLetters.length,
                      itemBuilder: (context, idx) {
                        final item = KidsData.arabicLetters[idx];
                        final isExplored = explored.contains(item.letter);
                        final isBouncing = _bouncingLetter == item.letter;

                        return GestureDetector(
                          onTap: () => _onTapLetter(item),
                          child: AnimatedScale(
                            scale: isBouncing ? 1.12 : 1.0,
                            duration: const Duration(milliseconds: 160),
                            curve: Curves.elasticOut,
                            child: Container(
                              padding: const EdgeInsets.only(bottom: 4),
                              decoration: BoxDecoration(
                                color: item.color.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: item.color,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isExplored
                                        ? const Color(0xFFFDE047)
                                        : Colors.white.withValues(alpha: 0.3),
                                    width: isExplored ? 2.2 : 1.2,
                                  ),
                                ),
                                child: Stack(
                                  children: [
                                    if (isExplored)
                                      const Positioned(
                                        top: 4,
                                        left: 4,
                                        child: Icon(
                                          Icons.auto_awesome_rounded,
                                          color: Color(0xFFFDE047),
                                          size: 13,
                                        ),
                                      ),
                                    Center(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                          vertical: 3,
                                        ),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              width: 36,
                                              height: 36,
                                              padding: const EdgeInsets.all(2),
                                              decoration: BoxDecoration(
                                                color: Colors.white.withValues(alpha: 0.92),
                                                borderRadius: BorderRadius.circular(10),
                                              ),
                                              child: Image.asset(
                                                item.assetPath,
                                                fit: BoxFit.contain,
                                                errorBuilder: (_, _, _) => Center(
                                                  child: Text(
                                                    item.emoji,
                                                    style: const TextStyle(
                                                      fontSize: 18,
                                                      height: 1.0,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              item.letter,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 21,
                                                fontWeight: FontWeight.w900,
                                                height: 1.05,
                                              ),
                                            ),
                                            FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Text(
                                                item.word,
                                                maxLines: 1,
                                                style: TextStyle(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.95),
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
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
