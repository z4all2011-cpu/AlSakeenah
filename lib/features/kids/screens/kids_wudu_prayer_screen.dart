import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/kids_data.dart';
import '../data/kids_wudu_prayer_data.dart';
import '../services/kids_storage_service.dart';
import '../services/kids_voice_service.dart';
import '../theme/kids_theme.dart';

/// منطق قابل للاختبار للعبة «رتّب خطوات الوضوء» (6 بطاقات أساسية بالترتيب الصحيح).
class KidsWuduOrderingLogic {
  final List<KidsWuduOrderCard> remaining;
  final List<KidsWuduOrderCard> placed;
  int mistakes = 0;

  KidsWuduOrderingLogic._({
    required this.remaining,
    required this.placed,
  });

  factory KidsWuduOrderingLogic.create([math.Random? random]) {
    final shuffled = List<KidsWuduOrderCard>.from(
      KidsWuduPrayerData.wuduOrderGameCards,
    )..shuffle(random ?? math.Random());
    if (shuffled.length > 1 && shuffled.first.orderIndex == 0) {
      final tmp = shuffled[0];
      shuffled[0] = shuffled[1];
      shuffled[1] = tmp;
    }
    return KidsWuduOrderingLogic._(remaining: shuffled, placed: []);
  }

  int get nextExpectedIndex => placed.length;
  bool get isSolved =>
      placed.length == KidsWuduPrayerData.wuduOrderGameCards.length;

  /// يحاول اختيار البطاقة التالية بالترتيب الصحيح.
  bool trySelectCard(KidsWuduOrderCard card) {
    if (isSolved || !remaining.contains(card)) return false;
    if (card.orderIndex == nextExpectedIndex) {
      remaining.remove(card);
      placed.add(card);
      return true;
    }
    mistakes += 1;
    return false;
  }
}

String _wuduArtAsset(String visualKey) {
  switch (visualKey) {
    case 'niyyah':
    case 'hands':
      return 'assets/kids/art/wudu_hands.webp';
    case 'mouth':
    case 'nose':
      return 'assets/kids/art/wudu_mouth_nose.webp';
    case 'face':
      return 'assets/kids/art/wudu_face.webp';
    case 'arms':
      return 'assets/kids/art/wudu_arms.webp';
    case 'head':
    case 'ears':
      return 'assets/kids/art/wudu_head.webp';
    default:
      return 'assets/kids/art/wudu_feet.webp';
  }
}

String _wuduOrderArtAsset(int orderIndex) {
  const map = [
    'assets/kids/art/wudu_hands.webp',
    'assets/kids/art/wudu_mouth_nose.webp',
    'assets/kids/art/wudu_face.webp',
    'assets/kids/art/wudu_arms.webp',
    'assets/kids/art/wudu_head.webp',
    'assets/kids/art/wudu_feet.webp',
  ];
  return map[orderIndex.clamp(0, map.length - 1)];
}

String _prayerArtAsset(String visualKey) {
  switch (visualKey) {
    case 'stand':
    case 'takbir':
    case 'qiyam':
      return 'assets/kids/art/prayer_qibla.webp';
    case 'ruku':
      return 'assets/kids/art/prayer_ruku.webp';
    case 'sujud':
      return 'assets/kids/art/prayer_sujud.webp';
    default:
      return 'assets/kids/art/prayer_taslim.webp';
  }
}

/// شاشة «الوضوء والصلاة» خطوة بخطوة (100% أوفلاين):
/// - تبويب 1: «كيف أتوضأ؟» (10 خطوات مرقمة برسوم قصصية WebP واضحة + نطق + لعبة رتّب الخطوات).
/// - تبويب 2: «كيف أصلّي؟» (ركعات الصلوات الخمس + 8 خطوات أساسية للصلاة).
class KidsWuduPrayerScreen extends StatefulWidget {
  final KidsController controller;

  const KidsWuduPrayerScreen({super.key, required this.controller});

  static Future<void> open(BuildContext context, KidsController controller) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => KidsWuduPrayerScreen(controller: controller),
      ),
    );
  }

  @override
  State<KidsWuduPrayerScreen> createState() => _KidsWuduPrayerScreenState();
}

class _KidsWuduPrayerScreenState extends State<KidsWuduPrayerScreen> {
  @override
  void dispose() {
    KidsVoiceService.stop();
    super.dispose();
  }

  void _speak(String text, {String? voiceKey}) {
    KidsVoiceService.playPop();
    KidsVoiceService.speak(
      text,
      voiceKey: voiceKey,
      onArabicUnavailable: () {
        if (mounted) KidsVoiceService.showArabicVoiceGuidance(context);
      },
    );
  }

  void _openOrderGame() {
    KidsVoiceService.playPop();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _WuduOrderGameScreen(controller: widget.controller),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final isNight = widget.controller.parental.isNightTheme;
        final wuduDone = widget.controller.activeProfile.wuduMastered;

        return DefaultTabController(
          length: 2,
          child: Scaffold(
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
                              'الوضوء والصلاة',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: KidsTheme.textPrimary(isNight),
                              ),
                            ),
                          ),
                          if (wuduDone)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF06B6D4),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Text(
                                'متقن الوضوء ⭐',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),

                    Container(
                      margin: const EdgeInsets.fromLTRB(14, 2, 14, 8),
                      decoration: BoxDecoration(
                        color: KidsTheme.cardSurface(isNight),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: TabBar(
                        dividerColor: Colors.transparent,
                        indicatorSize: TabBarIndicatorSize.tab,
                        indicator: BoxDecoration(
                          color: const Color(0xFF0EA5E9),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        labelColor: Colors.white,
                        unselectedLabelColor: KidsTheme.textPrimary(isNight),
                        labelStyle: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                        tabs: const [
                          Tab(text: 'كيف أتوضأ؟'),
                          Tab(text: 'كيف أصلّي؟'),
                        ],
                      ),
                    ),

                    Expanded(
                      child: TabBarView(
                        children: [
                          ListView(
                            padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                            children: [
                              for (final step in KidsWuduPrayerData.wuduSteps)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _StepStoryCard(
                                    number: step.number,
                                    title: step.title,
                                    detail: step.detail,
                                    dhikr: step.dhikr,
                                    color: step.color,
                                    isNight: isNight,
                                    assetPath: _wuduArtAsset(step.visualKey),
                                    onSpeak: () => _speak(
                                      '${step.title}. ${step.dhikr}',
                                      voiceKey: step.voiceKey,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFF0EA5E9), Color(0xFF0284C7)],
                                  ),
                                  borderRadius: BorderRadius.circular(22),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF0284C7).withValues(alpha: 0.3),
                                      blurRadius: 12,
                                      offset: const Offset(0, 5),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    const Row(
                                      children: [
                                        Icon(
                                          Icons.extension_rounded,
                                          color: Color(0xFFFEF08A),
                                          size: 28,
                                        ),
                                        SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'نشاط ممتع: رتّب خطوات الوضوء!',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 16.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'رتّب البطاقات الـ 6 بالترتيب الصحيح لتكسب نجمة ووسام «متقن الوضوء» ⭐',
                                      style: TextStyle(
                                        color: Colors.white.withValues(alpha: 0.94),
                                        fontSize: 13,
                                        height: 1.45,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: const Color(0xFFFDE047),
                                        foregroundColor: const Color(0xFF0F172A),
                                        padding: const EdgeInsets.symmetric(vertical: 12),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(14),
                                        ),
                                      ),
                                      onPressed: _openOrderGame,
                                      icon: const Icon(Icons.play_arrow_rounded),
                                      label: const Text(
                                        'ابدأ لعبة الترتيب الآن',
                                        style: TextStyle(fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          ListView(
                            padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                            children: [
                              Container(
                                padding: const EdgeInsets.all(14),
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color: KidsTheme.cardSurface(isNight),
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(
                                    color: const Color(0xFF10B981).withValues(alpha: 0.4),
                                    width: 1.8,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'عدد ركعات الصلوات الخمس',
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                        color: KidsTheme.textPrimary(isNight),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      alignment: WrapAlignment.spaceEvenly,
                                      children: KidsWuduPrayerData.fiveDailyPrayers
                                          .map((p) {
                                        return Container(
                                          width: 92,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: p.color.withValues(
                                              alpha: isNight ? 0.22 : 0.12,
                                            ),
                                            borderRadius: BorderRadius.circular(16),
                                            border: Border.all(
                                              color: p.color.withValues(alpha: 0.45),
                                            ),
                                          ),
                                          child: Column(
                                            children: [
                                              Icon(p.icon, color: p.color, size: 22),
                                              const SizedBox(height: 4),
                                              Text(
                                                p.name,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 13.5,
                                                  color: KidsTheme.textPrimary(isNight),
                                                ),
                                              ),
                                              Text(
                                                '${p.rakaat} ركعات',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 12,
                                                  color: p.color,
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ),
                              ),
                              for (final step in KidsWuduPrayerData.prayerSteps)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _StepStoryCard(
                                    number: step.number,
                                    title: step.title,
                                    detail: step.detail,
                                    dhikr: step.dhikr,
                                    color: step.color,
                                    isNight: isNight,
                                    assetPath: _prayerArtAsset(step.visualKey),
                                    onSpeak: () =>
                                        _speak('${step.title}. ${step.dhikr}'),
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
          ),
        );
      },
    );
  }
}

class _StepStoryCard extends StatelessWidget {
  final int number;
  final String title;
  final String detail;
  final String dhikr;
  final Color color;
  final bool isNight;
  final String assetPath;
  final VoidCallback onSpeak;

  const _StepStoryCard({
    required this.number,
    required this.title,
    required this.detail,
    required this.dhikr,
    required this.color,
    required this.isNight,
    required this.assetPath,
    required this.onSpeak,
  });

  @override
  Widget build(BuildContext context) {
    return KidsBouncyTap(
      onTap: onSpeak,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: KidsTheme.cardSurface(isNight),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: color.withValues(alpha: 0.40), width: 1.6),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.12),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset(
                    assetPath,
                    width: 60,
                    height: 60,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '$number',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: KidsTheme.textPrimary(isNight),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        detail,
                        style: TextStyle(
                          fontSize: 12.8,
                          height: 1.45,
                          color: KidsTheme.textPrimary(isNight)
                              .withValues(alpha: 0.82),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: isNight ? 0.28 : 0.16),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: color.withValues(alpha: 0.5),
                      width: 1.4,
                    ),
                  ),
                  child: Icon(Icons.volume_up_rounded, color: color, size: 22),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: color.withValues(alpha: isNight ? 0.18 : 0.11),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                dhikr,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  height: 1.6,
                  color: KidsTheme.textPrimary(isNight),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// لعبة «رتّب خطوات الوضوء» التفاعلية ببطاقات مصوّرة ملونة وخانات 1 ← 6 واهتزاز لطيف عند الخطأ.
class _WuduOrderGameScreen extends StatefulWidget {
  final KidsController controller;

  const _WuduOrderGameScreen({required this.controller});

  @override
  State<_WuduOrderGameScreen> createState() => _WuduOrderGameScreenState();
}

class _WuduOrderGameScreenState extends State<_WuduOrderGameScreen> {
  late KidsWuduOrderingLogic _game;
  String? _gentleHint;
  int? _shakingCardIdx;

  @override
  void initState() {
    super.initState();
    _game = KidsWuduOrderingLogic.create();
  }

  Future<void> _onTapCard(KidsWuduOrderCard card) async {
    final ok = _game.trySelectCard(card);
    if (ok) {
      KidsVoiceService.playSnap();
      HapticFeedback.mediumImpact();
      setState(() {
        _gentleHint = null;
        _shakingCardIdx = null;
      });
      if (_game.isSolved) {
        KidsVoiceService.playSparkle();
        if (mounted) {
          KidsConfettiOverlay.show(
            context,
            praiseMessage: 'ما شاء الله! وسام «متقن الوضوء» ⭐💧',
          );
        }
        await widget.controller.markWuduMastered();
        final praise = KidsData.praisePhrases.first;
        await KidsVoiceService.speak(praise.text, voiceKey: praise.voiceKey);
      } else if (mounted) {
        KidsConfettiOverlay.show(context, praiseMessage: 'أحسنت! خطوة صحيحة ✓');
      }
    } else {
      KidsVoiceService.playPop();
      HapticFeedback.lightImpact();
      final expected =
          KidsWuduPrayerData.wuduOrderGameCards[_game.nextExpectedIndex];
      setState(() {
        _shakingCardIdx = card.orderIndex;
        _gentleHint = 'تلميح لطيف: الخطوة رقم ${_game.nextExpectedIndex + 1} هي «${expected.shortHint}» 💧';
      });
      Future<void>.delayed(const Duration(milliseconds: 380), () {
        if (mounted && _shakingCardIdx == card.orderIndex) {
          setState(() => _shakingCardIdx = null);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNight = widget.controller.parental.isNightTheme;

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
                        'رتّب خطوات الوضوء',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: KidsTheme.textPrimary(isNight),
                        ),
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'إعادة اللعب',
                      onPressed: () {
                        KidsVoiceService.playPop();
                        setState(() {
                          _game = KidsWuduOrderingLogic.create();
                          _gentleHint = null;
                          _shakingCardIdx = null;
                        });
                      },
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                  children: [
                    // 6 Numbered Interactive Target Slots (1 -> 6)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: KidsTheme.cardSurface(isNight),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: const Color(0xFF0EA5E9).withValues(alpha: 0.45),
                          width: 2,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.water_drop_rounded, color: Color(0xFF0EA5E9), size: 20),
                              const SizedBox(width: 6),
                              Text(
                                'مسار الوضوء (1 ← 6)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: KidsTheme.textPrimary(isNight),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${_game.placed.length} / 6',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0284C7),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          GridView.builder(
                            padding: EdgeInsets.zero,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8,
                              childAspectRatio: 1.15,
                            ),
                            itemCount: 6,
                            itemBuilder: (context, slotIdx) {
                              final filled = slotIdx < _game.placed.length
                                  ? _game.placed[slotIdx]
                                  : null;
                              final isNext = slotIdx == _game.nextExpectedIndex;
                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: filled != null
                                      ? filled.color.withValues(alpha: isNight ? 0.28 : 0.16)
                                      : isNext
                                          ? const Color(0xFF0EA5E9)
                                              .withValues(alpha: isNight ? 0.22 : 0.12)
                                          : KidsTheme.textPrimary(isNight)
                                              .withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: filled != null
                                        ? filled.color
                                        : isNext
                                            ? const Color(0xFF0EA5E9)
                                            : KidsTheme.textPrimary(isNight)
                                                .withValues(alpha: 0.2),
                                    width: filled != null || isNext ? 2 : 1.2,
                                  ),
                                ),
                                child: filled != null
                                    ? Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Image.asset(
                                            _wuduOrderArtAsset(filled.orderIndex),
                                            width: 42,
                                            height: 42,
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${slotIdx + 1}. ${filled.title}',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w800,
                                              color: KidsTheme.textPrimary(isNight),
                                            ),
                                          ),
                                        ],
                                      )
                                    : Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          CircleAvatar(
                                            radius: 15,
                                            backgroundColor: isNext
                                                ? const Color(0xFF0EA5E9)
                                                : Colors.grey.withValues(alpha: 0.35),
                                            child: Text(
                                              '${slotIdx + 1}',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            isNext ? 'اخترها الآن' : 'الخطوة ${slotIdx + 1}',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: isNext
                                                  ? const Color(0xFF0284C7)
                                                  : KidsTheme.textPrimary(isNight)
                                                      .withValues(alpha: 0.5),
                                            ),
                                          ),
                                        ],
                                      ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),

                    if (_gentleHint != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFF59E0B)),
                        ),
                        child: Text(
                          _gentleHint!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFF92400E),
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 14),
                    if (_game.isSolved)
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF10B981), Color(0xFF059669)],
                          ),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Column(
                          children: [
                            const KidsCrescentMascot(size: 76, celebrating: true),
                            const SizedBox(height: 8),
                            const Text(
                              'ما شاء الله يا بطل! ⭐',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'رتّبت خطوات الوضوء بإتقان وحصلت على وسام «متقن الوضوء»!',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 12),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFFDE047),
                                foregroundColor: const Color(0xFF0F172A),
                              ),
                              onPressed: () => Navigator.pop(context),
                              child: const Text(
                                'العودة للدليل',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      Text(
                        'اضغط على البطاقة الصحيحة للخطوة رقم ${_game.nextExpectedIndex + 1}:',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: KidsTheme.textPrimary(isNight),
                        ),
                      ),
                      const SizedBox(height: 8),
                      GridView.builder(
                        padding: EdgeInsets.zero,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 1.25,
                        ),
                        itemCount: _game.remaining.length,
                        itemBuilder: (context, idx) {
                          final card = _game.remaining[idx];
                          final shaking = _shakingCardIdx == card.orderIndex;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 120),
                            transform: Matrix4.translationValues(
                              shaking ? 7.0 : 0.0,
                              0,
                              0,
                            ),
                            child: KidsBouncyTap(
                              onTap: () => _onTapCard(card),
                              child: Container(
                                padding: const EdgeInsets.only(bottom: 5),
                                decoration: BoxDecoration(
                                  color: shaking
                                      ? const Color(0xFFDC2626)
                                      : card.color.withValues(alpha: 0.78),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: card.color,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.4),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Image.asset(
                                        _wuduOrderArtAsset(card.orderIndex),
                                        width: 56,
                                        height: 56,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        card.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12.5,
                                          height: 1.2,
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
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
